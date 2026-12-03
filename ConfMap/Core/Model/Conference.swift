// OiOi ConfMap · 会议地图
// Copyright (c) 2026 Lixin Yin · OiOi MedAI Academy. Code: MIT License.
//
// Core = pure Foundation (no SwiftUI/UIKit): compiled into the app, the widget extension,
// the unit-test bundle, and on Linux by tools/linux_check.sh.
// Mirrors the open API schema oioi-confmap/public/api/v1/all.json (api_version 1).

import Foundation

/// The kinds of deadline the API emits. Unknown future values decode to `.other` instead of failing.
enum DeadlineKind: String, Codable, Hashable, Sendable, CaseIterable {
    case abstract
    case paper
    case lateBreaking = "late_breaking"
    case earlyBird = "early_bird_registration"
    case registration
    case other

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = DeadlineKind(rawValue: raw) ?? .other
    }

    /// zh-Hans key (String Catalog source language); UI translates it.
    var titleKey: String {
        switch self {
        case .abstract: return "摘要"
        case .paper: return "论文"
        case .lateBreaking: return "最新突破"
        case .earlyBird: return "早鸟注册"
        case .registration: return "注册"
        case .other: return "截止"
        }
    }
}

enum ConferenceFormat: String, Codable, Hashable, Sendable {
    case inPerson = "in_person"
    case hybrid
    case virtual

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ConferenceFormat(rawValue: raw) ?? .inPerson
    }

    var titleKey: String {
        switch self {
        case .inPerson: return "线下"
        case .hybrid: return "线上线下"
        case .virtual: return "线上"
        }
    }
}

struct Deadline: Codable, Hashable, Sendable {
    var type: DeadlineKind
    /// Local date as written by the organiser, "YYYY-MM-DD".
    var date: String?
    /// Local time "HH:MM" (nil = 23:59).
    var time: String?
    /// Organiser's zone as written ("AoE", "PT", "UTC-7", "America/New_York"…); nil when unknown.
    var timezone: String?
    /// True when the organiser did not state a zone: the API then counts down to the earliest
    /// possible global instant (the date read in UTC+14) and the UI shows "时区待核实".
    var tzUnknown: Bool
    /// ISO-8601 UTC instant precomputed by build_data.py ("2027-01-15T11:59:00Z").
    var utc: String?
    var label: String?
    var note: String?

    init(type: DeadlineKind, date: String?, time: String? = "23:59", timezone: String? = "AoE",
         tzUnknown: Bool = false, utc: String? = nil, label: String? = nil, note: String? = nil) {
        self.type = type; self.date = date; self.time = time; self.timezone = timezone
        self.tzUnknown = tzUnknown; self.utc = utc; self.label = label; self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? c.decode(DeadlineKind.self, forKey: .type)) ?? .other
        date = try c.decodeIfPresent(String.self, forKey: .date)
        time = try c.decodeIfPresent(String.self, forKey: .time)
        timezone = try c.decodeIfPresent(String.self, forKey: .timezone)
        tzUnknown = try c.decodeIfPresent(Bool.self, forKey: .tzUnknown) ?? false
        utc = try c.decodeIfPresent(String.self, forKey: .utc)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        note = try c.decodeIfPresent(String.self, forKey: .note)
    }

    /// The instant this deadline closes. Uses the API's `utc` when present, else recomputes it
    /// with the same rules as the web build (ZoneParser), so a hand-edited feed still works.
    var instant: Date? {
        if let utc, let d = ISO8601.parse(utc) { return d }
        guard let date else { return nil }
        return ZoneParser.instant(date: date, time: time, zone: tzUnknown ? nil : timezone)
    }
}

struct Conference: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var seriesId: String
    /// Leaf discipline slug (e.g. "anesthesiology", "cs"); see DisciplineCatalog.top(for:).
    var discipline: String
    var parent: String?
    var name: String
    var fullNameEn: String?
    var fullNameZh: String?
    var fullNameJa: String?
    var url: String?
    var seriesUrl: String?
    var organizer: String?
    var sub: String?
    var tags: [String]
    var tier: Int?
    var rank: [String: String]?
    var year: Int
    var start: String?
    var end: String?
    var city: String?
    var country: String?
    var countryName: String?
    var venue: String?
    var lat: Double?
    var lon: Double?
    var format: ConferenceFormat
    var deadlines: [Deadline]
    var cme: String?
    var source: String?
    var checked: String?
    var confidence: String?
    var notes: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        seriesId = try c.decodeIfPresent(String.self, forKey: .seriesId) ?? id
        discipline = try c.decode(String.self, forKey: .discipline)
        parent = try c.decodeIfPresent(String.self, forKey: .parent)
        name = try c.decode(String.self, forKey: .name)
        fullNameEn = try c.decodeIfPresent(String.self, forKey: .fullNameEn)
        fullNameZh = try c.decodeIfPresent(String.self, forKey: .fullNameZh)
        fullNameJa = try c.decodeIfPresent(String.self, forKey: .fullNameJa)
        url = try c.decodeIfPresent(String.self, forKey: .url)
        seriesUrl = try c.decodeIfPresent(String.self, forKey: .seriesUrl)
        organizer = try c.decodeIfPresent(String.self, forKey: .organizer)
        sub = try c.decodeIfPresent(String.self, forKey: .sub)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        tier = try? c.decodeIfPresent(Int.self, forKey: .tier)
        rank = try? c.decodeIfPresent([String: String].self, forKey: .rank)
        year = try c.decodeIfPresent(Int.self, forKey: .year) ?? 0
        start = try c.decodeIfPresent(String.self, forKey: .start)
        end = try c.decodeIfPresent(String.self, forKey: .end)
        city = try c.decodeIfPresent(String.self, forKey: .city)
        country = try c.decodeIfPresent(String.self, forKey: .country)
        countryName = try c.decodeIfPresent(String.self, forKey: .countryName)
        venue = try c.decodeIfPresent(String.self, forKey: .venue)
        lat = try? c.decodeIfPresent(Double.self, forKey: .lat)
        lon = try? c.decodeIfPresent(Double.self, forKey: .lon)
        format = (try? c.decodeIfPresent(ConferenceFormat.self, forKey: .format)) ?? .inPerson
        deadlines = try c.decodeIfPresent([Deadline].self, forKey: .deadlines) ?? []
        cme = try c.decodeIfPresent(String.self, forKey: .cme)
        source = try c.decodeIfPresent(String.self, forKey: .source)
        checked = try c.decodeIfPresent(String.self, forKey: .checked)
        confidence = try c.decodeIfPresent(String.self, forKey: .confidence)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
    }

    // MARK: Derived

    var hasCoordinate: Bool { lat != nil && lon != nil }

    /// Upper-cased ISO-3166 alpha-2, or nil.
    var countryCode: String? {
        guard let c = country?.uppercased(), c.count == 2, c.allSatisfy({ $0.isLetter }) else { return nil }
        return c
    }

    /// Asset name of the round flag ("flag-us"); "flag-xx" when unknown.
    var flagAsset: String { "flag-" + (countryCode?.lowercased() ?? "xx") }

    /// Display name: "ICML 2027" (the year is appended unless the name already ends with it).
    var displayName: String {
        let y = String(year)
        return (year > 0 && !name.hasSuffix(y)) ? "\(name) \(y)" : name
    }

    /// Long name in the given language ("zh-Hans", "en", "ja"; ko / es / fr use the English name),
    /// falling back like the web app. The short conference name itself is never translated.
    func fullName(language: String) -> String {
        switch language {
        case "zh-Hans": return fullNameZh ?? fullNameEn ?? name
        case "ja": return fullNameJa ?? fullNameEn ?? fullNameZh ?? name
        default: return fullNameEn ?? fullNameZh ?? name
        }
    }

    /// Start of the meeting (00:00 UTC of the start date, as the web app does).
    var startDate: Date? { start.flatMap { ISO8601.day($0) } }
    /// End of the meeting (23:59:59 UTC of end/start date).
    var endDate: Date? { (end ?? start).flatMap { ISO8601.day($0)?.addingTimeInterval(86_399) } }

    /// Deadlines that have an instant, sorted.
    var timedDeadlines: [(deadline: Deadline, at: Date)] {
        deadlines.compactMap { d in d.instant.map { (d, $0) } }.sorted { $0.at < $1.at }
    }

    /// The next deadline strictly after `now`.
    func nextDeadline(after now: Date) -> (deadline: Deadline, at: Date)? {
        timedDeadlines.first { $0.at > now }
    }

    /// The meeting has not finished yet.
    func isUpcoming(at now: Date) -> Bool {
        guard let e = endDate else { return year >= Calendar.utc.component(.year, from: now) }
        return e >= now
    }

    /// Short rank badge text ("CCF-A · CORE A*") — only real ranks, "N" means unranked.
    var rankBadge: String? {
        guard let rank else { return nil }
        var parts: [String] = []
        if let v = rank["ccf"], v != "N" { parts.append("CCF-\(v)") }
        if let v = rank["core"], v != "N" { parts.append("CORE \(v)") }
        if let v = rank["thcpl"], v != "N" { parts.append("THCPL \(v)") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Top-level feed object of all.json and every per-discipline JSON.
struct ConferenceFeed: Codable, Sendable {
    var apiVersion: Int
    var generated: String?
    var conferences: [Conference]

    init(apiVersion: Int = 1, generated: String? = nil, conferences: [Conference]) {
        self.apiVersion = apiVersion; self.generated = generated; self.conferences = conferences
    }

    static func decode(_ data: Data) throws -> ConferenceFeed {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        let feed = try dec.decode(ConferenceFeed.self, from: data)
        guard feed.apiVersion == 1 else { throw FeedError.unsupportedVersion(feed.apiVersion) }
        return feed
    }

    func encoded() throws -> Data {
        let enc = JSONEncoder()
        enc.keyEncodingStrategy = .convertToSnakeCase
        return try enc.encode(self)
    }
}

enum FeedError: Error, Equatable {
    case unsupportedVersion(Int)
    case empty
    /// Older than the data the app already has.
    case stale
}

// MARK: - Date helpers (Linux-safe)

enum ISO8601 {
    private static let lock = NSLock()
    nonisolated(unsafe) private static let full: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f
    }()
    nonisolated(unsafe) private static let frac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()

    /// Parsed instants by string. Deadlines are re-read on every list/sort pass (hundreds of
    /// conferences × several deadlines, many times a second while the UI animates), and
    /// ISO8601DateFormatter is slow, so each distinct string is parsed once.
    nonisolated(unsafe) private static var cache: [String: Date?] = [:]

    static func parse(_ s: String) -> Date? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[s] { return hit }
        let d = full.date(from: s) ?? frac.date(from: s)
        if cache.count > 20_000 { cache.removeAll(keepingCapacity: true) }
        cache[s] = d
        return d
    }

    static func string(_ d: Date) -> String {
        lock.lock(); defer { lock.unlock() }
        return full.string(from: d)
    }

    /// "YYYY-MM-DD" → 00:00 UTC of that day.
    static func day(_ s: String) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var dc = DateComponents(); dc.year = p[0]; dc.month = p[1]; dc.day = p[2]
        return Calendar.utc.date(from: dc)
    }
}

extension Calendar {
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
}
