import Foundation

enum ScoringEngine {
    static let popHR: Double = 65
    static let popPV: Double = 45
    static let popBR: Double = 14

    static func score(
        hr: Double,
        pv: Double,
        br: Double,
        baseline: BaselineStore.Baseline?
    ) -> (recovery: Double, stress: Double) {

        let bHR = baseline?.hrMean ?? popHR
        let bPV = baseline?.pvMean ?? popPV
        let bBR = baseline?.brMean ?? popBR

        let sHR = max(baseline?.hrStd ?? 0, bHR * 0.05)
        let sPV = max(baseline?.pvStd ?? 0, bPV * 0.10)
        let sBR = max(baseline?.brStd ?? 0, bBR * 0.05)

        let zHR = (bHR - hr) / sHR
        let zPV = (pv - bPV) / sPV
        let zBR = (bBR - br) / sBR

        let recoveryZ = 0.7 * zPV + 0.2 * zHR + 0.1 * zBR
        let stressZ   = -0.7 * zPV + -0.5 * zHR + -0.3 * zBR

        return (normalize(recoveryZ), normalize(stressZ))
    }

    static func normalize(_ z: Double) -> Double {
        let clamped = max(-1.5, min(1.5, z))
        let scaled = (clamped + 1.5) / 3.0
        return 20.0 + scaled * 80.0
    }

    // MARK: - Apple Health blending

    struct HealthAdjustment {
        struct Factor: Identifiable {
            let name: String
            let icon: String
            let detail: String
            let points: Double
            var id: String { name }
        }

        let factors: [Factor]

        /// Net effect on the recovery score, capped at ±15 points.
        var total: Double {
            let sum = factors.reduce(0) { $0 + $1.points }
            return max(-15, min(15, sum))
        }
    }

    /// Converts Health metrics into signed readiness points.
    /// Each factor is individually capped; the net total is capped at ±15.
    static func healthAdjustment(from snapshot: HealthSnapshot?) -> HealthAdjustment? {
        guard let s = snapshot, s.hasAnyData else { return nil }
        var factors: [HealthAdjustment.Factor] = []

        if let sleep = s.sleepHours, sleep > 0 {
            // 7 h is neutral; 8 h → +4, 6 h → −4, floor −10, ceiling +6.
            let points = max(-10, min(6, (sleep - 7.0) * 4.0))
            factors.append(.init(
                name: "Sleep", icon: "bed.double.fill",
                detail: formatHours(sleep), points: points
            ))
        }

        if let hrv = s.hrvOvernight, let base = s.hrvBaseline, base > 0 {
            // Overnight HRV vs 14-day norm: +10 % → +4 pts, −15 % → −6 pts.
            let ratio = hrv / base
            let points = max(-8, min(6, (ratio - 1.0) * 40.0))
            factors.append(.init(
                name: "HRV", icon: "waveform.path.ecg",
                detail: String(format: "%.0f ms", hrv), points: points
            ))
        }

        if let rhr = s.restingHeartRate, let base = s.restingHRBaseline, base > 0 {
            // Elevated resting HR signals incomplete recovery: +5 bpm → −6 pts.
            let delta = rhr - base
            let points = max(-8, min(4, -delta * 1.2))
            factors.append(.init(
                name: "Resting HR", icon: "heart.fill",
                detail: String(format: "%.0f bpm", rhr), points: points
            ))
        }

        if let load = s.trainingLoadMinutes {
            // Yesterday's strain: free up to 45 min, then −1 pt per 15 min, cap −6.
            let points = -max(0, min(6, (load - 45.0) / 15.0))
            factors.append(.init(
                name: "Load", icon: "figure.run",
                detail: "\(Int(load)) min", points: points
            ))
        }

        guard !factors.isEmpty else { return nil }
        return HealthAdjustment(factors: factors)
    }

    /// Applies a health adjustment to base scan scores.
    static func blend(
        recovery: Double,
        stress: Double,
        adjustment: HealthAdjustment?
    ) -> (recovery: Double, stress: Double) {
        guard let adjustment else { return (recovery, stress) }
        let adjRecovery = max(0, min(100, recovery + adjustment.total))
        let adjStress = max(0, min(100, stress - adjustment.total * 0.6))
        return (adjRecovery, adjStress)
    }

    static func formatHours(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded())
        return "\(totalMinutes / 60)h \(String(format: "%02d", totalMinutes % 60))m"
    }
}
