// OiOi ConfMap · favourites (local + iCloud key-value merge), settings, widget snapshot, API config.
// Backing stores are abstracted so the merge rules are unit-tested on Linux; the app plugs in
// UserDefaults (App Group) and NSUbiquitousKeyValueStore.

import Foundation

/// Minimal key-value surface shared by UserDefaults and NSUbiquitousKeyValueStore.
protocol KeyValueBacking: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)
}

final class MemoryBacking: KeyValueBacking {
    var storage: [String: Data] = [:]
    init() {}
    func data(forKey key: String) -> Data? { storage[key] }
    func set(_ data: Data?, forKey key: String) { storage[key] = data }
}

// MARK: - Favourites

/// Per-conference state with a modification time. Removing keeps a tombstone so a removal on one
/// device is not undone by an older "added" on another. Merge = per id, newest `modified` wins
/// (ties: "added" wins, so a favourite is never lost by a clock tie).
struct FavoriteEntry: Codable, Equatable, Sendable {
    var added: Bool
    var modified: Double   // seconds since 1970
}

struct FavoritesState: Codable, Equatable, Sendable {
    var entries: [String: FavoriteEntry] = [:]

    var ids: Set<String> { Set(entries.filter { $0.value.added }.map(\.key)) }

    mutating func set(_ id: String, added: Bool, at time: Date) {
        entries[id] = FavoriteEntry(added: added, modified: time.timeIntervalSince1970)
    }

    func merged(with other: FavoritesState) -> FavoritesState {
        var out = self
        for (k, o) in other.entries {
            if let mine = out.entries[k] {
                if o.modified > mine.modified || (o.modified == mine.modified && o.added && !mine.added) {
                    out.entries[k] = o
                }
            } else {
                out.entries[k] = o
            }
        }
        return out
    }

    /// Drop tombstones older than `age` (keeps the iCloud payload small; KVS limit is 1 MB / 1024 keys).
    func pruned(now: Date, tombstoneAge: TimeInterval = 180 * 86_400) -> FavoritesState {
        var out = self
        out.entries = entries.filter { $0.value.added || now.timeIntervalSince1970 - $0.value.modified < tombstoneAge }
        return out
    }
}

final class FavoritesStore {
    static let key = "confmap.favorites.v1"
    private let local: KeyValueBacking
    private let cloud: KeyValueBacking?
    private(set) var state: FavoritesState

    init(local: KeyValueBacking, cloud: KeyValueBacking?) {
        self.local = local
        self.cloud = cloud
        state = Self.read(local) ?? FavoritesState()
        if let cloud, let remote = Self.read(cloud) { state = state.merged(with: remote) }
    }

    var ids: Set<String> { state.ids }
    func contains(_ id: String) -> Bool { state.entries[id]?.added == true }

    @discardableResult
    func toggle(_ id: String, now: Date = Date()) -> Bool {
        let on = !contains(id)
        state.set(id, added: on, at: now)
        persist(now: now)
        return on
    }

    func set(_ id: String, added: Bool, now: Date = Date()) {
        state.set(id, added: added, at: now)
        persist(now: now)
    }

    /// Call when iCloud reports an external change.
    func mergeFromCloud(now: Date = Date()) {
        guard let cloud, let remote = Self.read(cloud) else { return }
        let m = state.merged(with: remote)
        if m != state { state = m; persist(now: now) }
    }

    private func persist(now: Date) {
        state = state.pruned(now: now)
        let data = try? JSONEncoder().encode(state)
        local.set(data, forKey: Self.key)
        cloud?.set(data, forKey: Self.key)
    }

    private static func read(_ b: KeyValueBacking) -> FavoritesState? {
        b.data(forKey: key).flatMap { try? JSONDecoder().decode(FavoritesState.self, from: $0) }
    }
}

// MARK: - Settings

/// The app is night-themed by design; the choice is between the navy "night sky" and pure black (OLED).
enum AppTheme: String, CaseIterable, Codable, Sendable {
    case night, oled

    init(from decoder: Decoder) throws {
        self = AppTheme(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .night
    }

    var titleKey: String {
        switch self {
        case .night: return "夜空"
        case .oled: return "纯黑（OLED 省电）"
        }
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    /// Top-level discipline slugs the user follows; empty = all (default — no discipline emphasised).
    var disciplines: Set<String> = []
    var onboarded: Bool = false
    var reminderOffsets: Set<ReminderOffset> = Set(ReminderOffset.allCases)
    var remindersEnabled: Bool = true
    var liveActivityEnabled: Bool = true
    var theme: AppTheme = .night
    /// Simple mode: flat map instead of the 3D globe, no hologram effects (also forced by Reduce Motion).
    var simpleMode: Bool = false
    /// Show 3D globe (false = MapKit flat map) — remembered toggle on the 地球 tab.
    var preferGlobe: Bool = true

    static let key = "confmap.settings.v1"

    init() {}

    /// Tolerant decoding: a key added in a later version falls back to its default instead of
    /// resetting every setting.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        disciplines = (try? c.decodeIfPresent(Set<String>.self, forKey: .disciplines)) ?? d.disciplines
        onboarded = (try? c.decodeIfPresent(Bool.self, forKey: .onboarded)) ?? d.onboarded
        reminderOffsets = (try? c.decodeIfPresent(Set<ReminderOffset>.self, forKey: .reminderOffsets)) ?? d.reminderOffsets
        remindersEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .remindersEnabled)) ?? d.remindersEnabled
        liveActivityEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .liveActivityEnabled)) ?? d.liveActivityEnabled
        theme = (try? c.decodeIfPresent(AppTheme.self, forKey: .theme)) ?? d.theme
        simpleMode = (try? c.decodeIfPresent(Bool.self, forKey: .simpleMode)) ?? d.simpleMode
        preferGlobe = (try? c.decodeIfPresent(Bool.self, forKey: .preferGlobe)) ?? d.preferGlobe
    }

    static func load(_ b: KeyValueBacking) -> AppSettings {
        b.data(forKey: key).flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) } ?? AppSettings()
    }

    func save(_ b: KeyValueBacking) {
        b.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

// MARK: - Widget snapshot (written by the app into the App Group, read by widgets)

struct WidgetSnapshot: Codable, Equatable, Sendable {
    struct Item: Codable, Equatable, Identifiable, Sendable {
        var id: String          // conference id
        var name: String        // "ICML 2027"
        var shortName: String   // "ICML"
        var kind: DeadlineKind
        var at: Date
        var countryCode: String?
        var disciplineColor: String
        var disciplineName: String
        var city: String?
        var url: String?
    }

    var generated: Date
    /// true = items are the user's favourites, false = next deadlines in followed disciplines.
    var fromFavorites: Bool
    var items: [Item]

    static let key = "confmap.widget.snapshot.v1"
    static let maxItems = 12

    static func build(favorites: [Conference], followed: [Conference], catalog: DisciplineCatalog,
                      language: String, now: Date) -> WidgetSnapshot {
        let favRows = DeadlineClock.upcomingRows(favorites, now: now, limit: maxItems)
        let useFav = !favRows.isEmpty
        let rows = useFav ? favRows : DeadlineClock.upcomingRows(followed, now: now, limit: maxItems)
        let items = rows.map { r in
            Item(id: r.conference.id, name: r.conference.displayName, shortName: r.conference.name,
                 kind: r.deadline.type, at: r.at, countryCode: r.conference.countryCode,
                 disciplineColor: catalog.color(for: r.conference.discipline),
                 disciplineName: catalog.topName(for: r.conference.discipline, language: language),
                 city: r.conference.city, url: r.conference.url)
        }
        return WidgetSnapshot(generated: now, fromFavorites: useFav, items: items)
    }

    /// Items still open at `date` (widget timeline entries drop passed ones).
    func upcoming(at date: Date) -> [Item] { items.filter { $0.at > date } }

    func encoded() -> Data? {
        let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970
        return try? e.encode(self)
    }

    static func decode(_ data: Data) -> WidgetSnapshot? {
        let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970
        return try? d.decode(WidgetSnapshot.self, from: data)
    }
}

// MARK: - API configuration

enum APIConfig {
    static let defaultBase = "https://oioi-academy.com/conferences/api/v1/"

    /// Normalises a base URL from Info.plist / xcconfig (adds the trailing slash, rejects non-https).
    static func base(from raw: String?) -> URL {
        var s = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s.hasPrefix("$(") { s = defaultBase }
        if !s.hasSuffix("/") { s += "/" }
        guard let u = URL(string: s), u.scheme == "https" else { return URL(string: defaultBase)! }
        return u
    }

    static func url(_ base: URL, _ path: String) -> URL { base.appendingPathComponent(path) }

    /// Calendar subscription for a discipline (webcal:// so iOS offers "Subscribe").
    static func icsSubscription(_ base: URL, slug: String) -> URL? {
        let https = url(base, "ics/\(slug).ics").absoluteString
        return URL(string: https.replacingOccurrences(of: "https://", with: "webcal://"))
    }
}

/// Accept a downloaded feed only if it decodes, is the supported version, and is not suspiciously
/// small compared with what we have (protects against a half-deployed or truncated API).
enum FeedValidator {
    static func accept(_ data: Data, current: Int) throws -> ConferenceFeed {
        let feed = try ConferenceFeed.decode(data)
        guard !feed.conferences.isEmpty, feed.conferences.count >= current / 2 else { throw FeedError.empty }
        return feed
    }
}
