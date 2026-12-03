// OiOi ConfMap · in-app language switching (app + widget extension).
// Adapted from OiOi Sleep Magic's AppLocalization (same author, MIT).
import Foundation
import ObjectiveC

/// The language the user picked in the app (Settings → Language, or the globe
/// button on the first onboarding screen).
enum AppLanguageChoice: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"
    case ja

    var id: String { rawValue }
}

/// In-app language switching for the app AND the widget extension.
///
/// How every piece of text follows the choice without a relaunch:
/// 1. `install()` swaps `Bundle.main`'s class for a subclass whose
///    `localizedString(forKey:value:table:)` reads from the chosen `.lproj`.
///    SwiftUI `Text("key")`, `Label`, `Button`, `Section`, `Toggle`,
///    `navigationTitle` etc. all resolve their `LocalizedStringKey` through
///    `Bundle.main`, so they follow it.
/// 2. `L("…")` (used instead of `String(localized:)`) passes the chosen
///    `.lproj` bundle explicitly.
/// 3. The app root injects `.environment(\.locale, AppLocalization.locale)`
///    (pickers, `Text(date, style:)`, and any lookup SwiftUI does by locale)
///    and is re-created with `.id(...)` when the choice changes.
/// 4. `copy library language and the date formatters use
///    `resolvedCode` / `locale`.
/// The choice lives in the App Group so the widget / Live Activity read it too.
enum AppLocalization {
    static let storageKey = "confmap.language"
    static let supported = ["en", "zh-Hans", "ja"]

    /// Shared App Group defaults (same suite as SharedStore.defaults).
    static let store: UserDefaults = UserDefaults(suiteName: "group.com.oioiacademy.confmap") ?? .standard

    /// Set by Settings right before a switch so the rebuilt UI can reopen it.
    static var reopenSettingsAfterSwitch = false

    static var choice: AppLanguageChoice {
        AppLanguageChoice(rawValue: store.string(forKey: storageKey) ?? "") ?? .system
    }

    /// Saves the choice. Also writes `AppleLanguages` for this app so
    /// system-drawn UI (share sheet, permission alerts, …) follows from the
    /// next launch; "Follow system" removes that override.
    static func set(_ newChoice: AppLanguageChoice) {
        if newChoice == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([newChoice.rawValue], forKey: "AppleLanguages")
        }
        store.set(newChoice.rawValue, forKey: storageKey)
    }

    /// "en", "zh-Hans" or "ja": the localization actually in use.
    static var resolvedCode: String {
        switch choice {
        case .en: return "en"
        case .zhHans: return "zh-Hans"
        case .ja: return "ja"
        case .system: return systemCode
        }
    }

    /// The device's language, ignoring an earlier in-app choice still cached
    /// in this process. (`AppleLanguages` read from defaults falls back to the
    /// system-wide list once the app-level override is removed.)
    private static var systemCode: String {
        let prefs = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? Locale.preferredLanguages
        for raw in prefs {
            let p = raw.lowercased()
            if p.hasPrefix("zh") { return "zh-Hans" }
            if p.hasPrefix("ja") { return "ja" }
            if p.hasPrefix("en") { return "en" }
        }
        return "en"
    }

    /// Locale for formatting and the SwiftUI environment: chosen language,
    /// the device's region.
    static var locale: Locale {
        let region = Locale.current.region
        switch resolvedCode {
        case "zh-Hans":
            return Locale(languageCode: Locale.LanguageCode("zh"), script: Locale.Script("Hans"), languageRegion: region)
        case "ja":
            return Locale(languageCode: Locale.LanguageCode("ja"), script: nil, languageRegion: region)
        default:
            return Locale(languageCode: Locale.LanguageCode("en"), script: nil, languageRegion: region)
        }
    }

    // MARK: Bundles

    private static var bundleCache: [String: Bundle] = [:]
    private static let lock = NSLock()

    /// The `.lproj` bundle for the chosen language (nil if not found).
    static var lprojBundle: Bundle? {
        let code = resolvedCode
        lock.lock()
        defer { lock.unlock() }
        if let cached = bundleCache[code] { return cached }
        guard let path = originalMainBundlePath(forLproj: code), let b = Bundle(path: path) else { return nil }
        bundleCache[code] = b
        return b
    }

    private static func originalMainBundlePath(forLproj code: String) -> String? {
        // Bundle.main.path(forResource:ofType:) is not localized, so the swap below doesn't affect it.
        Bundle.main.path(forResource: code, ofType: "lproj")
            ?? Bundle.main.path(forResource: code.lowercased(), ofType: "lproj")
    }

    private static var installed = false

    /// Call once at launch (app `init`, widget bundle `init`).
    static func install() {
        lock.lock()
        defer { lock.unlock() }
        guard !installed else { return }
        installed = true
        object_setClass(Bundle.main, AppLocalizedMainBundle.self)
    }
}

/// Bundle.main's class after `AppLocalization.install()`.
private final class AppLocalizedMainBundle: Bundle, @unchecked Sendable {
    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        if let b = AppLocalization.lprojBundle {
            return b.localizedString(forKey: key, value: value, table: tableName)
        }
        return super.localizedString(forKey: key, value: value, table: tableName)
    }
}

extension Bundle {
    /// The chosen language's `.lproj` (falls back to `.main`).
    static var appLocalized: Bundle { AppLocalization.lprojBundle ?? .main }
}

/// `String(localized:)` in the language chosen in the app.
func L(_ value: String.LocalizationValue) -> String {
    String(localized: value, bundle: .appLocalized, locale: AppLocalization.locale)
}

/// Plain key lookup in the chosen language. Values go in as `{name}` tokens
/// (see `String.filled`) so no printf-style formats are involved.
func LS(_ key: String) -> String {
    Bundle.appLocalized.localizedString(forKey: key, value: key, table: nil)
}

extension String {
    /// Replaces `{name}` tokens.
    func filled(_ values: [String: String]) -> String {
        var s = self
        for (k, v) in values { s = s.replacingOccurrences(of: "{\(k)}", with: v) }
        return s
    }
}
