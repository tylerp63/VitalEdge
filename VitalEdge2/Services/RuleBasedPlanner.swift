import Foundation

enum RuleBasedPlanner {
    static func plan(for label: ReadinessLabel) -> TrainingRecommendation {
        switch label {
        case .excellent:
            return .init(
                title: "High Capacity Day",
                subtitle: "Your body supports high neural and muscular load.",
                summary: "Autonomic markers indicate strong recovery. High-intensity efforts and explosive work are well supported.",
                physiology: "Pulse variability is elevated and resting metrics are stable.",
                activities: [
                    .init(icon: "dumbbell.fill", title: "Strength", subtitle: "Heavy compound lifts"),
                    .init(icon: "bolt.fill", title: "HIIT", subtitle: "High intensity intervals"),
                    .init(icon: "figure.run", title: "Sprint Work", subtitle: "Speed and power")
                ],
                tips: ["Push for personal records", "Include explosive movements", "Full intensity is encouraged"]
            )
        case .good:
            return .init(
                title: "Strong Capacity",
                subtitle: "You can tolerate strong training stress today.",
                summary: "Recovery is solid. You can train hard, but avoid unnecessary maximal volume.",
                physiology: "Pulse variability and heart rate are near baseline.",
                activities: [
                    .init(icon: "dumbbell.fill", title: "Strength", subtitle: "Moderate-to-heavy sets"),
                    .init(icon: "figure.run", title: "Tempo Run", subtitle: "Sustained hard effort"),
                    .init(icon: "bicycle", title: "Threshold Ride", subtitle: "Controlled high power")
                ],
                tips: ["Progress load or volume", "Include short high-intensity blocks", "Fuel well pre and post"]
            )
        case .average:
            return .init(
                title: "Moderate Capacity",
                subtitle: "Keep intensity controlled and submaximal.",
                summary: "Emphasize quality movement and keep RPE in the 6–7 range.",
                physiology: "Recovery markers are slightly suppressed relative to baseline.",
                activities: [
                    .init(icon: "heart.fill", title: "Zone 2", subtitle: "Conversation pace"),
                    .init(icon: "figure.strengthtraining.traditional", title: "Technique", subtitle: "Form work, lighter volume"),
                    .init(icon: "figure.cooldown", title: "Mobility", subtitle: "Hips, T-spine, ankles")
                ],
                tips: ["Keep RPE around 6–7", "Emphasize technique", "Don't force intensity today"]
            )
        case .belowAverage:
            return .init(
                title: "Low Capacity",
                subtitle: "Limit intensity and reduce total load.",
                summary: "Physiological stress remains elevated. Focus on light movement and breathing.",
                physiology: "Pulse variability is meaningfully below baseline.",
                activities: [
                    .init(icon: "figure.cooldown", title: "Mobility", subtitle: "Gentle full-body flow"),
                    .init(icon: "lungs.fill", title: "Breathwork", subtitle: "Box breathing or 4-7-8"),
                    .init(icon: "figure.walk", title: "Light Cardio", subtitle: "Walk or easy spin")
                ],
                tips: ["Nasal breathing", "Keep HR in easy zone", "Shorten session if needed"]
            )
        case .poor:
            return .init(
                title: "Recovery Priority",
                subtitle: "Prioritize restoration over performance.",
                summary: "Recovery markers are suppressed. Prioritize sleep, hydration, and parasympathetic recovery.",
                physiology: "Autonomic markers are suppressed, indicating incomplete recovery.",
                activities: [
                    .init(icon: "bed.double.fill", title: "Rest Day", subtitle: "Let your body recover"),
                    .init(icon: "drop.fill", title: "Hydration", subtitle: "Electrolytes and water"),
                    .init(icon: "moon.zzz.fill", title: "Sleep", subtitle: "Quality and consistency")
                ],
                tips: ["Prioritize sleep and nutrition", "Light movement is OK", "Avoid intense efforts"]
            )
        }
    }
}
