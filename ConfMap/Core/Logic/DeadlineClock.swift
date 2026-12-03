// OiOi ConfMap · deadline & time-zone math (pure Foundation).
//
// Same rules as the web build (oioi-confmap/scripts/confmap/geoparse.py tz_of + model.deadline_utc):
//  • "AoE" / "Anywhere on Earth" = UTC−12
//  • abbreviations PT/ET/CT/MT/CET/GMT/BST/JST/KST/CST(China) → IANA zones (DST-aware)
//  • IANA names ("America/New_York"), "UTC", "UTC+8", "GMT-3:30", "Etc/GMT+5"
//  • a trailing "(…)" comment is ignored ("AoE (UTC-12)")
//  • missing time = 23:59 local
//  • zone NOT stated → the date is read in UTC+14, the earliest moment that date can end anywhere,
//    so nobody is late because of us. The UI marks such deadlines "时区待核实".

import Foundation

enum ZoneParser {
    static let abbreviations: [String: String] = [
        "PT": "America/Los_Angeles", "PST": "America/Los_Angeles", "PDT": "America/Los_Angeles",
        "ET": "America/New_York", "EST": "America/New_York", "EDT": "America/New_York",
        "CT": "America/Chicago", "CDT": "America/Chicago",
        "MT": "America/Denver", "MST": "America/Denver", "MDT": "America/Denver",
        "CET": "Europe/Paris", "CEST": "Europe/Paris", "GMT": "Europe/London", "BST": "Europe/London",
        "JST": "Asia/Tokyo", "KST": "Asia/Seoul", "CST": "Asia/Shanghai",
    ]
    static let aliases: [String: String] = ["asia/beijing": "Asia/Shanghai"]

    /// Earliest-possible interpretation used when the organiser gave no zone.
    static let earliestZone = TimeZone(secondsFromGMT: 14 * 3600)!

    /// Organiser zone string → TimeZone. nil means "not stated / unparseable".
    static func zone(_ raw: String?) -> TimeZone? {
        guard var n = raw?.trimmingCharacters(in: .whitespaces), !n.isEmpty else { return nil }
        n = n.replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: "–", with: "-")
        if let r = n.range(of: #"\s*\(.*\)\s*$"#, options: .regularExpression) { n.removeSubrange(r) }
        n = n.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { return nil }
        let up = n.uppercased()
        if ["TBD", "TBA", "UNKNOWN", "LOCAL", "?"].contains(up) { return nil }
        if up == "AOE" || up == "ANYWHERE ON EARTH" { return TimeZone(secondsFromGMT: -12 * 3600) }
        if let iana = abbreviations[up] { return TimeZone(identifier: iana) }
        if n.contains("/") {
            if let tz = TimeZone(identifier: aliases[n.lowercased()] ?? n) { return tz }
        }
        // UTC / GMT with optional ±H[:MM]
        let s = up.replacingOccurrences(of: " ", with: "")
        for prefix in ["UTC", "GMT"] where s.hasPrefix(prefix) {
            let rest = s.dropFirst(prefix.count)
            if rest.isEmpty || rest == "+0" || rest == "-0" || rest == "Z" { return TimeZone(secondsFromGMT: 0) }
            guard let sign = rest.first, sign == "+" || sign == "-" else { return nil }
            let body = rest.dropFirst()
            var h = 0, m = 0
            if body.contains(":") {
                let p = body.split(separator: ":")
                guard p.count == 2, let hh = Int(p[0]), let mm = Int(p[1]) else { return nil }
                h = hh; m = mm
            } else if body.count > 2, let v = Int(body) {   // "+0530"
                h = v / 100; m = v % 100
            } else if let v = Int(body) {
                h = v
            } else { return nil }
            guard h <= 14, m < 60 else { return nil }
            let secs = (h * 3600 + m * 60) * (sign == "-" ? -1 : 1)
            return TimeZone(secondsFromGMT: secs)
        }
        return nil
    }

    /// Local date/time in the organiser's zone → instant. `zone == nil` → UTC+14 rule.
    static func instant(date: String, time: String?, zone: String?) -> Date? {
        let dp = date.split(separator: "-").compactMap { Int($0) }
        guard dp.count == 3 else { return nil }
        var h = 23, mi = 59
        if let time, !time.isEmpty {
            let tp = time.split(separator: ":").compactMap { Int($0) }
            if tp.count >= 2 { h = tp[0]; mi = tp[1] }
        }
        let tz = Self.zone(zone) ?? earliestZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        var dc = DateComponents()
        dc.year = dp[0]; dc.month = dp[1]; dc.day = dp[2]; dc.hour = h; dc.minute = mi
        return cal.date(from: dc)
    }
}

/// Countdown split for display ("43 天 11:12:37").
struct Countdown: Equatable, Sendable {
    var days: Int
    var hours: Int
    var minutes: Int
    var seconds: Int
    var totalSeconds: Int

    init(from now: Date, to target: Date) {
        var s = max(0, Int((target.timeIntervalSince(now)).rounded(.down)))
        totalSeconds = s
        days = s / 86_400; s -= days * 86_400
        hours = s / 3600; s -= hours * 3600
        minutes = s / 60; seconds = s - minutes * 60
    }

    var isOver: Bool { totalSeconds == 0 }
    /// "11:12:37"
    var clock: String { String(format: "%02d:%02d:%02d", hours, minutes, seconds) }
    /// "01:13" (hours:minutes, total hours when < 1 day)
    var hoursMinutes: String { String(format: "%02d:%02d", days * 24 + hours, minutes) }
}

enum Urgency: String, Sendable {
    case closed      // already passed
    case critical    // < 24 h
    case soon        // < 7 d
    case normal

    init(secondsLeft: TimeInterval) {
        if secondsLeft <= 0 { self = .closed }
        else if secondsLeft < 86_400 { self = .critical }
        else if secondsLeft < 7 * 86_400 { self = .soon }
        else { self = .normal }
    }
}

enum DeadlineClock {
    /// Ring fill for the countdown ring: full at ≥ 60 days left, empty at 0.
    static let ringWindow: TimeInterval = 60 * 86_400

    static func ringFraction(now: Date, deadline: Date) -> Double {
        let left = deadline.timeIntervalSince(now)
        return min(1, max(0, left / ringWindow))
    }

    /// The organiser's original wall-clock text, e.g. "1月14日 23:59 AoE" style parts.
    /// Returns (date "YYYY-MM-DD", time "HH:MM", zone label) — the UI formats the date per locale.
    static func originalParts(_ d: Deadline) -> (date: String, time: String, zone: String?) {
        (d.date ?? "", d.time ?? "23:59", d.tzUnknown ? nil : d.timezone)
    }

    /// Short label for a fixed UTC offset: "UTC+8", "UTC−5:30", "UTC".
    static func offsetLabel(seconds: Int) -> String {
        if seconds == 0 { return "UTC" }
        let sign = seconds < 0 ? "-" : "+"
        let a = abs(seconds)
        let h = a / 3600, m = (a % 3600) / 60
        return m == 0 ? "UTC\(sign)\(h)" : String(format: "UTC%@%d:%02d", sign, h, m)
    }

    /// Next deadline across a list (skipping passed ones).
    static func next(in list: [Conference], now: Date) -> (conference: Conference, deadline: Deadline, at: Date)? {
        var best: (Conference, Deadline, Date)?
        for c in list {
            guard let n = c.nextDeadline(after: now) else { continue }
            if best == nil || n.at < best!.2 { best = (c, n.deadline, n.at) }
        }
        return best.map { ($0.0, $0.1, $0.2) }
    }

    /// All future deadlines as flat rows, sorted (used by the 截稿 tab and widgets).
    static func upcomingRows(_ list: [Conference], now: Date, limit: Int? = nil) -> [DeadlineRow] {
        var rows: [DeadlineRow] = []
        for c in list {
            for (d, at) in c.timedDeadlines where at > now {
                rows.append(DeadlineRow(conference: c, deadline: d, at: at))
            }
        }
        rows.sort { $0.at < $1.at || ($0.at == $1.at && $0.conference.name < $1.conference.name) }
        if let limit { return Array(rows.prefix(limit)) }
        return rows
    }
}

struct DeadlineRow: Identifiable, Hashable, Sendable {
    var conference: Conference
    var deadline: Deadline
    var at: Date
    var id: String { "\(conference.id)#\(deadline.type.rawValue)#\(Int(at.timeIntervalSince1970))" }
}
