import SwiftUI

/// Apple Health context on the Today screen: a 2×2 grid of stat tiles with
/// icon-in-ring gauges, or a connect prompt when Health isn't linked yet.
struct HealthContextCard: View {
    private let health = HealthKitService.shared

    /// Net points Health added to today's scan, if there was one.
    let todayAdjustment: Double?

    var body: some View {
        if health.isAvailable {
            Group {
                if health.isConnected {
                    tilesCard
                } else {
                    connectCard
                }
            }
        }
    }

    // MARK: - Connected

    private var tilesCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                Text("Apple Health")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .tracking(1.2)
                Spacer()
                if let adj = todayAdjustment, adj.rounded() != 0 {
                    Pill(
                        text: "Readiness \(adj > 0 ? "+" : "−")\(Int(abs(adj.rounded())))",
                        tint: adj > 0 ? Theme.Tint.readiness(85) : Theme.Tint.readiness(25),
                        icon: adj > 0 ? "arrow.up.right" : "arrow.down.right"
                    )
                } else if health.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible())],
                spacing: Theme.Spacing.s
            ) {
                sleepTile
                hrvTile
                restingHRTile
                loadTile
            }

            if !(health.snapshot?.hasAnyData ?? false) {
                Text("No recent Health data — readiness comes from your scan alone. Data appears here once sleep, HRV or workouts sync.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .card()
        .task { await health.refresh() }
    }

    private var sleepTile: some View {
        let hours = health.snapshot?.sleepHours
        return HealthStatTile(
            icon: "moon.zzz.fill",
            tint: Theme.Tint.sleep,
            progress: hours.map { min($0 / 8.0, 1) } ?? 0,
            value: hours.map(ScoringEngine.formatHours) ?? "—",
            label: "Sleep",
            hint: sleepHint(hours)
        )
    }

    private var hrvTile: some View {
        let hrv = health.snapshot?.hrvOvernight
        let base = health.snapshot?.hrvBaseline
        return HealthStatTile(
            icon: "waveform.path.ecg",
            tint: Theme.Tint.hrv,
            progress: ratio(hrv, base).map { min($0 / 1.3, 1) } ?? 0,
            value: hrv.map { "\(Int($0.rounded())) ms" } ?? "—",
            label: "HRV",
            hint: deltaHint(ratio(hrv, base), upIsGood: true)
        )
    }

    private var restingHRTile: some View {
        let rhr = health.snapshot?.restingHeartRate
        let base = health.snapshot?.restingHRBaseline
        let delta = zip2(rhr, base).map { $0 - $1 }
        return HealthStatTile(
            icon: "heart.fill",
            tint: Theme.Tint.heart,
            progress: delta.map { max(0.15, min(1, 1 - max(0, $0) / 15)) } ?? 0,
            value: rhr.map { "\(Int($0.rounded())) bpm" } ?? "—",
            label: "Resting HR",
            hint: rhrHint(delta)
        )
    }

    private var loadTile: some View {
        let load = health.snapshot?.trainingLoadMinutes
        return HealthStatTile(
            icon: "figure.run",
            tint: Theme.Tint.load,
            progress: load.map { min($0 / 60.0, 1) } ?? 0,
            value: load.map { "\(Int($0.rounded())) min" } ?? "—",
            label: "Load",
            hint: load.map { $0 > 0 ? "Since yesterday" : "Rest day" } ?? "No data yet"
        )
    }

    // MARK: - Not connected

    private var connectCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.m) {
                RingIcon(icon: "heart.text.square.fill", tint: Theme.Tint.heart, progress: 0.72, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect Apple Health")
                        .font(.headline)
                    Text("Sleep, HRV and workouts make your readiness score smarter.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            AccentCTAButton(title: "Connect", icon: "heart.fill") {
                Haptics.impact(.light)
                Task { await health.requestAccess() }
            }
        }
        .card()
    }

    // MARK: - Helpers

    private func ratio(_ value: Double?, _ base: Double?) -> Double? {
        guard let value, let base, base > 0 else { return nil }
        return value / base
    }

    private func zip2(_ a: Double?, _ b: Double?) -> (Double, Double)? {
        guard let a, let b else { return nil }
        return (a, b)
    }

    private func sleepHint(_ hours: Double?) -> String {
        guard let hours else { return "No data yet" }
        if hours >= 7.5 { return "Solid night" }
        if hours >= 6.5 { return "Aim for 7½ h+" }
        return "Short night"
    }

    private func deltaHint(_ ratio: Double?, upIsGood: Bool) -> String {
        guard let ratio else { return "Building baseline" }
        let pct = Int(((ratio - 1) * 100).rounded())
        if abs(pct) < 3 { return "In range" }
        let arrow = pct > 0 ? "↑" : "↓"
        return "\(arrow) \(abs(pct))% vs baseline"
    }

    private func rhrHint(_ delta: Double?) -> String {
        guard let delta else { return "Building baseline" }
        let rounded = Int(delta.rounded())
        if abs(rounded) < 2 { return "At your usual" }
        return rounded > 0 ? "+\(rounded) bpm vs usual" : "\(rounded) bpm vs usual"
    }
}

private struct HealthStatTile: View {
    let icon: String
    let tint: Color
    let progress: Double
    let value: String
    let label: String
    var hint: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: Theme.Spacing.xs)
                RingIcon(icon: icon, tint: tint, progress: progress, size: 38)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                if let hint {
                    Text(hint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.m)
        .background(
            Theme.Surface.elevated,
            in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value). \(hint ?? "")")
    }
}
