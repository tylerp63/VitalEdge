import SwiftUI

struct PlannedEffortCard: View {
    @Binding var effort: Double

    private let presets: [(String, Double)] = [
        ("Rest",  20),
        ("Easy",  40),
        ("Mod",   60),
        ("Hard",  80),
        ("Max",  100)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                Text("Planned Effort")
                    .font(.headline)
                Spacer()
                Text("\(Int(effort))%")
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(effortColor)
                    .contentTransition(.numericText())
            }

            Slider(value: $effort, in: 0...100, step: 5) {
                Text("Effort")
            } minimumValueLabel: {
                Image(systemName: "figure.walk").font(.caption)
            } maximumValueLabel: {
                Image(systemName: "bolt.fill").font(.caption)
            }
            .tint(effortColor)
            .onChange(of: effort) { _, _ in Haptics.selection() }

            HStack(spacing: 6) {
                ForEach(presets, id: \.0) { label, value in
                    Button {
                        withAnimation(Theme.Motion.snappy) { effort = value }
                        Haptics.selection()
                    } label: {
                        Text(label)
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                effort == value
                                    ? effortColor.opacity(0.25)
                                    : Theme.Surface.elevated
                            )
                            .foregroundStyle(effort == value ? effortColor : .secondary)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Planned effort: \(Int(effort)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: effort = min(100, effort + 5)
            case .decrement: effort = max(0, effort - 5)
            @unknown default: break
            }
        }
    }

    private var effortColor: Color {
        Theme.Tint.readiness(100 - effort)
    }
}
