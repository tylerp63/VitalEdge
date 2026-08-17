import SwiftUI
import SmartSpectra
internal import AVFoundation

struct ScanView: View {
    @Environment(\.dismiss) private var dismiss
    private let sdk = SmartSpectraSDK.shared
    let onComplete: (ScanResult) -> Void

    @State private var elapsed: TimeInterval = 0
    @State private var didFinish = false

    // Local accumulators — sdk.metrics emits incremental batches during the scan,
    // so we merge them here keyed by timestamp to avoid duplicates.
    @State private var pulseByTs: [Int64: Float] = [:]
    @State private var breathingByTs: [Int64: Float] = [:]
    @State private var hrvByTs: [Int64: Double] = [:]

    private let duration: TimeInterval = 30

    // Re-fires the merge task whenever the SDK emits a new metrics batch.
    private var metricsUpdateToken: Int64 {
        let m = sdk.metrics
        return [
            m?.cardio.pulseRate.last?.timestamp,
            m?.breathing.rate.last?.timestamp,
            m?.cardio.hrv.last?.timestamp,
        ]
        .compactMap { $0 }
        .max() ?? 0
    }

    var body: some View {
        ZStack {
            if let image = sdk.imageOutput {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            LinearGradient(
                colors: [Color.black.opacity(0.55), Color.black.opacity(0.15)],
                startPoint: .bottom, endPoint: .top
            )
            .ignoresSafeArea()

            CountdownRing(
                progress: 1.0 - (elapsed / duration),
                secondsRemaining: max(0, Int(duration - elapsed)),
                isValid: sdk.validationStatus?.code == .ok
            )
            .accessibilityLabel("Scan progress: \(max(0, Int(duration - elapsed))) seconds remaining")

            VStack {
                HStack {
                    Button {
                        Haptics.impact(.light)
                        didFinish = true
                        Task { try? await sdk.stop() }
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(.black.opacity(0.4), in: Circle())
                    }
                    .accessibilityLabel("Cancel scan")
                    Spacer()
                }
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.top, Theme.Spacing.s)

                Spacer()

                ScanGuidanceCard(status: sdk.validationStatus)
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.bottom, Theme.Spacing.xl)
            }

            if let error = sdk.error {
                ErrorOverlay(message: error.message, onDismiss: {
                    // Mark finished so the countdown task can't complete a
                    // failed scan and re-present results after dismissal.
                    didFinish = true
                    dismiss()
                })
            }
        }
        .task { await runScan() }
        .task(id: metricsUpdateToken) { mergeMetrics() }
        .onDisappear {
            sdk.config.imageOutputEnabled = false
            Task { try? await sdk.stop() }
        }
    }

    @MainActor
    private func runScan() async {
        // Fresh Health context so today's sleep/HRV feed the score the moment
        // the scan finishes. Runs concurrently with the 30 s capture.
        Task { await HealthKitService.shared.refresh() }

        sdk.config.apiKey = KeyLoader.presageAPIKey()
        sdk.config.requestedMetrics =
            SmartSpectraConfig.breathingMetrics + SmartSpectraConfig.cardioMetrics
        sdk.config.cameraPosition = .front
        sdk.config.imageOutputEnabled = true

        do { try await sdk.start() } catch { dismiss(); return }

        let start = Date()
        while elapsed < duration {
            // Dismissal cancels this .task; a cancelled sleep throws instantly,
            // so without this guard the loop busy-spins on the main actor.
            guard !Task.isCancelled, !didFinish else { return }
            try? await Task.sleep(for: .milliseconds(100))
            elapsed = min(duration, Date().timeIntervalSince(start))
        }
        guard !Task.isCancelled else { return }

        sdk.config.imageOutputEnabled = false
        try? await sdk.stop()

        // Absorb any trailing batch delivered right after stop.
        try? await Task.sleep(for: .milliseconds(300))
        mergeMetrics()

        finishScan()
    }

    @MainActor
    private func mergeMetrics() {
        guard let m = sdk.metrics else { return }
        for s in m.cardio.pulseRate where s.value > 0 { pulseByTs[s.timestamp] = s.value }
        for s in m.breathing.rate  where s.value > 0 { breathingByTs[s.timestamp] = s.value }
        for h in m.cardio.hrv       where h.rmssd > 0 { hrvByTs[h.timestamp] = h.rmssd }
    }

    @MainActor
    private func finishScan() {
        guard !didFinish else { return }
        didFinish = true

        let hrSamples = pulseByTs.values.map(Double.init)
        let brSamples = breathingByTs.values.map(Double.init)
        let rmssd     = hrvByTs.max(by: { $0.key < $1.key })?.value ?? 0

        guard !hrSamples.isEmpty else { dismiss(); return }

        let hr = hrSamples.reduce(0, +) / Double(hrSamples.count)
        let br = brSamples.isEmpty ? 0 : brSamples.reduce(0, +) / Double(brSamples.count)
        let pv = rmssd > 0 ? rmssd : computePulseVariability(from: hrSamples)

        let baseline = BaselineStore.shared.currentBaseline()
        let (baseRecovery, baseStress) = ScoringEngine.score(hr: hr, pv: pv, br: br, baseline: baseline)

        let snapshot = HealthKitService.shared.snapshot
        let adjustment = ScoringEngine.healthAdjustment(from: snapshot)
        let (recovery, stress) = ScoringEngine.blend(
            recovery: baseRecovery, stress: baseStress, adjustment: adjustment
        )
        let label = ReadinessLabel.from(score: recovery)

        let result = ScanResult(
            heartRate: hr,
            pulseVariability: pv,
            breathingRate: br,
            recoveryScore: recovery,
            stressScore: stress,
            readinessLabel: label,
            sleepHours: snapshot?.sleepHours,
            hrvOvernight: snapshot?.hrvOvernight,
            restingHeartRate: snapshot?.restingHeartRate,
            trainingLoadMinutes: snapshot?.trainingLoadMinutes,
            healthAdjustment: adjustment?.total
        )

        BaselineStore.shared.append(result)
        Task { await HealthKitService.shared.writeScan(result) }
        Haptics.success()
        onComplete(result)
        dismiss()
    }

    private func computePulseVariability(from bpm: [Double]) -> Double {
        let rr = bpm.filter { $0 > 0 }.map { 60_000.0 / $0 }
        guard rr.count >= 2 else { return 0 }
        let diffs = zip(rr.dropFirst(), rr).map { $0 - $1 }
        let sq = diffs.map { $0 * $0 }
        return sqrt(sq.reduce(0, +) / Double(sq.count))
    }
}

private struct CountdownRing: View {
    let progress: Double
    let secondsRemaining: Int
    let isValid: Bool

    @State private var breathe = false

    private var ringTint: Color { isValid ? Theme.Tint.brand : .white }

    var body: some View {
        ZStack {
            GradientRing(
                progress: progress,
                colors: [ringTint.opacity(0.55), ringTint],
                lineWidth: 8,
                size: 260
            )
            .animation(.linear(duration: 0.1), value: progress)
            .shadow(color: ringTint.opacity(isValid ? 0.4 : 0), radius: 14, x: 0, y: 0)

            Circle()
                .fill(ringTint.opacity(isValid ? 0.06 : 0))
                .frame(width: 260, height: 260)
                .scaleEffect(breathe ? 1.05 : 0.98)
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: breathe)

            VStack(spacing: 2) {
                Text("\(secondsRemaining)")
                    .font(.system(size: 68, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(isValid ? "measuring" : "align face")
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.4)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .onAppear { breathe = true }
    }
}

private struct ErrorOverlay: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.yellow)
            Text("Scan failed")
                .font(.headline)
            Text(message)
                .font(.footnote)
                .multilineTextAlignment(.center)
            Button("Close", action: onDismiss)
                .buttonStyle(.borderedProminent)
        }
        .padding(Theme.Spacing.l)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .padding()
    }
}

private struct ScanGuidanceCard: View {
    let status: ValidationStatus?

    private var guidance: Guidance {
        guard let code = status?.code else {
            return Guidance(icon: "camera.fill", message: "Position your face in the circle", isOK: false)
        }
        switch code {
        case .ok:
            return Guidance(icon: "checkmark.circle.fill", message: "Hold still — measuring", isOK: true)
        case .noFaceFound:
            return Guidance(icon: "face.smiling", message: "No face detected — point the camera at your face", isOK: false)
        case .multipleFacesFound:
            return Guidance(icon: "person.2.fill", message: "Multiple faces detected — scan alone", isOK: false)
        case .faceNotCentered:
            return Guidance(icon: "arrow.up.and.down.and.arrow.left.and.right", message: "Move your face to the center of the screen", isOK: false)
        case .faceSizeOutOfRange:
            return Guidance(icon: "arrow.up.left.and.down.right.magnifyingglass", message: "Adjust distance — hold phone about 30cm from your face", isOK: false)
        case .tooDark:
            return Guidance(icon: "sun.max.fill", message: "Too dark — move to a brighter area or turn on a light", isOK: false)
        case .tooBright:
            return Guidance(icon: "sun.min.fill", message: "Too bright — avoid direct sunlight or bright backlighting", isOK: false)
        case .chestNotVisible:
            return Guidance(icon: "tshirt.fill", message: "Show your upper chest — open your collar if needed", isOK: false)
        case .cameraTuning:
            return Guidance(icon: "camera.aperture", message: "Camera adjusting — hold still for a moment", isOK: false)
        @unknown default:
            return Guidance(icon: "exclamationmark.triangle", message: status?.hint ?? "Adjust position and lighting", isOK: false)
        }
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: guidance.icon)
                .font(.title3)
                .foregroundStyle(guidance.isOK ? .green : .yellow)
                .frame(width: 28)

            Text(guidance.message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)

            Spacer()
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s)
        .background(.black.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .animation(.easeInOut(duration: 0.2), value: guidance.message)
        .accessibilityLabel(guidance.message)
    }

    private struct Guidance: Equatable {
        let icon: String
        let message: String
        let isOK: Bool
    }
}
