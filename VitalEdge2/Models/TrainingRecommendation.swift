import Foundation

struct TrainingRecommendation: Equatable {
    let title: String
    let subtitle: String
    let summary: String
    let physiology: String
    let activities: [Activity]
    let tips: [String]

    struct Activity: Equatable, Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let subtitle: String
    }
}

struct AIInsight: Decodable, Equatable {
    let training: Section
    let nervousSystem: Section
    let recovery: Section

    struct Section: Decodable, Equatable {
        let title: String
        let content: String
    }

    enum CodingKeys: String, CodingKey {
        case training, recovery
        case nervousSystem = "nervous_system"
    }
}
