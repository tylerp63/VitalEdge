import SwiftUI

struct TodayView: View {
    private let store = BaselineStore.shared

    @State private var showScan = false
    @State private var showSettings = false
    @State private var showFullPlan = false
    @State private var pendingResult: ScanResult?
    @State private var plannedEffort: Double = 70
    @State private var animatedScore: Double = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.l) {
                    heroBlock

                    if store.isCalibrating && store.scanCount > 0 {
                        CalibrationPill(remaining: 3 - store.scanCount)
                    }

                    HealthContextCard(
                        todayAdjustment: scanIsFromToday ? store.latestScan?.healthAdjustment : nil
                    )

                    if let scan = store.latestScan {
                        PlanSection(
                            plan: RuleBasedPlanner.plan(for: scan.readinessLabel),
                            expanded: $showFullPlan
                        )

                        PlannedEffortCard(effort: $plannedEffort)

                        AIInsightCard(scan: scan, plannedEffort: plannedEffort)
                    }

                    if scanIsFromToday {
                        rescanButton
                    }
                }
                .padding(Theme.Spacing.m)
            }
            .background(Theme.Surface.background)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .accessibilityLabel("Settings")
                    }
                }
            }
            .fullScreenCover(isPresented: $showScan) {
                ScanView { result in
                    pendingResult = result
                }
            }
            .sheet(item: $pendingResult) { result in
                ResultsView(scan: result, onDone: {
                    pendingResult = nil
                })
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .onAppear { syncAnimatedScore() }
            .onChange(of: store.latestScan) { _, _ in syncAnimatedScore() }
        }
    }

    private var navigationTitle: String {
        scanIsFromToday ? "Today" : "VitalEdge"
    }

    private var scanIsFromToday: Bool {
        guard let d = store.latestScan?.date else { return false }
        return Calendar.current.isDateInToday(d)
    }

    @ViewBuilder
    private var heroBlock: some View {
        if let scan = store.latestScan, scanIsFromToday {
            TodayHero(scan: scan, animatedScore: animatedScore)
        } else if let scan = store.latestScan {
            StaleHero(scan: scan) { Haptics.impact(.light); showScan = true }
        } else {
            OnboardingHero { Haptics.impact(.light); showScan = true }
        }
    }

    private var rescanButton: some View {
        Button {
            Haptics.impact(.light)
            showScan = true
        } label: {
            Label("Scan again", systemImage: "arrow.clockwise")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.s + 2)
                .foregroundStyle(Theme.Tint.brand)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                        .stroke(Theme.Tint.brand.opacity(0.45), lineWidth: 1)
                )
        }
        .accessibilityHint("Starts a new 30-second vital scan")
    }

    private func syncAnimatedScore() {
        let target = store.latestScan?.recoveryScore ?? 0
        animatedScore = 0
        withAnimation(Theme.Motion.emphasized.delay(0.05)) {
            animatedScore = target
        }
    }
}

private struct TodayHero: View {
    let scan: ScanResult
    let animatedScore: Double

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            ZStack {
                GradientRing(
                    progress: animatedScore / 100.0,
                    colors: Theme.Tint.scoreRamp(scan.recoveryScore),
                    lineWidth: 13,
                    size: 178
                )
                .animation(Theme.Motion.emphasized, value: animatedScore)

                VStack(spacing: 0) {
                    Text("\(Int(animatedScore))")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("Recovery")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .tracking(1.2)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Today's recovery \(Int(scan.recoveryScore)) out of 100, \(scan.readinessLabel.rawValue)")

            VStack(spacing: Theme.Spacing.xs) {
                Text(scan.readinessLabel.rawValue)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.Tint.readiness(scan.recoveryScore))
                Text("Scanned at \(Self.timeFormatter.string(from: scan.date))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: Theme.Spacing.s) {
                Pill(text: "\(Int(scan.heartRate)) bpm",
                     tint: Theme.Tint.heart,
                     icon: "heart.fill")
                Pill(text: String(format: "%.1f ms", scan.pulseVariability),
                     tint: Theme.Tint.hrv,
                     icon: "waveform.path.ecg")
                Pill(text: String(format: "%.1f br", scan.breathingRate),
                     tint: Theme.Tint.breathing,
                     icon: "lungs.fill")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.l)
        .heroSurface(tint: Theme.Tint.readiness(scan.recoveryScore))
    }
}

private struct StaleHero: View {
    let scan: ScanResult
    let onScan: () -> Void

    private var lastScanText: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: scan.date, relativeTo: .now)
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            VStack(spacing: Theme.Spacing.xs) {
                Text("Ready for today's check-in?")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("Last scan · \(lastScanText) · \(Int(scan.recoveryScore))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            PrimaryScanButton(action: onScan)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.l)
        .heroSurface(tint: Theme.Tint.brand)
    }
}

private struct OnboardingHero: View {
    let onScan: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "waveform.path.ecg.rectangle.fill")
                .font(.system(size: 52))
                .foregroundStyle(Theme.Tint.brand)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.xs) {
                Text("Know your readiness")
                    .font(.title2.weight(.bold))
                Text("A 30-second front-camera scan reads your heart rate, HRV and breathing. VitalEdge builds a personal baseline and recommends how hard to train.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            PrimaryScanButton(action: onScan)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.l)
        .heroSurface(tint: Theme.Tint.brand)
    }
}

private struct PrimaryScanButton: View {
    let action: () -> Void

    var body: some View {
        AccentCTAButton(title: "Start scan", icon: "camera.fill", action: action)
            .accessibilityHint("Opens the camera for a 30-second scan")
    }
}

private struct CalibrationPill: View {
    let remaining: Int
    var body: some View {
        Pill(text: "Calibrating · \(remaining) scan\(remaining == 1 ? "" : "s") to personal baseline",
             tint: Theme.Tint.brand,
             icon: "waveform.badge.magnifyingglass")
            .frame(maxWidth: .infinity, alignment: .center)
    }
}

private struct PlanSection: View {
    let plan: TrainingRecommendation
    @Binding var expanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title)
                        .font(.headline)
                    Text(plan.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    withAnimation(Theme.Motion.snappy) { expanded.toggle() }
                } label: {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.bold))
                        .padding(6)
                        .background(Theme.Surface.elevated, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Collapse plan" : "Expand plan")
            }

            HStack(spacing: Theme.Spacing.s) {
                ForEach(plan.activities.prefix(3)) { activity in
                    VStack(spacing: 4) {
                        Image(systemName: activity.icon)
                            .font(.title3)
                            .foregroundStyle(Theme.Tint.brand)
                        Text(activity.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.s)
                    .background(Theme.Surface.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
                }
            }

            if expanded {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Divider()
                    Text(plan.summary)
                        .font(.footnote)

                    if !plan.tips.isEmpty {
                        Divider()
                        Text("Tips")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ForEach(plan.tips, id: \.self) { tip in
                            Label(tip, systemImage: "checkmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .card()
    }
}
