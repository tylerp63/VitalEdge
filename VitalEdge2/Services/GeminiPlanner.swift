import Foundation
import FirebaseAILogic

@MainActor
@Observable
final class GeminiPlanner {
    static let shared = GeminiPlanner()

    var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "vitaledge.ai.enabled") }
        set { UserDefaults.standard.set(newValue, forKey: "vitaledge.ai.enabled") }
    }

    var insight: AIInsight?
    var isLoading = false
    var lastError: String?

    private let model: GenerativeModel = {
        FirebaseAI.firebaseAI(backend: .googleAI())
            .generativeModel(modelName: "gemini-2.5-flash")
    }()

    func generate(for scan: ScanResult, plannedEffort: Double) async {
        guard isEnabled else { return }
        isLoading = true
        defer { isLoading = false }

        let prompt = """
        You are a sports physiologist. Return ONLY valid JSON, no markdown.

        Readiness Score: \(Int(scan.recoveryScore))
        Classification: \(scan.readinessLabel.rawValue)
        Planned Effort: \(Int(plannedEffort))%
        \(healthContextLines(for: scan))

        Schema:
        {
          "training": {"title": "string", "content": "string"},
          "nervous_system": {"title": "string", "content": "string"},
          "recovery": {"title": "string", "content": "string"}
        }

        Keep each content under 60 words. Professional tone.
        """

        do {
            let response = try await model.generateContent(prompt)
            guard let text = response.text else {
                lastError = "Empty response from AI"
                return
            }
            let cleaned = text
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            insight = try JSONDecoder().decode(AIInsight.self, from: Data(cleaned.utf8))
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            insight = nil
        }
    }

    func reset() {
        insight = nil
        lastError = nil
    }

    /// Apple Health context lines for the prompt; empty when the scan has none.
    private func healthContextLines(for scan: ScanResult) -> String {
        var lines: [String] = []
        if let sleep = scan.sleepHours {
            lines.append("Last Night's Sleep: \(ScoringEngine.formatHours(sleep))")
        }
        if let hrv = scan.hrvOvernight {
            lines.append("Overnight HRV (SDNN): \(Int(hrv)) ms")
        }
        if let rhr = scan.restingHeartRate {
            lines.append("Resting Heart Rate: \(Int(rhr)) bpm")
        }
        if let load = scan.trainingLoadMinutes {
            lines.append("Workout Load Since Yesterday: \(Int(load)) min")
        }
        if let adj = scan.healthAdjustment, adj != 0 {
            lines.append("Health Adjustment Applied to Score: \(adj > 0 ? "+" : "")\(Int(adj)) points")
        }
        return lines.isEmpty ? "" : lines.joined(separator: "\n")
    }
}
