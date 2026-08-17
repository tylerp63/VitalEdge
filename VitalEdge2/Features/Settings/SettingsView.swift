import SwiftUI
import SmartSpectra

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var planner = GeminiPlanner.shared
    private let store = BaselineStore.shared
    private let health = HealthKitService.shared

    @State private var apiKeyDraft: String = KeyLoader.userProvidedKey() ?? ""
    @State private var showResetConfirm = false
    @State private var exportItem: ExportItem?
    @State private var showOnboardingAgain = false

    var body: some View {
        NavigationStack {
            Form {
                apiKeySection
                healthSection
                aiSection
                dataSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Surface.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Reset personal baseline?",
                isPresented: $showResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Reset all scans", role: .destructive) {
                    store.clear()
                    Haptics.impact(.heavy)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes every scan and returns readiness scoring to the population baseline until you scan 3 more times.")
            }
            .sheet(item: $exportItem) { item in
                ActivityView(items: [item.url])
            }
            .fullScreenCover(isPresented: $showOnboardingAgain) {
                OnboardingView(onFinish: { showOnboardingAgain = false })
            }
        }
    }

    private var apiKeySection: some View {
        Section {
            SecureField("Paste Presage API key", text: $apiKeyDraft)
                .textContentType(.password)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            HStack {
                Button("Save") {
                    KeyLoader.setUserProvidedKey(apiKeyDraft.trimmingCharacters(in: .whitespaces))
                    Haptics.impact(.light)
                }
                .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                Spacer()
                Button("Use bundled default", role: .destructive) {
                    KeyLoader.setUserProvidedKey(nil)
                    apiKeyDraft = ""
                }
                .disabled(KeyLoader.userProvidedKey() == nil)
            }
            .font(.footnote)
        } header: {
            Text("Presage API Key")
        } footer: {
            Text("The scan uses your key first; falls back to the bundled hackathon key if empty. Get a key at physiology.presagetech.com.")
        }
    }

    private var healthSection: some View {
        Section {
            if !health.isAvailable {
                LabeledContent("Apple Health", value: "Not available")
            } else if !health.isConnected {
                Button {
                    Haptics.impact(.light)
                    Task { await health.requestAccess() }
                } label: {
                    Label("Connect Apple Health", systemImage: "heart.text.square")
                }
            } else {
                LabeledContent("Apple Health", value: "Connected")

                Toggle("Save scans to Health", isOn: Binding(
                    get: { health.isWriteBackEnabled },
                    set: { health.isWriteBackEnabled = $0 }
                ))

                Button {
                    Task { await health.refresh() }
                } label: {
                    Label("Refresh Health data", systemImage: "arrow.clockwise")
                }

                #if DEBUG
                Button {
                    Task { await health.seedSampleData() }
                } label: {
                    Label("Seed sample Health data", systemImage: "testtube.2")
                }
                #endif
            }
        } header: {
            Text("Apple Health")
        } footer: {
            Text("Sleep, HRV, resting heart rate and workouts adjust your readiness score by up to ±15 points. \"Save scans to Health\" writes each scan's heart and breathing rate. Manage access anytime in the Health app.")
        }
    }

    private var aiSection: some View {
        Section {
            Toggle("AI Insights (Gemini)", isOn: Binding(
                get: { planner.isEnabled },
                set: { planner.isEnabled = $0; if !$0 { planner.reset() } }
            ))
        } header: {
            Text("AI Insights")
        } footer: {
            Text("When enabled, each scan generates a training analysis using Google Gemini via Firebase AI Logic. Requires Firebase configuration.")
        }
    }

    private var dataSection: some View {
        Section {
            Button {
                exportItem = makeExportItem()
            } label: {
                Label("Export scans (JSON)", systemImage: "square.and.arrow.up")
            }
            .disabled(store.scans.isEmpty)

            Button(role: .destructive) {
                showResetConfirm = true
            } label: {
                Label("Reset baseline", systemImage: "arrow.counterclockwise")
            }
            .disabled(store.scans.isEmpty)
        } header: {
            Text("Data")
        } footer: {
            Text("Scans are stored locally on this device only.")
        }
    }

    private var aboutSection: some View {
        Section {
            Button {
                showOnboardingAgain = true
            } label: {
                Label("Show intro again", systemImage: "sparkles.rectangle.stack")
            }
            LabeledContent("Total scans", value: "\(store.scans.count)")
            LabeledContent("SmartSpectra SDK", value: SmartSpectraSDK.version)
            LabeledContent("App version", value: Bundle.main.appVersion)
        } header: {
            Text("About")
        }
    }

    private func makeExportItem() -> ExportItem? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(store.scans) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("vitaledge-scans.json")
        try? data.write(to: url, options: .atomic)
        return ExportItem(url: url)
    }
}

private struct ExportItem: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

private extension Bundle {
    var appVersion: String {
        let short = infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(short) (\(build))"
    }
}
