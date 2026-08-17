import SwiftUI

struct MetricTile: View {
    let icon: String
    let label: String
    let value: String
    let unit: String
    let color: Color
    /// 0...1 fill for the ring gauge — encode the actual metric so identical
    /// rings elsewhere (Health tiles) don't teach users a false meaning here.
    var progress: Double = 0.72
    var footnote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.xs) {
                RingIcon(icon: icon, tint: color, progress: progress, size: 28)
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(Theme.Typography.metric)
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let note = footnote {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value) \(unit)")
    }
}
