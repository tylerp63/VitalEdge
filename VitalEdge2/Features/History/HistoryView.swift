import SwiftUI
import Charts

struct HistoryView: View {
    private let store = BaselineStore.shared
    @State private var selectedScan: ScanResult?

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.scans.isEmpty {
                    EmptyHistoryState()
                } else {
                    VStack(spacing: Theme.Spacing.l) {
                        StatsRow(scans: store.scans)
                        TrendChart(scans: Array(store.scans.suffix(14)))
                        GroupedScanList(scans: store.scans.reversed()) { scan in
                            selectedScan = scan
                        }
                    }
                    .padding(Theme.Spacing.m)
                }
            }
            .background(Theme.Surface.background)
            .navigationTitle("History")
            .sheet(item: $selectedScan) { scan in
                ScanDetailSheet(scan: scan)
            }
        }
    }
}

// MARK: - Stats row

private struct StatsRow: View {
    let scans: [ScanResult]

    private var last7DaysScanned: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let cutoff = cal.date(byAdding: .day, value: -6, to: today) else { return 0 }
        let uniqueDays = Set(scans
            .filter { $0.date >= cutoff }
            .map { cal.startOfDay(for: $0.date) })
        return uniqueDays.count
    }

    private var bestRecent: ScanResult? {
        let cal = Calendar.current
        guard let cutoff = cal.date(byAdding: .day, value: -14, to: Date()) else { return nil }
        return scans.filter { $0.date >= cutoff }.max { $0.recoveryScore < $1.recoveryScore }
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            StatCard(
                title: "This week",
                value: "\(last7DaysScanned)/7",
                subtitle: "days scanned",
                icon: "flame.fill",
                tint: last7DaysScanned >= 5 ? Theme.Tint.brand : .secondary
            )
            StatCard(
                title: "Best (14d)",
                value: bestRecent.map { "\(Int($0.recoveryScore))" } ?? "—",
                subtitle: bestRecent?.readinessLabel.rawValue ?? "No scans yet",
                icon: "star.fill",
                tint: bestRecent.map { Theme.Tint.readiness($0.recoveryScore) } ?? .secondary
            )
        }
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: 4) {
                Image(systemName: icon).foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(Theme.Typography.metric)
                .foregroundStyle(tint)
                .monospacedDigit()
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Trend chart

private struct TrendChart: View {
    let scans: [ScanResult]

    private struct DailyScore: Identifiable {
        let day: Date
        let score: Double
        var id: Date { day }
    }

    private var dailyScores: [DailyScore] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: scans) { cal.startOfDay(for: $0.date) }
        return grouped
            .map { day, items in
                DailyScore(day: day, score: items.map(\.recoveryScore).reduce(0, +) / Double(items.count))
            }
            .sorted { $0.day < $1.day }
    }

    private var averageScore: Double? {
        guard !scans.isEmpty else { return nil }
        return scans.map(\.recoveryScore).reduce(0, +) / Double(scans.count)
    }

    private var domain: ClosedRange<Date> {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -13, to: today) ?? today
        let end   = cal.date(byAdding: .day, value: 1,   to: today) ?? today
        return start...end
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack {
                Text("Recovery trend")
                    .font(.headline)
                Spacer()
                if let avg = averageScore {
                    Text("Avg \(Int(avg))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Chart {
                ForEach(dailyScores) { entry in
                    BarMark(
                        x: .value("Date", entry.day, unit: .day),
                        y: .value("Recovery", entry.score),
                        width: .fixed(12)
                    )
                    .foregroundStyle(Theme.Tint.readiness(entry.score))
                    .cornerRadius(3)
                }

                if let avg = averageScore {
                    RuleMark(y: .value("Average", avg))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Color.primary.opacity(0.35))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("avg")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                        }
                }
            }
            .chartYScale(domain: 0...100)
            .chartXScale(domain: domain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 3)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 180)
            .accessibilityLabel("Recovery bar chart, last 14 days, with dashed average reference line")
        }
        .card()
    }
}

// MARK: - Grouped list

private struct GroupedScanList: View {
    let scans: [ScanResult]
    let onSelect: (ScanResult) -> Void

    private enum Section: String, CaseIterable {
        case thisWeek = "This week"
        case lastWeek = "Last week"
        case earlier  = "Earlier"
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private var groups: [(Section, [ScanResult])] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let startOfThisWeek = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let startOfLastWeek = cal.date(byAdding: .weekOfYear, value: -1, to: startOfThisWeek) ?? today

        var buckets: [Section: [ScanResult]] = [:]
        for scan in scans {
            let key: Section
            if scan.date >= startOfThisWeek { key = .thisWeek }
            else if scan.date >= startOfLastWeek { key = .lastWeek }
            else { key = .earlier }
            buckets[key, default: []].append(scan)
        }
        return Section.allCases.compactMap { section in
            guard let items = buckets[section], !items.isEmpty else { return nil }
            return (section, items)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            ForEach(groups, id: \.0) { section, items in
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text(section.rawValue)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .tracking(0.8)
                        .padding(.horizontal, Theme.Spacing.xs)

                    VStack(spacing: 0) {
                        ForEach(items) { scan in
                            ScanRowButton(scan: scan, formatter: Self.dateFormatter, onTap: { onSelect(scan) })
                            if scan.id != items.last?.id {
                                Divider().padding(.leading, 60)
                            }
                        }
                    }
                    .card()
                }
            }
        }
    }
}

private struct ScanRowButton: View {
    let scan: ScanResult
    let formatter: DateFormatter
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Theme.Spacing.m) {
                ZStack {
                    Circle()
                        .fill(Theme.Tint.readiness(scan.recoveryScore).opacity(0.12))
                    GradientRing(
                        progress: scan.recoveryScore / 100.0,
                        colors: Theme.Tint.scoreRamp(scan.recoveryScore),
                        lineWidth: 3.5,
                        size: 44,
                        showKnob: false
                    )
                    Text("\(Int(scan.recoveryScore))")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.Tint.readiness(scan.recoveryScore))
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(scan.readinessLabel.rawValue)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(formatter.string(from: scan.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Label(String(format: "%.0f", scan.heartRate), systemImage: "heart.fill")
                        .foregroundStyle(Theme.Tint.heart)
                    Label(String(format: "%.1f", scan.breathingRate), systemImage: "lungs.fill")
                        .foregroundStyle(Theme.Tint.breathing)
                }
                .font(.caption)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, Theme.Spacing.xs)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Recovery \(Int(scan.recoveryScore)), \(scan.readinessLabel.rawValue), \(formatter.string(from: scan.date))")
    }
}

// MARK: - Detail sheet

private struct ScanDetailSheet: View {
    let scan: ScanResult
    @Environment(\.dismiss) private var dismiss

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.l) {
                    VStack(spacing: Theme.Spacing.xs) {
                        Text("\(Int(scan.recoveryScore))")
                            .font(Theme.Typography.hero)
                            .foregroundStyle(Theme.Tint.readiness(scan.recoveryScore))
                            .monospacedDigit()
                        Text(scan.readinessLabel.rawValue)
                            .font(.title3.weight(.semibold))
                        Text(Self.dateFormatter.string(from: scan.date))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.m)
                    .heroSurface(tint: Theme.Tint.readiness(scan.recoveryScore))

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
                            progress: min(scan.pulseVariability / 80.0, 1)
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

                    if hasHealthContext {
                        healthContextCard
                    }
                }
                .padding(Theme.Spacing.m)
            }
            .background(Theme.Surface.background)
            .navigationTitle("Scan detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var hasHealthContext: Bool {
        scan.sleepHours != nil
            || scan.hrvOvernight != nil
            || scan.restingHeartRate != nil
            || scan.trainingLoadMinutes != nil
    }

    private var healthContextCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack {
                Text("Apple Health at scan time")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .tracking(1.2)
                Spacer()
                if let adj = scan.healthAdjustment, adj.rounded() != 0 {
                    Pill(
                        text: "\(adj > 0 ? "+" : "−")\(Int(abs(adj.rounded()))) pts",
                        tint: adj > 0 ? Theme.Tint.readiness(85) : Theme.Tint.readiness(25)
                    )
                }
            }

            FlowingPills(items: healthPills)
        }
        .card()
    }

    private var healthPills: [(String, Color, String)] {
        var pills: [(String, Color, String)] = []
        if let sleep = scan.sleepHours {
            pills.append((ScoringEngine.formatHours(sleep), Theme.Tint.sleep, "moon.zzz.fill"))
        }
        if let hrv = scan.hrvOvernight {
            pills.append(("\(Int(hrv.rounded())) ms", Theme.Tint.hrv, "waveform.path.ecg"))
        }
        if let rhr = scan.restingHeartRate {
            pills.append(("\(Int(rhr.rounded())) bpm rest", Theme.Tint.heart, "heart.fill"))
        }
        if let load = scan.trainingLoadMinutes {
            pills.append(("\(Int(load.rounded())) min load", Theme.Tint.load, "figure.run"))
        }
        return pills
    }
}

private struct FlowingPills: View {
    let items: [(String, Color, String)]

    var body: some View {
        // Adaptive grid so four pills wrap onto a second row instead of
        // squeezing/truncating inside the sheet card on narrow devices.
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 118), alignment: .leading)],
            alignment: .leading,
            spacing: Theme.Spacing.s
        ) {
            ForEach(items, id: \.0) { text, tint, icon in
                Pill(text: text, tint: tint, icon: icon)
            }
        }
    }
}

// MARK: - Empty state

private struct EmptyHistoryState: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("No scans yet")
                .font(.title3.weight(.semibold))
            Text("Your scan history and recovery trends will appear here.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Spacing.xl)
        .card()
        .padding(Theme.Spacing.m)
    }
}
