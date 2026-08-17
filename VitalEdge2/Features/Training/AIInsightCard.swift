import SwiftUI

struct AIInsightCard: View {
    @State private var planner = GeminiPlanner.shared
    let scan: ScanResult
    let plannedEffort: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                Label("AI Insights", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { planner.isEnabled },
                    set: { planner.isEnabled = $0 }
                ))
                .labelsHidden()
                .onChange(of: planner.isEnabled) { _, enabled in
                    if enabled {
                        Task { await planner.generate(for: scan, plannedEffort: plannedEffort) }
                    } else {
                        planner.reset()
                    }
                }
            }

            if planner.isEnabled {
                if planner.isLoading {
                    HStack {
                        Spacer()
                        ProgressView("Analyzing…")
                        Spacer()
                    }
                    .padding(.vertical, Theme.Spacing.s)
                } else if let insight = planner.insight {
                    InsightSection(section: insight.training, icon: "figure.run")
                    Divider()
                    InsightSection(section: insight.nervousSystem, icon: "brain.head.profile")
                    Divider()
                    InsightSection(section: insight.recovery, icon: "moon.zzz.fill")
                } else if let error = planner.lastError {
                    HStack(spacing: Theme.Spacing.s) {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Retry") {
                            Task { await planner.generate(for: scan, plannedEffort: plannedEffort) }
                        }
                        .font(.footnote)
                    }
                } else {
                    Text("AI insights will appear here after your next scan.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Enable AI Insights for a personalized Gemini-powered training analysis.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }
}

private struct InsightSection: View {
    let section: AIInsight.Section
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label(section.title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
            Text(section.content)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
