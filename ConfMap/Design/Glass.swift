// OiOi ConfMap · Liquid Glass with iOS 18 fallback (adapted from OiOi Data Cosmos, same author, MIT).
// Copyright (c) 2026 Lixin Yin. Code: MIT License.
//
// Liquid Glass：iOS 26 用系统 glassEffect；iOS 18–25 降级为 .ultraThinMaterial + 顶部高光描边。
// 原则（视觉稿）：内容永远在玻璃之上，3D 只在背景层。

import SwiftUI

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = DesignTokens.Radius.card
    var tint: Color? = nil
    var interactive: Bool = false
    var strokeColor: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(glass, in: shape)
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .background {
                        if let tint { shape.fill(tint.opacity(0.12)) }
                    }
                    .overlay(
                        shape.strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.06)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 18, y: 12)
            }
        }
        .overlay {
            if let strokeColor {
                shape.strokeBorder(strokeColor.opacity(0.85), lineWidth: 1.5)
            }
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var g = Glass.regular
        if let tint { g = g.tint(tint.opacity(0.18)) }
        if interactive { g = g.interactive() }
        return g
    }
}

extension View {
    /// 玻璃卡片。strokeColor 用于需要强调的卡片（如全息卡的青色描边）。
    func glassCard(cornerRadius: CGFloat = DesignTokens.Radius.card, tint: Color? = nil,
                   interactive: Bool = false, stroke: Color? = nil) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive, strokeColor: stroke))
    }

    /// 玻璃按钮样式：iOS 26 .glass / .glassProminent，旧系统 bordered / borderedProminent。
    @ViewBuilder
    func glassButton(prominent: Bool = false, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent).tint(tint)
            } else {
                self.buttonStyle(.glass).tint(tint)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent).tint(tint)
            } else {
                self.buttonStyle(.bordered).tint(tint ?? .white)
            }
        }
    }

    /// 页面内容的统一宽度（iPad 居中、限宽）。
    func readableColumn() -> some View {
        frame(maxWidth: DesignTokens.readableWidth).frame(maxWidth: .infinity)
    }
}

/// 一组需要互相融合的玻璃元素（iOS 26 GlassEffectContainer；旧系统直接排版）。
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

// MARK: - 统一操作按钮

/// 统一的操作按钮：约 15pt 半粗体、单行（必要时缩到 85%）、固定高度胶囊。
/// prominent = 青色实心主按钮（文字深色）；否则为玻璃次按钮。compact = 按内容宽度的小号按钮。
struct ActionButtonStyle: ButtonStyle {
    var prominent = false
    var tint: Color = DesignTokens.Colors.accent
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        ActionButtonBody(configuration: configuration, prominent: prominent, tint: tint, compact: compact)
    }
}

private struct ActionButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    let tint: Color
    let compact: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = Capsule(style: .continuous)
        let label = configuration.label
            .font(compact ? DesignTokens.Typography.buttonSmall : DesignTokens.Typography.button)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundStyle(prominent ? DesignTokens.Colors.onCyan : DesignTokens.Colors.ink)
            .padding(.horizontal, compact ? 12 : 14)
            .frame(maxWidth: compact ? nil : .infinity)
            .frame(height: compact ? DesignTokens.Control.smallHeight : DesignTokens.Control.height)
            .background { if prominent { shape.fill(tint.opacity(0.92)) } }
            .contentShape(shape)
        Group {
            if #available(iOS 26.0, *) {
                label.glassEffect(.regular.interactive(), in: shape)
            } else {
                label
                    .background { if !prominent { shape.fill(.ultraThinMaterial) } }
                    .overlay(shape.strokeBorder(Color.white.opacity(prominent ? 0.28 : 0.18), lineWidth: 1))
            }
        }
        .opacity(isEnabled ? 1 : 0.45)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
        .dynamicTypeSize(...DesignTokens.TypeCap.controls)
    }
}

extension View {
    /// 统一操作按钮样式（见 ActionButtonStyle）。
    func actionButton(prominent: Bool = false, tint: Color = DesignTokens.Colors.accent,
                      compact: Bool = false) -> some View {
        buttonStyle(ActionButtonStyle(prominent: prominent, tint: tint, compact: compact))
    }
}

/// 底部操作栏：放进 .safeAreaInset(edge: .bottom)，滚动内容自动让位；
/// 自带足够不透明的玻璃底 + 顶部渐隐，正文不会从按钮底下透出来。
struct ActionBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 10) { content() }
            .padding(.horizontal, DesignTokens.Spacing.page)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .readableColumn()
            .background { ActionBarBackdrop() }
    }
}

private struct ActionBarBackdrop: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            LinearGradient(colors: [DesignTokens.Colors.bg0.opacity(0.6), DesignTokens.Colors.bg0.opacity(0.94)],
                           startPoint: .top, endPoint: .bottom)
        }
        .mask(
            LinearGradient(stops: [.init(color: .clear, location: 0),
                                   .init(color: .black, location: 0.3),
                                   .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        )
        .padding(.top, -24)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Extra bottom room for a tab's scroll view so its last row and footer scroll fully above the
    /// floating tab bar (applies to ScrollView / List / Form content, on top of the safe area).
    func tabBarClearance() -> some View {
        contentMargins(.bottom, 64, for: .scrollContent)
    }
}
