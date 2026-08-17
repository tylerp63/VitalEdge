import SwiftUI

struct ResultsView: View {
    let scan: ScanResult
    let onDone: () -> Void

    @State private var displayedScore: Double = 0
    private let store = BaselineStore.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.l) {
                    heroScore
                    metricsGrid
                    if store.isCalibrating {
                        calibratingBanner
                    }
                    viewPlanButton
                }
                .padding(Theme.Spacing.m)
            }
            .background(Theme.Surface.background)
            .navigationTitle("Scan Result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Haptics.impact(.medium)
                        onDone()
                    }
                }
            }
        }
        .onAppear {
            withAnimation(Theme.Motion.emphasized) {
                displayedScore = scan.recoveryScore
            }
        }
    }

    private var heroScore: some View {
        VStack(spacing: Theme.Spacing.s) {
            ZStack {
                GradientRing(
                    progress: displayedScore / 100.0,
                    colors: Theme.Tint.scoreRamp(scan.recoveryScore),
                    lineWidth: 14,
                    size: 208
                )
                .animation(Theme.Motion.emphasized, value: displayedScore)

                VStack(spacing: 0) {
                    Text("\(Int(displayedScore))")
                        .font(Theme.Typography.hero)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("Recovery")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .tracking(1.2)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Recovery \(Int(scan.recoveryScore)) out of 100, \(scan.readinessLabel.rawValue)")

            Text(scan.readinessLabel.rawValue)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.Tint.readiness(scan.recoveryScore))

            if let adj = scan.healthAdjustment, adj.rounded() != 0 {
                Pill(
                    text: "Apple Health \(adj > 0 ? "+" : "−")\(Int(abs(adj.rounded()))) pts",
                    tint: adj > 0 ? Theme.Tint.readiness(85) : Theme.Tint.readiness(25),
                    icon: "heart.fill"
                )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.l)
        .heroSurface(tint: Theme.Tint.readiness(scan.recoveryScore))
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.Spacing.s) {
            MetricTile(
                icon: "heart.fill",
                label: "Heart Rate",
                value: String(format: "%.0f", scan.heartRate),
                unit: "bpm",
                color: Theme.Tint.heart,
                progress: min(scan.heartRate / 120.0, 1)
            )
            MetricTile(
                icon: "waveform.path.ecg",
                label: "Pulse Variability",
                value: String(format: "%.1f", scan.pulseVariability),
                unit: "ms",
                color: Theme.Tint.hrv,
                progress: min(scan.pulseVariability / 80.0, 1),
                footnote: "Est. RMSSD"
            )
            MetricTile(
                icon: "lungs.fill",
                label: "Breathing",
                value: String(format: "%.1f", scan.breathingRate),
                unit: "br/min",
                color: Theme.Tint.breathing,
                progress: min(scan.breathingRate / 25.0, 1)
            )
            MetricTile(
                icon: "bolt.fill",
                label: "Stress",
                value: String(format: "%.0f", scan.stressScore),
                unit: "/ 100",
                color: Theme.Tint.stress,
                progress: scan.stressScore / 100.0
            )
        }
    }

    private var calibratingBanner: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .foregroundStyle(Theme.Tint.brand)
            VStack(alignment: .leading, spacing: 2) {
                Text("Calibrating")
                    .font(.footnote.weight(.semibold))
                Text("Scores improve after \(3 - store.scanCount) more scan\(3 - store.scanCount == 1 ? "" : "s").")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .card()
    }

    private var viewPlanButton: some View {
        AccentCTAButton(title: "See today's plan", icon: "figure.run") {
            Haptics.impact(.medium)
            onDone()
        }
    }
}
