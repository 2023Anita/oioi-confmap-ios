// OiOi ConfMap · on-device system integrations. Everything stays on the device:
// local notifications, EventKit (write-only), ActivityKit (local start, no push), CoreSpotlight,
// WidgetKit reloads, haptics.

import ActivityKit
import CoreSpotlight
import EventKit
import Foundation
import UIKit
import UniformTypeIdentifiers
import UserNotifications
import WidgetKit

// MARK: - Local notifications (favourites · 7 d / 1 d / 3 h before)

@MainActor
enum NotificationService {
    static var center: UNUserNotificationCenter { .current() }

    /// Asks once (provisional first would hide them; deadlines deserve a real banner).
    static func requestAuthorizationIfNeeded() async -> Bool {
        let s = await center.notificationSettings()
        switch s.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        @unknown default: return false
        }
    }

    static func authorizationDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    /// Reconciles pending requests with the plan (idempotent; only touches our "dl." ids).
    /// `rebuild`: the UI language changed — replace every pending reminder so its text is re-rendered.
    static func sync(plan: [PlannedReminder], language: String, rebuild: Bool = false) async {
        var pending = await center.pendingNotificationRequests().map(\.identifier)
        if rebuild {
            let ours = pending.filter { $0.hasPrefix("dl.") }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            pending.removeAll { $0.hasPrefix("dl.") }
        }
        let diff = ReminderPlanner.diff(planned: plan, pendingIds: Set(pending))
        if !diff.remove.isEmpty { center.removePendingNotificationRequests(withIdentifiers: diff.remove) }
        guard !diff.add.isEmpty else { return }
        guard await center.notificationSettings().authorizationStatus != .denied else { return }
        for r in diff.add {
            let content = UNMutableNotificationContent()
            content.title = r.conferenceName
            let kind = LS(r.kind.titleKey)
            switch r.offset {
            case .sevenDays: content.body = L("\(kind)截稿还有 7 天")
            case .oneDay: content.body = L("\(kind)截稿还有 1 天")
            case .threeHours: content.body = L("\(kind)截稿还有 3 小时")
            }
            content.sound = .default
            content.threadIdentifier = r.conferenceId
            content.userInfo = ["conference": r.conferenceId]
            content.interruptionLevel = r.offset == .threeHours ? .timeSensitive : .active
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: r.fireAt)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: r.id, content: content, trigger: trigger))
        }
    }

    static func removeAll() {
        Task {
            let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("dl.") }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}

// MARK: - Calendar (EventKit, write-only access on iOS 17+)

@MainActor
enum CalendarService {
    enum Outcome { case added, denied, failed }

    static func add(_ c: Conference, row: (deadline: Deadline, at: Date)?, language: String) async -> Outcome {
        let store = EKEventStore()
        let granted: Bool
        do { granted = try await store.requestWriteOnlyAccessToEvents() } catch { granted = false }
        guard granted else { return .denied }
        let ev = EKEvent(eventStore: store)
        ev.calendar = store.defaultCalendarForNewEvents
        if let row {
            ev.title = "\(c.displayName) · \(LS(row.deadline.type.titleKey))\(LS("截稿"))"
            ev.startDate = row.at.addingTimeInterval(-3600)
            ev.endDate = row.at
            ev.addAlarm(EKAlarm(relativeOffset: -86_400))
            ev.addAlarm(EKAlarm(relativeOffset: -3 * 3600))
        } else if let s = c.startDate, let e = c.endDate {
            ev.title = c.displayName
            ev.isAllDay = true
            ev.startDate = s
            ev.endDate = e
        } else { return .failed }
        ev.location = [c.venue, c.city, c.countryName].compactMap { $0 }.joined(separator: ", ")
        ev.notes = [c.fullName(language: language), c.url].compactMap { $0 }.joined(separator: "\n")
        if let u = c.url { ev.url = URL(string: u) }
        do { try store.save(ev, span: .thisEvent); return .added } catch { return .failed }
    }
}

// MARK: - Live Activity (local only, the 24 h before a favourite's deadline)

@MainActor
enum LiveActivityService {
    /// `relabel`: the UI language changed — replace the running activity (its subtitle is fixed at start).
    static func sync(candidate: DeadlineRow?, enabled: Bool, catalog: DisciplineCatalog, language: String,
                     relabel: Bool = false) async {
        let running = Activity<DeadlineActivityAttributes>.activities
        guard enabled, let row = candidate, ActivityAuthorizationInfo().areActivitiesEnabled else {
            for a in running { await a.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let state = DeadlineActivityAttributes.ContentState(deadline: row.at, kindTitle: LS(row.deadline.type.titleKey), closed: false)
        let content = ActivityContent(state: state, staleDate: row.at.addingTimeInterval(60))
        // keep one activity: update if it is for the same deadline, else replace
        var kept = false
        for a in running {
            if !relabel && a.attributes.conferenceId == row.conference.id && a.content.state.deadline == row.at && !kept {
                await a.update(content); kept = true
            } else {
                await a.end(nil, dismissalPolicy: .immediate)
            }
        }
        guard !kept else { return }
        let c = row.conference
        let attrs = DeadlineActivityAttributes(
            conferenceId: c.id, name: c.displayName,
            subtitle: [c.fullName(language: language), c.city].compactMap { $0 }.joined(separator: " · "),
            countryCode: c.countryCode, disciplineColor: catalog.color(for: c.discipline), submissionURL: c.url)
        _ = try? Activity.request(attributes: attrs, content: content, pushType: nil)
    }

    /// End activities whose deadline has passed (shown as "已截止" for 15 min, then removed).
    static func endPassed(now: Date) async {
        for a in Activity<DeadlineActivityAttributes>.activities where a.content.state.deadline <= now {
            var s = a.content.state; s.closed = true
            await a.end(ActivityContent(state: s, staleDate: nil), dismissalPolicy: .after(now.addingTimeInterval(900)))
        }
    }
}

// MARK: - Spotlight

enum SpotlightService {
    static let domain = "com.oioiacademy.confmap.conference"

    static func index(_ list: [Conference], catalog: DisciplineCatalog, language: String) {
        let items: [CSSearchableItem] = list.map { c in
            let a = CSSearchableItemAttributeSet(contentType: .content)
            a.title = c.displayName
            a.contentDescription = [c.fullName(language: language), [c.city, c.countryName].compactMap { $0 }.joined(separator: ", ")]
                .filter { !$0.isEmpty }.joined(separator: " · ")
            a.keywords = [c.name, catalog.topName(for: c.discipline, language: language), c.city, c.countryName].compactMap { $0 } + c.tags
            if let s = c.startDate { a.startDate = s }
            if let e = c.endDate { a.endDate = e }
            let item = CSSearchableItem(uniqueIdentifier: c.id, domainIdentifier: domain, attributeSet: a)
            item.expirationDate = (c.endDate ?? Date()).addingTimeInterval(30 * 86_400)
            return item
        }
        let idx = CSSearchableIndex.default()
        idx.deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in
            idx.indexSearchableItems(items) { _ in }
        }
    }
}

// MARK: - Widgets

enum WidgetBridge {
    /// `force`: reload even if the items are unchanged (language switch — the widget re-reads the
    /// App Group choice and renders its own strings and dates in the new language).
    static func publish(_ snapshot: WidgetSnapshot, force: Bool = false) {
        let old = SharedStore.readSnapshot()
        guard force || old?.items != snapshot.items || old?.fromFavorites != snapshot.fromFavorites else { return }
        SharedStore.writeSnapshot(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Haptics

@MainActor
enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func open() { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.9) }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}
