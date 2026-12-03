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

/// Where online data comes from, in the order DataService tries them.
enum DataSourceKind: String, Codable, Sendable, CaseIterable {
    case web, mirror

    var titleKey: String {
        switch self {
        case .web: return "官网接口"
        case .mirror: return "GitHub 镜像"
        }
    }
}

struct DataEndpoint: Sendable, Equatable {
    var kind: DataSourceKind
    var base: URL
}

enum APIConfig {
    static let defaultBase = "https://oioi-academy.com/conferences/api/v1/"
    /// Public mirror of the same files inside the iOS repo (data/api/v1/).
    static let defaultMirror = "https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/"
    /// Per-request timeout for each source (seconds); the whole download is capped by `resourceTimeout`.
    static let requestTimeout: TimeInterval = 10
    static let resourceTimeout: TimeInterval = 25

    /// Normalises a base URL from Info.plist / xcconfig (adds the trailing slash, rejects non-https).
    static func base(from raw: String?) -> URL { normalized(raw, fallback: defaultBase) }

    /// Mirror base from Info.plist key ConfMapAPIMirror ← CONFMAP_API_MIRROR.
    static func mirror(from raw: String?) -> URL { normalized(raw, fallback: defaultMirror) }

    private static func normalized(_ raw: String?, fallback: String) -> URL {
        var s = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s.hasPrefix("$(") { s = fallback }
        if !s.hasSuffix("/") { s += "/" }
        guard let u = URL(string: s), u.scheme == "https", u.host != nil else { return URL(string: fallback)! }
        return u
    }

    /// Ordered online sources: website API first, then the mirror (dropped if it is the same URL).
    static func endpoints(primary: URL, mirror: URL) -> [DataEndpoint] {
        var out = [DataEndpoint(kind: .web, base: primary)]
        if mirror != primary { out.append(DataEndpoint(kind: .mirror, base: mirror)) }
        return out
    }

    static func url(_ base: URL, _ path: String) -> URL { base.appendingPathComponent(path) }

    /// Calendar subscription for a discipline (webcal:// so iOS offers "Subscribe").
    static func icsSubscription(_ base: URL, slug: String) -> URL? {
        let https = url(base, "ics/\(slug).ics").absoluteString
        return URL(string: https.replacingOccurrences(of: "https://", with: "webcal://"))
    }
}

/// The feed's `generated` stamp (ISO 8601, e.g. 2026-12-02T22:22:41Z).
enum FeedDate {
    static func parse(_ s: String?) -> Date? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        let f = ISO8601DateFormatter()
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }

    /// True only when both stamps parse and `candidate` is strictly older than `current`.
    static func isOlder(_ candidate: String?, than current: String?) -> Bool {
        guard let c = parse(candidate), let cur = parse(current) else { return false }
        return c < cur
    }

    static func isSame(_ a: String?, _ b: String?) -> Bool {
        guard let x = parse(a), let y = parse(b) else { return false }
        return x == y
    }
}

/// Accept a downloaded feed only if it decodes, is the supported version, is not suspiciously
/// small compared with what we have (protects against a half-deployed or truncated API), and is
/// not older than the data already shown (a lagging mirror never rolls the app back).
enum FeedValidator {
    static func accept(_ data: Data, current: Int, currentGenerated: String? = nil) throws -> ConferenceFeed {
        let feed = try ConferenceFeed.decode(data)
        guard !feed.conferences.isEmpty, feed.conferences.count >= current / 2 else { throw FeedError.empty }
        if FeedDate.isOlder(feed.generated, than: currentGenerated) { throw FeedError.stale }
        return feed
    }
}

/// What Settings → 数据 says about the last online check (never a raw HTTP error).
enum DataStatus: Equatable, Sendable {
    /// No check finished yet this session and none remembered.
    case unknown
    /// New data was downloaded from `source` at `at`.
    case updated(DataSourceKind, Date)
    /// `source` answered at `at` with nothing newer than what the app has.
    case upToDate(DataSourceKind, Date)
    /// Every online source failed; the app keeps using its cached or bundled data.
    case offline(usingCache: Bool)

    var isOffline: Bool { if case .offline = self { return true } else { return false } }
}
