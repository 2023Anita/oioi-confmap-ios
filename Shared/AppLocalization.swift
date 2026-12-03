// OiOi ConfMap · in-app language switching (app + widget extension).
// Adapted from OiOi Sleep Magic's AppLocalization (same author, MIT).
import Foundation
import ObjectiveC

/// The language the user picked in the app (Settings → Language, or the language menu on the
/// first-launch discipline picker). Raw values are String Catalog codes; "system" follows the device.
enum AppLanguageChoice: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case en
    case ja
    case ko
    case es
    case fr

    var id: String { rawValue }

    /// nil for "follow system".
    var language: AppLanguage? { AppLanguage(rawValue: rawValue) }

    /// Shown in the picker: each language in its own name ("跟随系统" is translated instead).
    var autonym: String? { language?.autonym }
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
/// 3. The app root injects `.environment(\.locale, model.locale)` (dates,
///    weekdays, numbers, pickers) and is re-created with `.id(language)` when
///    the choice changes; widgets / Live Activity inject `AppLocalization.locale`.
/// 4. Discipline names (`LocalizedNames.pick`), country names
///    (`locale.localizedString(forRegionCode:)`), notifications, Spotlight and
///    App Intents use `resolvedCode` / `locale`. Conference names stay original.
/// The choice lives in the App Group so the widget / Live Activity read it too.
/// Resolution logic (six languages, device fallback) is in Core/Logic/Languages.swift.
enum AppLocalization {
    static let storageKey = "confmap.language"
    static let supported = AppLanguage.allCases.map(\.rawValue)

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

    /// The language actually in use (choice, else the device's preferred languages; English fallback).
    static var language: AppLanguage {
        AppLanguage.resolve(choice: choice == .system ? nil : choice.rawValue, preferred: systemPreferred)
    }

    /// "zh-Hans", "en", "ja", "ko", "es" or "fr": the String Catalog localization in use.
    static var resolvedCode: String { language.rawValue }

    /// The device's language list, ignoring an earlier in-app choice still cached
    /// in this process. (`AppleLanguages` read from defaults falls back to the
    /// system-wide list once the app-level override is removed; the widget
    /// extension never has an override, so it reads the device list.)
    private static var systemPreferred: [String] {
        UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? Locale.preferredLanguages
    }

    /// Locale for formatting (dates, weekdays, numbers, country names) and the SwiftUI
    /// environment: the chosen language with the device's region.
    static var locale: Locale { language.locale(region: Locale.current.region?.identifier) }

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
