// OiOi ConfMap · the six UI languages and how the in-app choice resolves (pure Foundation, unit-tested).
// The app/widget glue (bundle override, App Group storage) lives in Shared/AppLocalization.swift.

import Foundation

/// A UI language the app ships (String Catalog localisation code as raw value).
enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case zhHans = "zh-Hans"
    case en
    case ja
    case ko
    case es
    case fr

    /// The language's name in itself — what the picker shows, whatever the current UI language.
    var autonym: String {
        switch self {
        case .zhHans: return "中文（简体）"
        case .en: return "English"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .es: return "Español"
        case .fr: return "Français"
        }
    }

    /// BCP-47 language part used for formatting ("zh-Hans", "en", …).
    var languageTag: String { rawValue }

    /// Best match for one BCP-47 tag from `Locale.preferredLanguages` ("fr-CA", "zh-Hant-TW", "es-419"),
    /// nil when the app does not ship that language. All Chinese variants map to Simplified Chinese
    /// (the only Chinese localisation), which reads better for zh-Hant users than an English fallback.
    static func match(_ tag: String) -> AppLanguage? {
        let t = tag.replacingOccurrences(of: "_", with: "-").lowercased()
        let primary = t.split(separator: "-").first.map(String.init) ?? t
        switch primary {
        case "zh": return .zhHans
        case "en": return .en
        case "ja": return .ja
        case "ko": return .ko
        case "es": return .es
        case "fr": return .fr
        default: return nil
        }
    }

    /// Language from the device's ordered preference list; English when none is shipped.
    static func fromPreferred(_ preferred: [String]) -> AppLanguage {
        for p in preferred { if let l = match(p) { return l } }
        return .en
    }

    /// The language in use: an explicit in-app choice wins; "system"/nil/unknown follows the device.
    static func resolve(choice: String?, preferred: [String]) -> AppLanguage {
        if let choice, let l = AppLanguage(rawValue: choice) { return l }
        return fromPreferred(preferred)
    }

    /// Locale for dates, weekdays, numbers and country names: this language + the device's region,
    /// so e.g. French on a Chinese-region phone formats in French but keeps the user's region.
    func locale(region: String?) -> Locale {
        let lang = rawValue.replacingOccurrences(of: "-", with: "_")   // "zh_Hans"
        if let region, !region.isEmpty { return Locale(identifier: "\(lang)_\(region)") }
        return Locale(identifier: lang)
    }
}

/// Discipline names the API does not carry yet (meta.json has zh / en / ja). Keyed by slug.
enum DisciplineNameTable {
    /// slug → (ko, es, fr)
    static let names: [String: (String, String, String)] = [
        "medicine": ("의학", "Medicina", "Médecine"),
        "cs": ("컴퓨터과학", "Informática", "Informatique"),
        "life": ("생명과학", "Ciencias de la vida", "Sciences de la vie"),
        "physics": ("물리·천문학", "Física y astronomía", "Physique et astronomie"),
        "math": ("수학", "Matemáticas", "Mathématiques"),
        "earth": ("지구·환경", "Tierra y medio ambiente", "Terre et environnement"),
        "engineering": ("공학", "Ingeniería", "Ingénierie"),
        "social": ("사회과학", "Ciencias sociales", "Sciences sociales"),
        "anesthesiology": ("마취통증의학", "Anestesiología", "Anesthésiologie"),
        "critical-care": ("중환자의학", "Medicina intensiva", "Médecine intensive-réanimation"),
        "pain": ("통증의학", "Medicina del dolor", "Médecine de la douleur"),
        "medical-ai": ("의료 AI·의료정보학", "IA médica e informática médica", "IA médicale et informatique médicale"),
        "general-medicine": ("임상의학 종합 (주요 국제 학회)", "Medicina general y clínica", "Médecine générale et clinique"),
        "medicine-cn": ("중국·동아시아 전국 의학 학회", "Congresos médicos nacionales de China y Asia Oriental",
                        "Congrès médicaux nationaux de Chine et d'Asie de l'Est"),
        "medicine-specialties": ("임상 전문 분야", "Especialidades clínicas", "Spécialités cliniques"),
    ]

    /// Fills missing ko / es / fr names from the table (names sent by the API always win).
    static func complete(_ n: LocalizedNames, slug: String) -> LocalizedNames {
        guard let t = names[slug] else { return n }
        var out = n
        if out.ko == nil { out.ko = t.0 }
        if out.es == nil { out.es = t.1 }
        if out.fr == nil { out.fr = t.2 }
        return out
    }
}
