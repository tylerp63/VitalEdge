import Foundation
import Observation

@Observable
final class BaselineStore {
    static let shared = BaselineStore()

    private let key = "vitaledge.scans.v1"
    private let baselineWindow = 14
    private let calibrationThreshold = 3

    private(set) var scans: [ScanResult] = []

    var scanCount: Int { scans.count }
    var latestScan: ScanResult? { scans.last }
    var hasEnoughForBaseline: Bool { scans.count >= calibrationThreshold }
    var isCalibrating: Bool { scans.count < calibrationThreshold }

    init() {
        load()
    }

    func append(_ scan: ScanResult) {
        scans.append(scan)
        scans.sort { $0.date < $1.date }
        save()
    }

    func clear() {
        scans = []
        save()
    }

    struct Baseline {
        let hrMean: Double
        let hrStd: Double
        let pvMean: Double
        let pvStd: Double
        let brMean: Double
        let brStd: Double
    }

    func currentBaseline() -> Baseline? {
        guard hasEnoughForBaseline else { return nil }
        let window = Array(scans.suffix(baselineWindow))
        return Baseline(
            hrMean: mean(window.map(\.heartRate)),
            hrStd:  std(window.map(\.heartRate)),
            pvMean: mean(window.map(\.pulseVariability)),
            pvStd:  std(window.map(\.pulseVariability)),
            brMean: mean(window.map(\.breathingRate)),
            brStd:  std(window.map(\.breathingRate))
        )
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([ScanResult].self, from: data)
        else { return }
        scans = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(scans) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    func mean(_ xs: [Double]) -> Double {
        guard !xs.isEmpty else { return 0 }
        return xs.reduce(0, +) / Double(xs.count)
    }

    func std(_ xs: [Double]) -> Double {
        guard xs.count > 1 else { return 0 }
        let m = mean(xs)
        let variance = xs.map { pow($0 - m, 2) }.reduce(0, +) / Double(xs.count - 1)
        return sqrt(variance)
    }
}
