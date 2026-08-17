import SwiftUI

enum Theme {
    enum Radius {
        static let hero: CGFloat = 28
        static let section: CGFloat = 22
        static let card: CGFloat = 18
        static let tile: CGFloat = 14
        static let button: CGFloat = 14
        static let chip: CGFloat = 10
        static let pill: CGFloat = 999
    }

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Tint {
        /// Signature accent — bold yellow on charcoal.
        static let brand = Color(red: 1.00, green: 0.83, blue: 0.24)
        static let brandDeep = Color(red: 0.91, green: 0.66, blue: 0.07)
        /// Text/icon color for content sitting on the brand yellow.
        static let onBrand = Color(red: 0.10, green: 0.09, blue: 0.04)
        static let heart = Color(red: 0.98, green: 0.36, blue: 0.44)
        static let hrv = Color(red: 0.30, green: 0.82, blue: 0.75)
        static let breathing = Color(red: 0.42, green: 0.68, blue: 1.00)
        static let stress = Color(red: 1.00, green: 0.62, blue: 0.18)
        static let sleep = Color(red: 0.55, green: 0.62, blue: 1.00)
        static let load = Color(red: 0.78, green: 0.55, blue: 1.00)

        static func readiness(_ score: Double) -> Color {
            let t = max(0, min(1, score / 100.0))
            let hue = 0.02 + t * 0.34
            let saturation = 0.72
            let brightness = 0.92
            return Color(hue: hue, saturation: saturation, brightness: brightness)
        }

        /// Tail→tip colors for the signature gradient ring: low scores stay in
        /// the reds, high scores sweep red → amber → green like a dial filling.
        static func scoreRamp(_ score: Double) -> [Color] {
            [readiness(score * 0.25), readiness(score * 0.65), readiness(score)]
        }
    }

    enum Surface {
        /// Charcoal dark-first palette, per the reference design.
        static let background = Color(red: 0.086, green: 0.094, blue: 0.106)
        static let card = Color(red: 0.128, green: 0.140, blue: 0.163)
        static let elevated = Color(red: 0.170, green: 0.185, blue: 0.214)
        static let hairline = Color.white.opacity(0.08)
    }

    enum Motion {
        static let snappy: Animation = .spring(response: 0.32, dampingFraction: 0.85)
        static let gentle: Animation = .spring(response: 0.5, dampingFraction: 0.88)
        static let emphasized: Animation = .spring(response: 0.6, dampingFraction: 0.75)
    }

    enum Typography {
        static let hero: Font = .system(size: 56, weight: .bold, design: .rounded)
        static let metric: Font = .system(size: 32, weight: .semibold, design: .rounded)
        static let sectionTitle: Font = .subheadline.weight(.semibold)
    }
}

struct Card: ViewModifier {
    var elevated: Bool = false
    func body(content: Content) -> some View {
        content
            .padding(Theme.Spacing.m)
            .background(elevated ? Theme.Surface.elevated : Theme.Surface.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

struct HeroSurface: ViewModifier {
    let tint: Color
    func body(content: Content) -> some View {
        content
            .padding(Theme.Spacing.l)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.hero, style: .continuous)
                    .fill(Theme.Surface.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.hero, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [tint.opacity(0.55), tint.opacity(0.05)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: tint.opacity(0.18), radius: 22, x: 0, y: 12)
            )
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.weight(.bold))
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, Theme.Spacing.xs)
    }
}

struct Pill: View {
    let text: String
    let tint: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .foregroundStyle(tint)
        .background(tint.opacity(0.15), in: Capsule())
    }
}

extension View {
    func card(elevated: Bool = false) -> some View { modifier(Card(elevated: elevated)) }
    func heroSurface(tint: Color) -> some View { modifier(HeroSurface(tint: tint)) }
}
