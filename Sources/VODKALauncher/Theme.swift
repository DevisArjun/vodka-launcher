import SwiftUI

enum VodkaTheme {
    // Rockstar Games Launcher Obsidian & Charcoal Palette
    static let windowBg = Color(red: 0.043, green: 0.043, blue: 0.051)       // #0B0B0D
    static let railBg = Color(red: 0.051, green: 0.051, blue: 0.063)         // #0D0D10
    static let cardBg = Color(red: 0.082, green: 0.082, blue: 0.098)         // #151519
    static let cardElevatedBg = Color(red: 0.106, green: 0.106, blue: 0.125) // #1B1B20
    static let terminalBg = Color(red: 0.027, green: 0.027, blue: 0.035)     // #070709
    static let fieldBg = Color(red: 0.059, green: 0.059, blue: 0.075)        // #0F0F13

    // Hairline Borders
    static let borderSubtle = Color.white.opacity(0.08)
    static let borderHighlight = Color.white.opacity(0.15)

    // Signature Rockstar Gold + Semantic Accents
    static let rockstarGold = Color(red: 0.988, green: 0.686, blue: 0.090)   // #FCAF17
    static let rockstarAmber = Color(red: 1.000, green: 0.560, blue: 0.000)  // #FF8F00
    static let vicePink = Color(red: 0.98, green: 0.30, blue: 0.56)          // #FA4D8F
    static let viceViolet = Color(red: 0.58, green: 0.25, blue: 0.92)        // #9440EB
    static let statusGreen = Color(red: 0.22, green: 0.84, blue: 0.48)
    static let statusRed = Color(red: 0.95, green: 0.30, blue: 0.32)

    static var goldGradient: LinearGradient {
        LinearGradient(
            colors: [rockstarGold, rockstarAmber],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var viceGlow: RadialGradient {
        RadialGradient(
            colors: [vicePink.opacity(0.24), rockstarGold.opacity(0.12), .clear],
            center: .topTrailing,
            startRadius: 20,
            endRadius: 360
        )
    }
}

struct RockstarCard<Content: View>: View {
    let title: String?
    let subtitle: String?
    let icon: String?
    let trailing: AnyView?
    @ViewBuilder let content: () -> Content

    init(
        title: String? = nil,
        subtitle: String? = nil,
        icon: String? = nil,
        trailing: AnyView? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                HStack(alignment: .center, spacing: 10) {
                    if let icon {
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(VodkaTheme.rockstarGold)
                            .frame(width: 26, height: 26)
                            .background(VodkaTheme.rockstarGold.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title.uppercased())
                            .font(.system(size: 11.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white)
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if let trailing {
                        trailing
                    }
                }
            }
            content()
        }
        .padding(16)
        .background(VodkaTheme.cardBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(VodkaTheme.borderSubtle, lineWidth: 1)
        )
    }
}

struct StatusChip: View {
    let text: String
    let color: Color
    var icon: String? = nil
    var pulse: Bool = false

    @State private var isPulsing = false

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .bold))
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .scaleEffect(pulse && isPulsing ? 1.35 : 1.0)
                    .opacity(pulse && isPulsing ? 0.5 : 1.0)
            }
            Text(text.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
        .foregroundStyle(color)
        .onAppear {
            if pulse {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
        }
    }
}

struct SpecTile: View {
    let label: String
    let value: String
    let icon: String
    let accent: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 28, height: 28)
                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(VodkaTheme.fieldBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(VodkaTheme.borderSubtle, lineWidth: 1)
        )
    }
}
