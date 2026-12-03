// OiOi ConfMap · on-device plans: reminders, Live Activity, year timeline.
// Pure functions; the Services layer turns them into UNNotificationRequests / Activities / views.

import Foundation

// MARK: - Reminders

enum ReminderOffset: Int, CaseIterable, Codable, Hashable, Sendable, Comparable {
    case sevenDays = 604_800
    case oneDay = 86_400
    case threeHours = 10_800

    var seconds: TimeInterval { TimeInterval(rawValue) }
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var titleKey: String {
        switch self {
        case .sevenDays: return "提前 7 天"
        case .oneDay: return "提前 1 天"
        case .threeHours: return "提前 3 小时"
        }
    }
}

struct PlannedReminder: Equatable, Hashable, Sendable {
    /// Stable identifier "dl.<conf>.<kind>.<deadlineEpoch>.<offset>" — rescheduling is idempotent.
    var id: String
    var conferenceId: String
    var conferenceName: String
    var kind: DeadlineKind
    var deadline: Date
    var fireAt: Date
    var offset: ReminderOffset
}

enum ReminderPlanner {
    /// iOS keeps at most 64 pending local notifications per app; leave headroom.
    static let maxPending = 60

    static func plan(favorites: [Conference], offsets: Set<ReminderOffset>, now: Date,
                     kinds: Set<DeadlineKind>? = nil) -> [PlannedReminder] {
        guard !offsets.isEmpty else { return [] }
        var out: [PlannedReminder] = []
        for c in favorites {
            for (d, at) in c.timedDeadlines where at > now {
                if let kinds, !kinds.contains(d.type) { continue }
                for o in offsets.sorted(by: >) {
                    let fire = at.addingTimeInterval(-o.seconds)
                    guard fire > now.addingTimeInterval(5) else { continue }
                    let id = "dl.\(c.id).\(d.type.rawValue).\(Int(at.timeIntervalSince1970)).\(o.rawValue)"
                    out.append(PlannedReminder(id: id, conferenceId: c.id, conferenceName: c.displayName,
                                               kind: d.type, deadline: at, fireAt: fire, offset: o))
                }
            }
        }
        out.sort { $0.fireAt != $1.fireAt ? $0.fireAt < $1.fireAt : $0.id < $1.id }
        return Array(out.prefix(maxPending))
    }

    /// Diff against what is already pending (ids) → what to add and what to remove.
    static func diff(planned: [PlannedReminder], pendingIds: Set<String>) -> (add: [PlannedReminder], remove: [String]) {
        let want = Set(planned.map(\.id))
        let add = planned.filter { !pendingIds.contains($0.id) }
        let remove = pendingIds.filter { $0.hasPrefix("dl.") && !want.contains($0) }.sorted()
        return (add, remove)
    }
}

// MARK: - Live Activity

enum LiveActivityPlanner {
    static let window: TimeInterval = 24 * 3600

    /// The favourite deadline that should own the Live Activity right now: the earliest one that
    /// closes within the next 24 h. nil = no activity (end any running one).
    static func candidate(favorites: [Conference], now: Date) -> DeadlineRow? {
        DeadlineClock.upcomingRows(favorites, now: now)
            .first { $0.at.timeIntervalSince(now) <= window }
    }

    /// Progress 0…1 through the 24 h window (for the Live Activity bar).
    static func progress(now: Date, deadline: Date) -> Double {
        let left = deadline.timeIntervalSince(now)
        return min(1, max(0, 1 - left / window))
    }
}

// MARK: - Year timeline (Gantt)

struct TimelineRow: Identifiable, Equatable, Sendable {
    var id: String { conferenceId }
    var conferenceId: String
    var title: String
    var discipline: String
    /// Meeting span as fractions of the year (nil when dates are unknown or outside the year).
    var meeting: ClosedRange<Double>?
    /// Deadline markers inside the year.
    var marks: [Mark]

    struct Mark: Equatable, Sendable {
        var kind: DeadlineKind
        var fraction: Double
        var passed: Bool
    }
}

enum TimelinePlanner {
    /// Rows for one calendar year (in `calendar`'s zone), sorted by the first event in the year.
    static func rows(_ list: [Conference], year: Int, now: Date, calendar: Calendar = .current) -> [TimelineRow] {
        guard let y0 = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let y1 = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return [] }
        let span = y1.timeIntervalSince(y0)
        func frac(_ d: Date) -> Double { d.timeIntervalSince(y0) / span }
        var rows: [(TimelineRow, Double)] = []
        for c in list {
            var meeting: ClosedRange<Double>?
            if let s = c.startDate, let e = c.endDate, e >= y0, s < y1 {
                meeting = max(0, frac(s))...min(1, max(frac(s), frac(e)))
            }
            let marks = c.timedDeadlines.filter { $0.at >= y0 && $0.at < y1 }
                .map { TimelineRow.Mark(kind: $0.deadline.type, fraction: frac($0.at), passed: $0.at <= now) }
            guard meeting != nil || !marks.isEmpty else { continue }
            let first = min(meeting?.lowerBound ?? 2, marks.map(\.fraction).min() ?? 2)
            rows.append((TimelineRow(conferenceId: c.id, title: c.displayName, discipline: c.discipline,
                                     meeting: meeting, marks: marks), first))
        }
        return rows.sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.title < $1.0.title }.map(\.0)
    }

    /// "Today" marker for the year, nil if `now` is outside it.
    static func todayFraction(year: Int, now: Date, calendar: Calendar = .current) -> Double? {
        guard let y0 = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let y1 = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)),
              now >= y0, now < y1 else { return nil }
        return now.timeIntervalSince(y0) / y1.timeIntervalSince(y0)
    }
}
