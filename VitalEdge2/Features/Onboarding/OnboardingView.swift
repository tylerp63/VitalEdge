import SwiftUI

struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var page: Int = 0

    private let pages: [OnboardingPage] = [
        .init(
            icon: "waveform.path.ecg.rectangle.fill",
            title: "Meet VitalEdge",
            body: "A 30-second camera scan reads your heart rate, HRV and breathing to reveal how ready you are to train.",
            tint: Theme.Tint.brand
        ),
        .init(
            icon: "face.smiling.inverse",
            title: "How the scan works",
            body: "Look at the front camera in bright, even light. Hold still until the countdown ring glows yellow.",
            tint: Theme.Tint.hrv
        ),
        .init(
            icon: "waveform.badge.magnifyingglass",
            title: "Personal baseline",
            body: "After your first 3 scans, VitalEdge learns your normal ranges and starts personalising your readiness score.",
            tint: Theme.Tint.breathing
        ),
        .init(
            icon: "heart.text.square.fill",
            title: "Smarter with Apple Health",
            body: "Connect Apple Health and last night's sleep, HRV, resting heart rate and workouts fine-tune your readiness score.",
            tint: Theme.Tint.heart
        ),
        .init(
            icon: "lock.shield.fill",
            title: "Your data stays local",
            body: "Scans and Health data stay on this device. AI Insights (optional) is the only feature that sends anonymised numbers off-device.",
            tint: Theme.Tint.stress
        )
    ]

    var body: some View {
        ZStack {
            Theme.Surface.background.ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(Theme.Motion.snappy, value: page)

                PageIndicator(count: pages.count, current: page)
                    .padding(.top, Theme.Spacing.s)

                bottomControls
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.top, Theme.Spacing.l)
                    .padding(.bottom, Theme.Spacing.xl)
            }
        }
    }

    private var isLast: Bool { page == pages.count - 1 }

    private var bottomControls: some View {
        VStack(spacing: Theme.Spacing.s) {
            AccentCTAButton(title: isLast ? "Start using VitalEdge" : "Continue") {
                Haptics.impact(.light)
                if isLast {
                    finish()
                } else {
                    withAnimation(Theme.Motion.snappy) { page += 1 }
                }
            }

            if !isLast {
                Button("Skip") { finish() }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func finish() {
        OnboardingState.markSeen()
        onFinish()
    }
}

private struct OnboardingPage {
    let icon: String
    let title: String
    let body: String
    let tint: Color
}

private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            Spacer()

            ZStack {
                Circle()
                    .fill(page.tint.opacity(0.13))
                    .frame(width: 168, height: 168)
                GradientRing(
                    progress: 0.72,
                    colors: [page.tint.opacity(0.25), page.tint],
                    lineWidth: 7,
                    size: 190
                )
                Image(systemName: page.icon)
                    .font(.system(size: 74, weight: .semibold))
                    .foregroundStyle(page.tint)
                    .symbolRenderingMode(.hierarchical)
            }
            .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.s) {
                Text(page.title)
                    .font(.title.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(page.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Theme.Spacing.xl)

            Spacer()
            Spacer()
        }
    }
}

private struct PageIndicator: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Theme.Tint.brand : Color.secondary.opacity(0.3))
                    .frame(width: i == current ? 22 : 6, height: 6)
                    .animation(Theme.Motion.snappy, value: current)
            }
        }
    }
}

enum OnboardingState {
    private static let key = "vitaledge.onboarding.completed.v1"

    static var hasSeen: Bool {
        UserDefaults.standard.bool(forKey: key)
    }

    static func markSeen() {
        UserDefaults.standard.set(true, forKey: key)
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
