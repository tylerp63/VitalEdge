import Foundation

struct ScanResult: Codable, Identifiable, Hashable {
    let id: UUID
    let date: Date
    let heartRate: Double
    let pulseVariability: Double
    let breathingRate: Double
    let recoveryScore: Double
    let stressScore: Double
    let readinessLabel: ReadinessLabel

    // Apple Health context captured at scan time (Phase 6).
    // Optional so scans persisted before the Health integration still decode.
    let sleepHours: Double?
    let hrvOvernight: Double?
    let restingHeartRate: Double?
    let trainingLoadMinutes: Double?
    /// Net points the Health context added to (or removed from) the recovery score.
    let healthAdjustment: Double?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        heartRate: Double,
        pulseVariability: Double,
        breathingRate: Double,
        recoveryScore: Double,
        stressScore: Double,
        readinessLabel: ReadinessLabel,
        sleepHours: Double? = nil,
        hrvOvernight: Double? = nil,
        restingHeartRate: Double? = nil,
        trainingLoadMinutes: Double? = nil,
        healthAdjustment: Double? = nil
    ) {
        self.id = id
        self.date = date
        self.heartRate = heartRate
        self.pulseVariability = pulseVariability
        self.breathingRate = breathingRate
        self.recoveryScore = recoveryScore
        self.stressScore = stressScore
        self.readinessLabel = readinessLabel
        self.sleepHours = sleepHours
        self.hrvOvernight = hrvOvernight
        self.restingHeartRate = restingHeartRate
        self.trainingLoadMinutes = trainingLoadMinutes
        self.healthAdjustment = healthAdjustment
    }
}
