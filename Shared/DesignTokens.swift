// OiOi ConfMap · design tokens (from ios-design/v1/src/common.css — approved visual v1).
// --bg #050A18  --bg2 #0a1530  --cyan #4FF5FF  --violet #A78BFA  --violet2 #B794FF
// --text #E8F6FF  --muted #8EA6C2  --danger #FF5C8A  --warn #FFB547  --ok #5BF5A0
// Fonts: Inter → SF Pro (system), JetBrains Mono → SF Mono (.monospaced, tabular digits).

import SwiftUI
import UIKit

enum DesignTokens {
    enum Colors {
        static let bg0 = Color(hex: "#050A18")
        static let bg1 = Color(hex: "#0A1530")
        static let bgGlow = Color(hex: "#0B1838")
        static let cyan = Color(hex: "#4FF5FF")
        static let cyanLight = Color(hex: "#8FFAFF")
        static let violet = Color(hex: "#A78BFA")
        static let violet2 = Color(hex: "#B794FF")
        static let ink = Color(hex: "#E8F6FF")
        static let muted = Color(hex: "#8EA6C2")
        static let danger = Color(hex: "#FF5C8A")
        static let warn = Color(hex: "#FFB547")
        static let ok = Color(hex: "#5BF5A0")
        static let onCyan = Color(hex: "#04121C")
        static let accent = cyan
    }

    enum Radius {
        static let card: CGFloat = 26
        static let row: CGFloat = 22
        static let chip: CGFloat = 17
        static let holo: CGFloat = 30
    }

    enum Spacing {
        static let page: CGFloat = 18
        static let row: CGFloat = 10
    }

    enum Control {
        static let height: CGFloat = 48
        static let smallHeight: CGFloat = 34
    }

    static let readableWidth: CGFloat = 720

    enum Typography {
        static let largeTitle = Font.system(size: 34, weight: .heavy)
        static let title = Font.system(size: 22, weight: .bold)
        static let rowTitle = Font.system(size: 18, weight: .bold)
        static let body = Font.system(size: 15, weight: .regular)
        static let caption = Font.system(size: 12, weight: .semibold)
        static let button = Font.system(size: 15, weight: .semibold)
        static let buttonSmall = Font.system(size: 13, weight: .semibold)
        static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
            .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
        }
    }

    enum TypeCap {
        static let controls: DynamicTypeSize = .accessibility1
    }

    /// Background of every screen: radial navy glow (".screen" in common.css), or black (OLED theme).
    static var screenBackground: some View { ScreenBackground() }

    /// Countdown colour by urgency.
    static func color(for urgency: Urgency) -> Color {
        switch urgency {
        case .closed: return Colors.muted
        case .critical: return Colors.danger
        case .soon: return Colors.warn
        case .normal: return Colors.cyan
        }
    }
}

extension Color {
    init(hex: String) {
        let (r, g, b) = Hex.rgb(hex)
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}

/// Round flag from the asset catalog ("flag-us"), with a neutral globe glyph when missing.
struct FlagCircle: View {
    var code: String?
    var size: CGFloat
    var ring: Color? = nil

    var body: some View {
        let name = "flag-" + (code?.lowercased() ?? "xx")
        ZStack {
            if UIImage(named: name) != nil {
                Image(name).resizable().scaledToFill()
            } else {
                Circle().fill(DesignTokens.Colors.bg1)
                Image(systemName: "globe").font(.system(size: size * 0.5)).foregroundStyle(DesignTokens.Colors.muted)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 0.5))
        .overlay {
            if let ring { Circle().strokeBorder(ring, lineWidth: max(1.5, size * 0.06)).padding(-max(2, size * 0.07)) }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Countdown ring

struct CountdownRing: View {
    var fraction: Double
    var color: Color
    var lineWidth: CGFloat = 4

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.015, fraction))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.7), radius: lineWidth * 1.5)
        }
        .accessibilityHidden(true)
    }
}

private struct OLEDThemeKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var oledTheme: Bool {
        get { self[OLEDThemeKey.self] }
        set { self[OLEDThemeKey.self] = newValue }
    }
}

struct ScreenBackground: View {
    @Environment(\.oledTheme) private var oled
    var body: some View {
        Group {
            if oled {
                Color.black
            } else {
                RadialGradient(colors: [DesignTokens.Colors.bgGlow, DesignTokens.Colors.bg0, Color(hex: "#03060F")],
                               center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: 700)
            }
        }
        .ignoresSafeArea()
    }
}
