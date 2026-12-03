import XCTest

final class LanguageTests: XCTestCase {
    func testSixLanguagesWithDistinctAutonyms() {
        XCTAssertEqual(AppLanguage.allCases.map(\.rawValue), ["zh-Hans", "en", "ja", "ko", "es", "fr"])
        XCTAssertEqual(AppLanguage.allCases.map(\.autonym), ["中文（简体）", "English", "日本語", "한국어", "Español", "Français"])
        XCTAssertEqual(Set(AppLanguage.allCases.map(\.autonym)).count, 6)
    }

    func testExplicitChoiceWinsOverDevice() {
        XCTAssertEqual(AppLanguage.resolve(choice: "fr", preferred: ["ja-JP", "en-US"]), .fr)
        XCTAssertEqual(AppLanguage.resolve(choice: "ko", preferred: []), .ko)
        XCTAssertEqual(AppLanguage.resolve(choice: "zh-Hans", preferred: ["es-ES"]), .zhHans)
    }

    func testFollowSystemUsesFirstShippedPreferredLanguage() {
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["es-419", "en-US"]), .es)
        XCTAssertEqual(AppLanguage.resolve(choice: "system", preferred: ["fr-CA"]), .fr)
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["de-DE", "ko-KR", "en"]), .ko)
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["zh-Hans-CN"]), .zhHans)
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["zh-Hant-TW"]), .zhHans)
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["ja_JP"]), .ja)
        XCTAssertEqual(AppLanguage.resolve(choice: "", preferred: ["en-GB"]), .en)
    }

    func testUnsupportedFallsBackToEnglish() {
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: ["de-DE", "it-IT"]), .en)
        XCTAssertEqual(AppLanguage.resolve(choice: nil, preferred: []), .en)
        XCTAssertEqual(AppLanguage.resolve(choice: "pt-BR", preferred: ["ru"]), .en)
        XCTAssertNil(AppLanguage.match("pt-BR"))
    }

    func testLocaleKeepsLanguageAndDeviceRegion() {
        XCTAssertEqual(AppLanguage.fr.locale(region: "CN").identifier, "fr_CN")
        XCTAssertEqual(AppLanguage.ko.locale(region: nil).identifier, "ko")
        XCTAssertTrue(AppLanguage.zhHans.locale(region: "CN").identifier.hasPrefix("zh"))
        XCTAssertTrue(AppLanguage.es.locale(region: "MX").identifier.hasPrefix("es"))
    }

    func testDisciplineNamesInAllSixLanguages() {
        let cat = Fixtures.catalog
        for lang in AppLanguage.allCases.map(\.rawValue) {
            for t in cat.tabs {
                XCTAssertFalse(t.names.pick(lang).isEmpty, "\(t.slug) has no \(lang) name")
                for c in t.children { XCTAssertFalse(c.names.pick(lang).isEmpty, "\(c.slug) has no \(lang) name") }
            }
        }
        // ko / es / fr come from the built-in table (the API only carries zh / en / ja) …
        for t in cat.tabs {
            XCTAssertNotNil(t.names.ko, t.slug); XCTAssertNotNil(t.names.es, t.slug); XCTAssertNotNil(t.names.fr, t.slug)
            for c in t.children {
                XCTAssertNotNil(c.names.ko, c.slug); XCTAssertNotNil(c.names.es, c.slug); XCTAssertNotNil(c.names.fr, c.slug)
            }
        }
        XCTAssertEqual(cat.name(for: "cs", language: "ko"), "컴퓨터과학")
        XCTAssertEqual(cat.name(for: "medicine", language: "es"), "Medicina")
        XCTAssertEqual(cat.name(for: "anesthesiology", language: "fr"), "Anesthésiologie")
        XCTAssertEqual(cat.topName(for: "pain", language: "fr"), "Médecine")
        XCTAssertEqual(DisciplineCatalog.builtIn.name(for: "earth", language: "es"), "Tierra y medio ambiente")
        // … and the names the API does send are untouched
        XCTAssertEqual(cat.name(for: "cs", language: "ja"), "情報科学")
        XCTAssertEqual(cat.name(for: "cs", language: "en"), "Computer Science")
    }

    func testApiNamesWinOverTable() {
        let n = DisciplineNameTable.complete(LocalizedNames(zh: "医学", en: "Medicine", ja: "医学", ko: "의학(API)"), slug: "medicine")
        XCTAssertEqual(n.ko, "의학(API)")
        XCTAssertEqual(n.fr, "Médecine")
        XCTAssertEqual(LocalizedNames(en: "X").pick("fr"), "X")
        XCTAssertEqual(DisciplineNameTable.complete(LocalizedNames(en: "Y"), slug: "unknown").pick("ko"), "Y")
    }

    func testConferenceNamesStayOriginal() {
        let c = Fixtures.simple(id: "icml")
        XCTAssertEqual(c.displayName, "ICML 2027")
        XCTAssertEqual(c.fullName(language: "ko"), c.fullName(language: "en"))
        XCTAssertEqual(c.fullName(language: "fr"), c.fullName(language: "en"))
    }
}
