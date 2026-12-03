import XCTest

/// Drives the real app through the promo-video flow while .github/workflows/promo-record.yml
/// records the simulator screen. Not part of CI; each step prints "PROMO <t> <step>" so the
/// recording can be cut against the log. Debug build only (uses -confmap.qa.* launch arguments).
final class PromoFlowUITests: XCTestCase {
    let favs = "acl27,ijcai27,naacl27,midl-2027,euroanaesthesia-2027,egu-2027"
    var t0 = Date()

    func mark(_ s: String) { print(String(format: "PROMO %.2f %@", Date().timeIntervalSince(t0), s)) }

    func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                               "-confmap.qa.onboarded", "YES", "-confmap.qa.favorites", favs] + extra
        app.launch()
        return app
    }

    func testPromoFlow() throws {
        continueAfterFailure = true
        t0 = Date()
        // Warm-up: first launch compiles the globe shaders.
        var app = launch(); sleep(20); app.terminate()
        mark("START")
        app = launch()
        mark("globe"); sleep(7)
        let globe = app.otherElements["3D 地球"].firstMatch
        if globe.exists {
            mark("drag"); globe.swipeLeft(velocity: 250); sleep(3)
        }
        let japan = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "日本")).firstMatch
        if japan.waitForExistence(timeout: 3) {
            mark("tap-japan"); japan.tap(); sleep(3)
            let acl = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "ACL")).firstMatch
            if acl.waitForExistence(timeout: 2) { mark("tap-acl"); acl.tap() }
        } else {
            mark("japan-missing-relaunch"); app.terminate(); app = launch(["-confmap.qa.open", "acl27"])
        }
        mark("card"); sleep(8)
        let fav = app.buttons["已收藏"].firstMatch
        if fav.exists { mark("unfav"); fav.tap(); sleep(1) }
        let star = app.buttons["收藏"].firstMatch
        if star.exists { mark("fav"); star.tap(); sleep(3) }
        let close = app.buttons["关闭"].firstMatch
        if close.exists { mark("close"); close.tap(); sleep(2) }

        mark("deadlines"); app.tabBars.buttons["截稿"].tap(); sleep(3)
        app.swipeUp(velocity: 300); sleep(2); app.swipeUp(velocity: 300); sleep(2)
        mark("mine"); app.tabBars.buttons["我的"].tap(); sleep(5)
        mark("settings"); app.tabBars.buttons["设置"].tap(); sleep(2)
        for lang in ["English", "日本語", "한국어", "Español", "Français", "简体中文"] {
            let menu = app.buttons["语言"].firstMatch
            guard menu.waitForExistence(timeout: 3) else { break }
            menu.tap(); sleep(1)
            let item = app.buttons[lang].firstMatch
            if item.waitForExistence(timeout: 2) { mark("lang-\(lang)"); item.tap(); sleep(2) }
            else { mark("lang-missing-\(lang)"); app.tap() }
        }
        app.terminate()
        mark("picker"); app = launch(["-confmap.qa.picker", "YES"]); sleep(6)
        app.swipeUp(velocity: 250); sleep(3)
        mark("END")
    }
}
