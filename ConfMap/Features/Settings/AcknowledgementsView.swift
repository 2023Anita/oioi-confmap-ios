// OiOi ConfMap · data sources & licences (texts bundled under Resources/Licenses).

import SwiftUI

struct AcknowledgementsView: View {
    struct Item: Identifiable { let id: String; let title: String; let detail: LocalizedStringKey; let file: String; let url: String }

    private let items: [Item] = [
        Item(id: "data", title: "OiOi ConfMap data", detail: "会议数据（CC BY 4.0）", file: "OiOi-ConfMap-data", url: "https://oioi-academy.com/conferences/"),
        Item(id: "xzx", title: "xzx34/conference-map", detail: "部分学科数据（CC BY 4.0）与代码（MIT）", file: "xzx34-conference-map-MIT", url: "https://github.com/xzx34/conference-map"),
        Item(id: "ccf", title: "ccfddl/ccf-deadlines", detail: "计算机会议数据（MIT）", file: "ccf-deadlines-MIT", url: "https://github.com/ccfddl/ccf-deadlines"),
        Item(id: "geo", title: "GeoNames", detail: "城市坐标（CC BY 4.0）", file: "GeoNames-CC-BY-4.0", url: "https://www.geonames.org/"),
        Item(id: "ne", title: "Natural Earth", detail: "国家边界（公有领域，网页版）", file: "NaturalEarth-public-domain", url: "https://www.naturalearthdata.com/"),
        Item(id: "nasa", title: "NASA Black Marble", detail: "地球夜景贴图（NASA，免版权）", file: "NASA-Black-Marble", url: "https://earthobservatory.nasa.gov/features/NightLights"),
        Item(id: "flags", title: "flag-icons", detail: "国旗图标（MIT）", file: "flag-icons-MIT", url: "https://github.com/lipis/flag-icons"),
        Item(id: "ccby", title: "CC BY 4.0", detail: "许可证全文", file: "CC-BY-4.0", url: "https://creativecommons.org/licenses/by/4.0/"),
    ]

    var body: some View {
        List {
            Section {
                ForEach(items) { it in
                    NavigationLink {
                        LicenseTextView(title: it.title, file: it.file, url: it.url)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: it.title).font(.system(size: 16, weight: .semibold))
                            Text(it.detail).font(.caption).foregroundStyle(DesignTokens.Colors.muted)
                        }
                    }
                }
            } footer: {
                Text("截稿日期以会议官网为准。发现错误请在“设置 → 报告数据错误”告诉我们。")
            }
        }
        .scrollContentBackground(.hidden)
        .tabBarClearance()
        .background(DesignTokens.screenBackground)
        .navigationTitle(Text("数据来源与许可"))
    }
}

private struct LicenseTextView: View {
    let title: String
    let file: String
    let url: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let u = URL(string: url) { Link(destination: u) { Text(verbatim: url).font(.footnote) } }
                Text(verbatim: text).font(DesignTokens.Typography.mono(12, .regular)).textSelection(.enabled)
            }
            .padding(DesignTokens.Spacing.page)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tabBarClearance()
        .background(DesignTokens.screenBackground)
        .navigationTitle(Text(verbatim: title))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var text: String {
        let u = Bundle.main.url(forResource: file, withExtension: "txt", subdirectory: "Licenses")
            ?? Bundle.main.url(forResource: file, withExtension: "txt")
        return u.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }
}
