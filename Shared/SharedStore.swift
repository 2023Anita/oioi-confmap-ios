// OiOi ConfMap · App Group storage shared by the app, widgets and the Live Activity.
// Compiled into both targets. Nothing here leaves the device except the favourites blob that the
// app (not the widget) mirrors to the user's own iCloud key-value store.

import Foundation

enum SharedStore {
    static let appGroup = "group.com.oioiacademy.confmap"

    /// App Group defaults (falls back to .standard in previews / unsigned test builds).
    static let defaults: UserDefaults = UserDefaults(suiteName: appGroup) ?? .standard

    static func writeSnapshot(_ s: WidgetSnapshot) {
        defaults.set(s.encoded(), forKey: WidgetSnapshot.key)
    }

    static func readSnapshot() -> WidgetSnapshot? {
        defaults.data(forKey: WidgetSnapshot.key).flatMap(WidgetSnapshot.decode)
    }
}

/// UserDefaults as a KeyValueBacking.
final class DefaultsBacking: KeyValueBacking {
    let defaults: UserDefaults
    init(_ defaults: UserDefaults) { self.defaults = defaults }
    func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    func set(_ data: Data?, forKey key: String) {
        if let data { defaults.set(data, forKey: key) } else { defaults.removeObject(forKey: key) }
    }
}

#if canImport(UIKit)
/// iCloud key-value store as a KeyValueBacking (requires the
/// com.apple.developer.ubiquity-kvstore-identifier entitlement; silently local-only without iCloud).
final class CloudBacking: KeyValueBacking {
    let store = NSUbiquitousKeyValueStore.default
    func data(forKey key: String) -> Data? { store.data(forKey: key) }
    func set(_ data: Data?, forKey key: String) {
        if let data { store.set(data, forKey: key) } else { store.removeObject(forKey: key) }
        store.synchronize()
    }
}
#endif

/// Deep links: confmap://conference/<id>, confmap://deadlines
enum DeepLink {
    static let scheme = "confmap"

    static func conference(_ id: String) -> URL {
        var c = URLComponents(); c.scheme = scheme; c.host = "conference"; c.path = "/" + id
        return c.url ?? URL(string: "confmap://deadlines")!
    }

    static let deadlines = URL(string: "confmap://deadlines")!

    /// Conference id from a deep link, nil for other links.
    static func conferenceId(_ url: URL) -> String? {
        guard url.scheme == scheme, url.host == "conference" else { return nil }
        let id = url.path.hasPrefix("/") ? String(url.path.dropFirst()) : url.path
        return id.removingPercentEncoding ?? id
    }
}
