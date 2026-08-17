import Foundation

/// Point-in-time view of the Apple Health metrics that feed readiness scoring.
/// Plain value type — no HealthKit dependency — so ScoringEngine stays pure.
struct HealthSnapshot: Equatable {
    /// Hours slept last night (merged asleep intervals).
    var sleepHours: Double?
    /// Average overnight HRV (SDNN, ms).
    var hrvOvernight: Double?
    /// 14-day average HRV (SDNN, ms) — personal baseline.
    var hrvBaseline: Double?
    /// Most recent resting heart rate (bpm) within the last 48 h.
    var restingHeartRate: Double?
    /// 14-day average resting heart rate (bpm) — personal baseline.
    var restingHRBaseline: Double?
    /// Workout minutes since the start of yesterday.
    var trainingLoadMinutes: Double?

    var fetchedAt: Date = .now

    var hasAnyData: Bool {
        sleepHours != nil
            || hrvOvernight != nil
            || restingHeartRate != nil
            || trainingLoadMinutes != nil
    }
}
