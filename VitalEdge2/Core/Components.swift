import SwiftUI

/// The signature circle-gradient dial: a rounded gradient arc over a faint
/// track, with a glowing knob riding the leading tip. The knob doubles as a
/// seam cover when the ring is nearly full.
struct GradientRing: View {
    var progress: Double            // 0...1
    var colors: [Color]             // tail → tip
    var lineWidth: CGFloat = 12
    var size: CGFloat = 170
    var showKnob: Bool = true

    private var clamped: Double { max(0, min(1, progress)) }
    private var tip: Color { colors.last ?? .white }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: colors),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(clamped, 0.001))
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .shadow(color: tip.opacity(0.35), radius: 12)

            if showKnob, clamped > 0 {
                // Start on the circle path's origin (3 o'clock in local coords,
                // matching where trim begins) so the knob rides the arc tip
                // after the container's -90° rotation.
                Circle()
                    .fill(.white)
                    .frame(width: lineWidth + 6, height: lineWidth + 6)
                    .shadow(color: tip.opacity(0.9), radius: 6)
                    .offset(x: size / 2)
                    .rotationEffect(.degrees(360 * clamped))
            }
        }
        .rotationEffect(.degrees(-90))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Small icon-in-ring gauge used on stat tiles — an icon on a soft tinted
/// disc, wrapped by a thin gradient arc.
struct RingIcon: View {
    let icon: String
    let tint: Color
    var progress: Double = 0.72
    var size: CGFloat = 40

    private var stroke: CGFloat { max(2.5, size * 0.075) }
    private var clamped: Double { max(0, min(1, progress)) }

    var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.15))
                .padding(size * 0.14)

            Circle()
                .stroke(Color.white.opacity(0.07), lineWidth: stroke)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [tint.opacity(0.35), tint]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(clamped, 0.001))
                    ),
                    style: StrokeStyle(lineWidth: stroke, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            Image(systemName: icon)
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Full-width accent call-to-action: bold yellow capsule, dark label on the
/// left, circular chevron on the right — per the reference design.
struct AccentCTAButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                if let icon {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.bold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.headline)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .padding(9)
                    .background(Color.black.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Theme.Tint.onBrand)
            .padding(.vertical, Theme.Spacing.m - 2)
            .padding(.leading, Theme.Spacing.m + 4)
            .padding(.trailing, Theme.Spacing.s)
            .background(Theme.Tint.brand, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
