// OiOi ConfMap · first-launch discipline picker (ios-design/v1/screens/04-discipline-picker.png).
// Optional and skippable; default = 全部学科 (empty set). Also reused from Settings.

import SwiftUI

struct DisciplinePickerView: View {
    @Environment(AppModel.self) private var model
    @State private var chosen: Set<String>
    var onDone: (Set<String>) -> Void

    init(initial: Set<String>, onDone: @escaping (Set<String>) -> Void) {
        _chosen = State(initialValue: initial)
        self.onDone = onDone
    }

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        let counts = model.index.disciplineCounts(model.index.filter(ConferenceFilter(), now: model.now))
        let total = counts.values.reduce(0, +)
        ZStack {
            DesignTokens.screenBackground
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center) {
                        Text(verbatim: "WELCOME · \(LS("欢迎"))").font(DesignTokens.Typography.mono(13, .bold)).foregroundStyle(DesignTokens.Colors.cyan)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 8)
                        LanguageMenu()
                    }
                    .padding(.top, 30)
                    Text("你关注哪些学科？").font(.system(size: 32, weight: .heavy)).foregroundStyle(DesignTokens.Colors.ink)
                        .minimumScaleFactor(0.7)
                    Text("默认显示全部学科的会议与截稿。也可以只选几个，之后随时在「设置」中更改。")
                        .font(.system(size: 15)).foregroundStyle(DesignTokens.Colors.muted)

                    Button { Haptics.tap(); chosen = [] } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "globe.americas.fill").font(.system(size: 30)).foregroundStyle(DesignTokens.Colors.cyan)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text("全部学科").font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                                    Text("默认").font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize().padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Capsule().fill(DesignTokens.Colors.cyan.opacity(0.2)))
                                }
                                Text("\(total) 场会议 · \(model.catalog.tabs.count) 个学科").font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted)
                            }
                            Spacer()
                            Image(systemName: chosen.isEmpty ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
                                .foregroundStyle(chosen.isEmpty ? DesignTokens.Colors.cyan : DesignTokens.Colors.muted)
                        }
                        .foregroundStyle(DesignTokens.Colors.ink)
                        .padding(16)
                        .glassCard(stroke: chosen.isEmpty ? DesignTokens.Colors.cyan : nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen.isEmpty ? .isSelected : [])

                    Text("或只看这些（可多选）").font(.system(size: 14, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
                        .padding(.top, 4)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(model.catalog.tabs) { t in
                            let on = chosen.contains(t.slug)
                            Button {
                                Haptics.tap()
                                if on { chosen.remove(t.slug) } else { chosen.insert(t.slug) }
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Circle().fill(Color(hex: t.color)).frame(width: 12, height: 12).shadow(color: Color(hex: t.color), radius: 5)
                                        Spacer()
                                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(on ? Color(hex: t.color) : DesignTokens.Colors.muted)
                                    }
                                    Text(verbatim: t.names.pick(model.language)).font(.system(size: 16, weight: .bold)).lineLimit(2)
                                        .minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                                    Text("\(counts[t.slug] ?? 0) 场").font(DesignTokens.Typography.mono(12)).foregroundStyle(DesignTokens.Colors.muted)
                                }
                                .foregroundStyle(DesignTokens.Colors.ink)
                                .padding(14)
                                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                                .glassCard(cornerRadius: 22, stroke: on ? Color(hex: t.color) : nil)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Color.clear.frame(height: 120)
                }
                .padding(.horizontal, 22)
                .readableColumn()
            }
        }
        .onChange(of: chosen) { _, v in model.pickerDraft = v }
        .safeAreaInset(edge: .bottom) {
            ActionBar {
                VStack(spacing: 8) {
                    Button("开始探索") { Haptics.success(); onDone(chosen) }.actionButton(prominent: true)
                    Button("跳过，显示全部学科") { onDone([]) }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
    }
}
