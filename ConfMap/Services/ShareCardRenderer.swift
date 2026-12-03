// OiOi ConfMap · share image of the hologram card (ImageRenderer → PNG-backed SwiftUI Image).

import SwiftUI

@MainActor
enum ShareCardRenderer {
    static func render(_ c: Conference, model: AppModel) -> Image? {
        let view = VStack(spacing: 18) {
            HologramCardContent(conference: c, interactive: false, frozenNow: Date())
            HStack(spacing: 8) {
                Text(verbatim: "OiOi ConfMap").font(.system(size: 15, weight: .heavy)).foregroundStyle(DesignTokens.Colors.cyan)
                Text(verbatim: "· oioi-academy.com").font(.system(size: 13, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
            }
        }
        .padding(28)
        .frame(width: 430)
        .background(RadialGradient(colors: [DesignTokens.Colors.bgGlow, DesignTokens.Colors.bg0], center: .center, startRadius: 0, endRadius: 520))
        .environment(model)
        .environment(\.locale, AppLocalization.locale)
        .environment(\.colorScheme, .dark)

        let r = ImageRenderer(content: view)
        r.scale = 3
        guard let ui = r.uiImage else { return nil }
        return Image(uiImage: ui)
    }
}
