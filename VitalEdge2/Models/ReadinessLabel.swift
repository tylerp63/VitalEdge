import Foundation

enum ReadinessLabel: String, Codable, CaseIterable {
    case poor = "Poor recovery"
    case belowAverage = "Below average"
    case average = "Average"
    case good = "Good"
    case excellent = "Excellent"

    static func from(score: Double) -> ReadinessLabel {
        switch score {
        case ..<40:   return .poor
        case 40..<60: return .belowAverage
        case 60..<75: return .average
        case 75..<90: return .good
        default:      return .excellent
        }
    }

    var voiceOverDescription: String {
        rawValue
    }
}
