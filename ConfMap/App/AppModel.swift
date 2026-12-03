// OiOi ConfMap · app state. One @Observable model; views read derived lists from it.

import Foundation
import Observation
import SwiftUI
import UIKit

enum AppTab: Hashable { case globe, deadlines, mine, settings }

@MainActor
@Observable
final class AppModel {
    // Data
    private(set) var index = ConferenceIndex(conferences: [], catalog: .builtIn)
    private(set) var dataSource: LoadedData.Source = .bundled
    private(set) var dataGenerated: String?
    private(set) var lastRefresh: Date?
    private(set) var refreshing = false
    private(set) var refreshError: String?

    // User state
    var settings: AppSettings { didSet { if settings != oldValue { settings.save(localBacking); settingsChanged(old: oldValue) } } }
    private(set) var favoriteIds: Set<String> = []

    // Navigation
    var tab: AppTab = .globe
    var selected: Conference?            // hologram card
    var showPicker = false
    /// Unsaved selection on the discipline picker (survives the view rebuild of a language switch).
    @ObservationIgnored var pickerDraft: Set<String>?
    /// Filter shared by 地球 chips (disciplines only) and the 截稿 tab.
    var globeDisciplines: Set<String> = []

    /// Coarse clock for lists (1 s ticks are driven locally by TimelineView where needed).
    var now = Date()

    private(set) var language: String
    /// Formatting locale for the chosen language (injected as \.locale at the root).
    private(set) var locale: Locale
    @ObservationIgnored private let localBacking = DefaultsBacking(SharedStore.defaults)
    @ObservationIgnored private let favorites: FavoritesStore
    @ObservationIgnored private var cloudObserver: NSObjectProtocol?
    @ObservationIgnored private var ticker: Timer?

    init() {
        AppLocalization.install()
        language = AppLocalization.resolvedCode
        locale = AppLocalization.locale
        let s = AppSettings.load(DefaultsBacking(SharedStore.defaults))
        settings = s
        favorites = FavoritesStore(local: DefaultsBacking(SharedStore.defaults), cloud: CloudBacking())
        favoriteIds = favorites.ids
        globeDisciplines = s.disciplines
        showPicker = !s.onboarded
        cloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.cloudChanged() }
            }
        NSUbiquitousKeyValueStore.default.synchronize()
        ticker = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.now = Date() }
        }
    }

    var catalog: DisciplineCatalog { index.catalog }

    /// Reduce Motion or Simple mode → no 3D globe animation, no hologram effects.
    var simple: Bool { settings.simpleMode || UIAccessibility.isReduceMotionEnabled }

    // MARK: Data lifecycle

    func bootstrap() async {
        let local = await DataService.shared.loadLocal()
        apply(local)
        await refresh(force: false)
    }

    func refresh(force: Bool) async {
        if !force, let lastRefresh, Date().timeIntervalSince(lastRefresh) < 6 * 3600 { sideEffects(); return }
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        switch await DataService.shared.refresh(currentCount: index.conferences.count) {
        case .updated(let d): apply(d); refreshError = nil
        case .unchanged: lastRefresh = Date(); refreshError = nil; sideEffects()
        case .failed(let msg): refreshError = msg; sideEffects()
        }
    }

    func resetToBundled() async {
        await DataService.shared.clearCache()
        apply(await DataService.shared.loadLocal())
    }

    private func apply(_ d: LoadedData) {
        index = ConferenceIndex(conferences: d.feed.conferences, catalog: d.catalog)
        dataSource = d.source
        dataGenerated = d.feed.generated
        if d.source == .network { lastRefresh = d.fetchedAt } else if lastRefresh == nil { lastRefresh = d.fetchedAt }
        now = Date()
        sideEffects()
        SpotlightService.index(index.conferences.filter { $0.isUpcoming(at: now) }, catalog: catalog, language: language)
    }

    // MARK: Favourites

    func isFavorite(_ c: Conference) -> Bool { favoriteIds.contains(c.id) }

    func toggleFavorite(_ c: Conference) {
        let on = favorites.toggle(c.id)
        favoriteIds = favorites.ids
        Haptics.tap()
        if on && settings.remindersEnabled {
            Task { _ = await NotificationService.requestAuthorizationIfNeeded(); sideEffects() }
        } else {
            sideEffects()
        }
    }

    var favoriteConferences: [Conference] {
        index.conferences.filter { favoriteIds.contains($0.id) }
    }

    private func cloudChanged() {
        favorites.mergeFromCloud()
        if favorites.ids != favoriteIds { favoriteIds = favorites.ids; sideEffects() }
    }

    // MARK: Derived lists

    /// Conferences in the user's followed disciplines (empty = all).
    var followed: [Conference] {
        var f = ConferenceFilter(); f.disciplines = settings.disciplines
        return index.filter(f, now: now)
    }

    var globeList: [Conference] {
        var f = ConferenceFilter(); f.disciplines = globeDisciplines
        return index.filter(f, now: now)
    }

    /// Country name in the app language (system region names), falling back to the feed's English name.
    func countryName(_ code: String?, _ fallback: String? = nil) -> String {
        if let code, let n = AppLocalization.locale.localizedString(forRegionCode: code) { return n }
        return fallback ?? code ?? ""
    }

    func disciplineName(_ leaf: String) -> String { catalog.topName(for: leaf, language: language) }
    func disciplineColor(_ leaf: String) -> Color { Color(hex: catalog.color(for: leaf)) }

    // MARK: Side effects (reminders, widgets, Live Activity)

    private func settingsChanged(old: AppSettings) {
        if old.disciplines != settings.disciplines { globeDisciplines = settings.disciplines }
        sideEffects()
    }

    /// `languageChanged`: also re-create already scheduled notifications, the widget timelines and a
    /// running Live Activity so their text follows the new language right away.
    func sideEffects(languageChanged: Bool = false) {
        let favs = favoriteConferences
        let now = Date()
        let snapshot = WidgetSnapshot.build(favorites: favs, followed: followed, catalog: catalog, language: language, now: now)
        WidgetBridge.publish(snapshot, force: languageChanged)
        let plan = settings.remindersEnabled
            ? ReminderPlanner.plan(favorites: favs, offsets: settings.reminderOffsets, now: now) : []
        let candidate = LiveActivityPlanner.candidate(favorites: favs, now: now)
        let enabled = settings.liveActivityEnabled
        let cat = catalog, lang = language
        Task {
            await NotificationService.sync(plan: plan, language: lang, rebuild: languageChanged)
            await LiveActivityService.endPassed(now: now)
            await LiveActivityService.sync(candidate: candidate, enabled: enabled, catalog: cat, language: lang, relabel: languageChanged)
        }
    }

    // MARK: Language

    var languageChoice: AppLanguageChoice { AppLocalization.choice }

    /// Switches the in-app language immediately (no relaunch): the choice is saved in the App Group,
    /// RootView is re-created via .id(language) with the new \.locale, and notifications, widgets and
    /// the Live Activity are re-rendered in the new language.
    func setLanguage(_ choice: AppLanguageChoice) {
        guard choice != AppLocalization.choice else { return }
        AppLocalization.set(choice)
        let changed = AppLocalization.resolvedCode != language
        language = AppLocalization.resolvedCode
        locale = AppLocalization.locale
        sideEffects(languageChanged: changed)
        SpotlightService.index(index.conferences.filter { $0.isUpcoming(at: now) }, catalog: catalog, language: language)
    }

    // MARK: Deep links

    func open(conferenceId: String) {
        guard let c = index.conference(id: conferenceId) else { return }
        tab = .globe
        selected = c
    }

    func handle(url: URL) {
        if let id = DeepLink.conferenceId(url) { open(conferenceId: id) }
        else if url == DeepLink.deadlines { tab = .deadlines }
    }
}
