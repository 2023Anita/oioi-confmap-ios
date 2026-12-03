// OiOi ConfMap · shared UI pieces: discipline chips, countdown ring, flag badge with discipline ring,
// glass pill, scope segmented control, deadline row.

import SwiftUI

// MARK: - Discipline chip (".chip" / ".chip.on")

struct DisciplineChip: View {
    var title: String
    var color: Color
    var count: Int?
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8).shadow(color: color, radius: 4)
                Text(verbatim: title).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                if let count {
                    Text(verbatim: "\(count)").font(DesignTokens.Typography.mono(11))
                        .foregroundStyle(selected ? DesignTokens.Colors.onCyan.opacity(0.65) : DesignTokens.Colors.muted)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .foregroundStyle(selected ? DesignTokens.Colors.onCyan : DesignTokens.Colors.ink.opacity(0.9))
            .background {
                if selected {
                    Capsule().fill(LinearGradient(colors: [DesignTokens.Colors.cyanLight, DesignTokens.Colors.cyan],
                                                  startPoint: .top, endPoint: .bottom))
                        .shadow(color: DesignTokens.Colors.cyan.opacity(0.45), radius: 9)
                }
            }
            .glassCard(cornerRadius: 17)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Flag badge (globe overlay): round flag, discipline-share ring, count bubble

struct FlagBadge: View {
    var code: String?
    var count: Int
    var shares: [(slug: String, fraction: Double)]
    var colorFor: (String) -> Color
    var diameter: CGFloat
    var isGroup: Bool = false
    var highlighted: Bool = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                Circle().fill(DesignTokens.Colors.bg0)
                ForEach(Array(DisciplineRing.segments(shares).enumerated()), id: \.offset) { _, seg in
                    Circle()
                        .trim(from: seg.start, to: seg.end)
                        .stroke(colorFor(seg.slug), style: StrokeStyle(lineWidth: 3, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
                .padding(1.5)
                FlagCircle(code: code, size: diameter - 8)
                    .overlay(Circle().strokeBorder(Color(hex: "#071026"), lineWidth: 1.5))
            }
            .frame(width: diameter, height: diameter)
            .shadow(color: DesignTokens.Colors.cyan.opacity(highlighted ? 0.8 : 0.35), radius: highlighted ? 12 : 7)
            .shadow(color: .black.opacity(0.6), radius: 5, y: 3)

            Text(verbatim: isGroup ? "\(count)+" : "\(count)")
                .font(.system(size: diameter > 36 ? 11 : 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: diameter > 36 ? 21 : 18, minHeight: diameter > 36 ? 21 : 18)
                .background(Capsule().fill(DesignTokens.Colors.bg0.opacity(0.88)))
                .overlay(Capsule().strokeBorder(DesignTokens.Colors.cyan.opacity(0.6), lineWidth: 1))
                .offset(x: 9, y: -7)
        }
    }
}

// MARK: - Glass pill ("next deadline")

struct GlassPill<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        HStack(spacing: 10) { content() }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassCard(cornerRadius: 24, interactive: true)
    }
}

// MARK: - Scope segmented control (全部 / 已收藏 / 本周)

struct GlassSegmented<T: Hashable>: View {
    var options: [T]
    var title: (T) -> LocalizedStringKey
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { o in
                Button {
                    withAnimation(.snappy) { selection = o }
                } label: {
                    Text(title(o))
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .foregroundStyle(selection == o ? DesignTokens.Colors.ink : DesignTokens.Colors.ink.opacity(0.75))
                        .background {
                            if selection == o {
                                Capsule().fill(Color.white.opacity(0.14))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5))
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == o ? .isSelected : [])
            }
        }
        .padding(3)
        .glassCard(cornerRadius: 22)
    }
}

// MARK: - Deadline row (截稿 list, favourites)

struct DeadlineRowView: View {
    let row: DeadlineRow
    let now: Date
    let disciplineName: String
    let disciplineColor: Color

    private var chip: some View {
        Text(verbatim: disciplineName)
            .font(.system(size: 12, weight: .bold))
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .foregroundStyle(DesignTokens.Colors.onCyan)
            .background(RoundedRectangle(cornerRadius: 7).fill(disciplineColor))
            .fixedSize(horizontal: true, vertical: false)
    }

    private var typeLabel: some View {
        Text(LocalizedStringKey(row.deadline.type.titleKey))
            .font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted)
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder private var cityLabel: some View {
        if let city = row.conference.city, city != "TBD" {
            Text(verbatim: "· \(city)").font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }
    }

    @ViewBuilder private var tzWarning: some View {
        if row.deadline.tzUnknown {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(DesignTokens.Colors.warn)
                .accessibilityLabel(Text("时区待核实"))
        }
    }

    var body: some View {
        let left = row.at.timeIntervalSince(now)
        let urgency = Urgency(secondsLeft: left)
        let cd = Countdown(from: now, to: row.at)
        let tint = DesignTokens.color(for: urgency)
        HStack(spacing: 12) {
            FlagCircle(code: row.conference.countryCode, size: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: row.conference.displayName)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.ink)
                    .lineLimit(1)
                // One line, never wrapped mid-word: drop the city, then the deadline type, when the row is narrow.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { chip; typeLabel; cityLabel; tzWarning }
                    HStack(spacing: 6) { chip; typeLabel; tzWarning }
                    HStack(spacing: 6) { chip; tzWarning }
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 4) {
                if cd.days >= 1 {
                    Text("\(cd.days) 天").font(DesignTokens.Typography.mono(16, .bold)).foregroundStyle(tint)
                } else {
                    Text(verbatim: cd.clock).font(DesignTokens.Typography.mono(16, .bold)).foregroundStyle(tint)
                }
                Text(row.at, format: .dateTime.month(.twoDigits).day(.twoDigits).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                    .font(DesignTokens.Typography.mono(12, .medium)).foregroundStyle(DesignTokens.Colors.muted)
            }
            CountdownRing(fraction: DeadlineClock.ringFraction(now: now, deadline: row.at), color: tint, lineWidth: 3.5)
                .frame(width: 34, height: 34)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .glassCard(cornerRadius: DesignTokens.Radius.row)
        .accessibilityElement(children: .combine)
    }
}
