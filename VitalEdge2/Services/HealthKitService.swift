import Foundation
import HealthKit
import Observation

@Observable
final class HealthKitService {
    static let shared = HealthKitService()

    private let store = HKHealthStore()
    private let requestedKey = "vitaledge.health.requested"
    private let writeBackKey = "vitaledge.health.writeback"

    private(set) var snapshot: HealthSnapshot?
    private(set) var isRefreshing = false
    /// In-flight refresh; concurrent callers coalesce onto it. Runs as an
    /// unstructured task so SwiftUI view-lifecycle cancellation (e.g. the Today
    /// card scrolling away) can't abort the queries mid-flight and wipe state.
    private var refreshTask: Task<Void, Never>?

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// True once the user has been shown the Health permission sheet.
    /// HealthKit hides read-level grants, so this is the closest connect signal.
    /// Stored (not computed from UserDefaults) so @Observable tracks changes.
    private(set) var hasRequestedAccess: Bool {
        didSet { UserDefaults.standard.set(hasRequestedAccess, forKey: requestedKey) }
    }

    var isConnected: Bool { isAvailable && hasRequestedAccess }

    var isWriteBackEnabled: Bool {
        didSet { UserDefaults.standard.set(isWriteBackEnabled, forKey: writeBackKey) }
    }

    private init() {
        hasRequestedAccess = UserDefaults.standard.bool(forKey: requestedKey)
        isWriteBackEnabled = UserDefaults.standard.bool(forKey: writeBackKey)
    }

    // MARK: - Types

    private var readTypes: Set<HKObjectType> {
        [
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.restingHeartRate),
            HKObjectType.workoutType(),
        ]
    }

    private var shareTypes: Set<HKSampleType> {
        var types: Set<HKSampleType> = [
            HKQuantityType(.heartRate),
            HKQuantityType(.respiratoryRate),
        ]
        #if DEBUG
        // Debug seeding writes sample sleep/HRV/RHR/workout data on the simulator.
        types.formUnion([
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.restingHeartRate),
            HKObjectType.workoutType(),
        ])
        #endif
        return types
    }

    // MARK: - Authorization

    func requestAccess() async {
        guard isAvailable else { return }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            hasRequestedAccess = true
            await refresh()
        } catch {
            // User can retry from Settings; leave hasRequestedAccess unchanged.
        }
    }

    // MARK: - Reads

    func refresh() async {
        guard isConnected else { return }
        if refreshTask == nil {
            refreshTask = Task {
                isRefreshing = true
                defer {
                    isRefreshing = false
                    refreshTask = nil
                }
                snapshot = await fetchSnapshot()
            }
        }
        await refreshTask?.value
    }

    private func fetchSnapshot() async -> HealthSnapshot {
        let now = Date()
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: now)
        let startOfYesterday = cal.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
        // "Last night" spans 8 PM yesterday to noon today (or now, if earlier),
        // so afternoon naps and daytime HRV dips don't masquerade as overnight.
        let lastEvening = cal.date(byAdding: .hour, value: -4, to: startOfToday) ?? startOfToday
        let wakeCutoff = min(now, cal.date(byAdding: .hour, value: 12, to: startOfToday) ?? now)
        // Baselines end at last evening so the night being scored (and today's
        // readings) can't drag their own comparison point toward themselves.
        let baselineStart = cal.date(byAdding: .day, value: -14, to: startOfToday) ?? startOfToday
        let baselineEnd = lastEvening

        async let sleep = sleepHours(from: lastEvening, to: wakeCutoff)
        async let hrvNight = averageQuantity(
            .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            from: lastEvening, to: wakeCutoff
        )
        async let hrvBase = averageQuantity(
            .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            from: baselineStart, to: baselineEnd
        )
        async let rhr = latestQuantity(
            .restingHeartRate,
            unit: HKUnit.count().unitDivided(by: .minute()),
            since: cal.date(byAdding: .hour, value: -48, to: now) ?? startOfYesterday
        )
        async let rhrBase = averageQuantity(
            .restingHeartRate,
            unit: HKUnit.count().unitDivided(by: .minute()),
            from: baselineStart, to: baselineEnd
        )
        async let load = workoutMinutes(
            since: startOfYesterday, within: baselineStart, to: now
        )

        return HealthSnapshot(
            sleepHours: await sleep,
            hrvOvernight: await hrvNight,
            hrvBaseline: await hrvBase,
            restingHeartRate: await rhr,
            restingHRBaseline: await rhrBase,
            trainingLoadMinutes: await load,
            fetchedAt: now
        )
    }

    private func sleepHours(from start: Date, to end: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }

        let asleepValues = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        // Clip to the window: the predicate matches samples that merely overlap
        // it, and only the in-window portion should count toward last night.
        let intervals = samples
            .filter { asleepValues.contains($0.value) }
            .map { (start: max($0.startDate, start), end: min($0.endDate, end)) }
            .filter { $0.start < $0.end }

        // Merge overlaps so multi-source data (watch + phone) isn't double counted.
        var merged: [(start: Date, end: Date)] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else {
                merged.append(interval)
            }
        }

        let seconds = merged.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
        return seconds > 0 ? seconds / 3600.0 : nil
    }

    private func averageQuantity(
        _ id: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from start: Date,
        to end: Date
    ) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate),
            options: .discreteAverage
        )
        guard let stats = try? await descriptor.result(for: store) else { return nil }
        return stats.averageQuantity()?.doubleValue(for: unit)
    }

    private func latestQuantity(
        _ id: HKQuantityTypeIdentifier,
        unit: HKUnit,
        since start: Date
    ) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: nil)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
            limit: 1
        )
        guard let sample = try? await descriptor.result(for: store).first else { return nil }
        return sample.quantity.doubleValue(for: unit)
    }

    /// Workout minutes since `loadStart`. Queries the wider `historyStart`
    /// window to tell a genuine rest day (history exists, nothing recent → 0)
    /// apart from no data / denied read access (nothing at all → nil) —
    /// HealthKit hides read denial, so an empty result is the only signal.
    private func workoutMinutes(since loadStart: Date, within historyStart: Date, to end: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: historyStart, end: end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(predicate)],
            sortDescriptors: []
        )
        guard let workouts = try? await descriptor.result(for: store),
              !workouts.isEmpty else { return nil }
        return workouts
            .filter { $0.endDate >= loadStart }
            .reduce(0.0) { $0 + $1.duration } / 60.0
    }

    // MARK: - Write-back

    /// Saves the scan's averaged heart rate and breathing rate to Health
    /// when the user has enabled write-back and granted sharing.
    func writeScan(_ scan: ScanResult) async {
        guard isWriteBackEnabled, isAvailable else { return }

        let end = scan.date
        let start = end.addingTimeInterval(-30)
        var samples: [HKQuantitySample] = []

        let hrType = HKQuantityType(.heartRate)
        if scan.heartRate > 0, store.authorizationStatus(for: hrType) == .sharingAuthorized {
            samples.append(HKQuantitySample(
                type: hrType,
                quantity: HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: scan.heartRate),
                start: start, end: end
            ))
        }

        let rrType = HKQuantityType(.respiratoryRate)
        if scan.breathingRate > 0, store.authorizationStatus(for: rrType) == .sharingAuthorized {
            samples.append(HKQuantitySample(
                type: rrType,
                quantity: HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: scan.breathingRate),
                start: start, end: end
            ))
        }

        guard !samples.isEmpty else { return }
        try? await store.save(samples)
    }

    // MARK: - Debug seeding

    #if DEBUG
    /// Writes a plausible night of sleep, overnight HRV, a 14-day RHR/HRV
    /// baseline, and yesterday's workout so the pipeline can be demoed on
    /// a fresh simulator.
    func seedSampleData() async {
        guard isConnected else { return }

        let cal = Calendar.current
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)

        // Last night: 23:20 → 07:05 in stages.
        let sleepType = HKCategoryType(.sleepAnalysis)
        var sleepSamples: [HKSample] = []
        let bedtime = cal.date(byAdding: .minute, value: -40, to: startOfToday)!
        let stages: [(HKCategoryValueSleepAnalysis, Int)] = [
            (.asleepCore, 110), (.asleepDeep, 70), (.asleepREM, 55),
            (.asleepCore, 120), (.asleepDeep, 30), (.asleepREM, 80),
        ]
        var cursor = bedtime
        for (stage, minutes) in stages {
            let stageEnd = cal.date(byAdding: .minute, value: minutes, to: cursor)!
            sleepSamples.append(HKCategorySample(
                type: sleepType, value: stage.rawValue, start: cursor, end: stageEnd
            ))
            cursor = stageEnd
        }

        // Overnight HRV (early-morning timestamps so they land inside the
        // overnight window) + resting HR today.
        let hrvType = HKQuantityType(.heartRateVariabilitySDNN)
        let msUnit = HKUnit.secondUnit(with: .milli)
        var hrvSamples: [HKSample] = []
        for (hour, value) in [(2, 58.0), (4, 54.0), (6, 61.0)] {
            let date = cal.date(byAdding: .hour, value: hour, to: startOfToday)!
            hrvSamples.append(HKQuantitySample(
                type: hrvType, quantity: HKQuantity(unit: msUnit, doubleValue: value),
                start: date, end: date
            ))
        }

        let rhrType = HKQuantityType(.restingHeartRate)
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        var rhrSamples: [HKSample] = [HKQuantitySample(
            type: rhrType, quantity: HKQuantity(unit: bpmUnit, doubleValue: 57),
            start: now, end: now
        )]

        // 14-day baselines: slightly lower HRV, slightly higher RHR than today.
        for day in 1...12 {
            let date = cal.date(byAdding: .day, value: -day, to: now)!
            hrvSamples.append(HKQuantitySample(
                type: hrvType,
                quantity: HKQuantity(unit: msUnit, doubleValue: 46 + Double(day % 5) * 2),
                start: date, end: date
            ))
            rhrSamples.append(HKQuantitySample(
                type: rhrType,
                quantity: HKQuantity(unit: bpmUnit, doubleValue: 59 + Double(day % 3)),
                start: date, end: date
            ))
        }

        // Save per type: HKHealthStore.save is all-or-nothing per call, so one
        // denied share type must not sink the other seeds.
        await saveIfAuthorized(sleepSamples, type: sleepType)
        await saveIfAuthorized(hrvSamples, type: hrvType)
        await saveIfAuthorized(rhrSamples, type: rhrType)

        // Yesterday evening: 52-minute run via the non-deprecated builder API.
        // Skip if a prior seed already added one — workouts stack, unlike the
        // interval-merged sleep samples, so repeat taps would inflate load.
        if let existing = await workoutMinutes(
            since: cal.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday,
            within: cal.date(byAdding: .day, value: -14, to: startOfToday) ?? startOfToday,
            to: now
        ), existing > 0 {
            await refresh()
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .running
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        let workoutStart = cal.date(byAdding: .hour, value: -7, to: startOfToday)!
        let workoutEnd = cal.date(byAdding: .minute, value: 52, to: workoutStart)!
        do {
            try await builder.beginCollection(at: workoutStart)
            try await builder.endCollection(at: workoutEnd)
            _ = try await builder.finishWorkout()
        } catch {
            // Simulator may reject workouts without share auth; non-fatal.
        }

        await refresh()
    }

    private func saveIfAuthorized(_ samples: [HKSample], type: HKSampleType) async {
        guard !samples.isEmpty,
              store.authorizationStatus(for: type) == .sharingAuthorized else { return }
        try? await store.save(samples)
    }
    #endif
}
