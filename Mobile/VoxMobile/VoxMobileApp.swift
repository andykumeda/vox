import SwiftUI
import VoxCore

@main
struct VoxMobileApp: App {
    @StateObject private var coordinator = MobileDictationCoordinator.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        URLCache.disableShared()
    }

    var body: some Scene {
        WindowGroup {
            MobileRootView(coordinator: coordinator)
                .onOpenURL { coordinator.handle(url: $0) }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active {
                        coordinator.resumePendingRequestIfNeeded()
                    }
                }
        }
    }
}

struct MobileRootView: View {
    @ObservedObject var coordinator: MobileDictationCoordinator

    var body: some View {
        TabView {
            NavigationStack { SetupView(coordinator: coordinator) }
                .tabItem { Label("Setup", systemImage: "checklist") }
            NavigationStack { HistoryView(store: coordinator.history) }
                .tabItem { Label("History", systemImage: "clock") }
            NavigationStack { DictionaryListView(store: coordinator.dictionary) }
                .tabItem { Label("Dictionary", systemImage: "character.book.closed") }
            NavigationStack { SettingsView(settings: coordinator.settings) }
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}

private struct SetupView: View {
    @ObservedObject var coordinator: MobileDictationCoordinator
    @State private var confirmingReset = false
    @State private var resetRequestID: UUID?

    var body: some View {
        List {
            Section {
                Label("Open Settings → General → Keyboard → Keyboards", systemImage: "1.circle")
                Label("Add Vox Keyboard", systemImage: "2.circle")
                Label("Enable Allow Full Access", systemImage: "3.circle")
                Label("Choose a provider and save its API key in Vox Settings", systemImage: "4.circle")
                Label("In a text field, switch to Vox Keyboard and tap the microphone. Open Vox if prompted, then return to the field to stop and insert.", systemImage: "5.circle")
            } header: {
                Text("Get started")
            } footer: {
                Text("Full Access lets the keyboard exchange only Vox request state and completed transcription text with this app.")
            }

            Section("Status") {
                HStack {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 10, height: 10)
                    Text(coordinator.statusMessage)
                }
                if coordinator.phase == .recording && coordinator.activeRequestID != nil {
                    Button("Stop and transcribe") {
                        coordinator.stopRecording()
                    }
                    Button("Cancel", role: .cancel) {
                        coordinator.cancel()
                    }
                } else if coordinator.activeRequestID != nil {
                    Button("Cancel", role: .cancel) { coordinator.cancel() }
                } else if ![.idle, .cancelled, .consumed].contains(coordinator.phase) {
                    Button("Reset dictation…", role: .destructive) {
                        resetRequestID = coordinator.pendingRequestID
                        confirmingReset = true
                    }
                }
            }
        }
        .navigationTitle("Vox for iPhone")
        .alert("Reset this dictation?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                coordinator.resetExchangeState(matching: resetRequestID)
            }
        } message: {
            Text("This discards any text still waiting for the keyboard. Saved history stays on this iPhone.")
        }
    }

    private var statusColor: Color {
        switch coordinator.phase {
        case .recording: return .red
        case .transcribing, .requestingHandoff, .stopRequested: return .orange
        case .ready, .consumed: return .green
        case .failed: return .red
        default: return .secondary
        }
    }
}

private struct HistoryView: View {
    @ObservedObject var store: MobileHistoryStore

    var body: some View {
        List {
            if let error = store.errorMessage {
                Text(error)
                Button("Reload saved history") { store.reload() }
            }
            ForEach(store.entries.reversed()) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.text)
                        .textSelection(.enabled)
                    Text(entry.timestamp, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contextMenu {
                    Button("Copy") { UIPasteboard.general.string = entry.text }
                }
            }
            .onDelete { reversedOffsets in
                let count = store.entries.count
                let original = IndexSet(reversedOffsets.map { count - 1 - $0 })
                store.delete(at: original)
            }
        }
        .overlay {
            if store.entries.isEmpty && store.errorMessage == nil {
                ContentUnavailableView("No Dictations Yet", systemImage: "waveform")
            }
        }
        .navigationTitle("History")
    }
}

private struct DictionaryListView: View {
    @ObservedObject var store: DictionaryStore
    @State private var showingAdd = false

    var body: some View {
        List {
            ForEach(store.entries) { entry in
                VStack(alignment: .leading) {
                    Text(entry.replacement).font(.headline)
                    Text("Say “\(entry.spoken)”")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { store.delete(id: entry.id) }
                }
            }
        }
        .overlay {
            if store.entries.isEmpty {
                ContentUnavailableView("No Dictionary Entries", systemImage: "character.book.closed")
            }
        }
        .navigationTitle("Dictionary")
        .toolbar {
            Button("Add", systemImage: "plus") { showingAdd = true }
        }
        .sheet(isPresented: $showingAdd) {
            AddDictionaryEntryView(store: store)
        }
    }
}

private struct AddDictionaryEntryView: View {
    @ObservedObject var store: DictionaryStore
    @Environment(\.dismiss) private var dismiss
    @State private var spoken = ""
    @State private var replacement = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("What Vox hears", text: $spoken)
                TextField("What Vox should write", text: $replacement)
            }
            .navigationTitle("Add Word")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.add(DictionaryEntry(
                            id: UUID().uuidString,
                            spoken: spoken,
                            replacement: replacement,
                            mode: .prose
                        ))
                        dismiss()
                    }
                    .disabled(spoken.trimmingCharacters(in: .whitespaces).isEmpty || replacement.isEmpty)
                }
            }
        }
    }
}

private struct SettingsView: View {
    @ObservedObject var settings: MobileSettings

    var body: some View {
        Form {
            Section("API keys") {
                SecureField("OpenAI API key", text: $settings.apiKey)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Save OpenAI Key") { settings.saveAPIKey(provider: .openai) }
                SecureField("OpenRouter API key", text: $settings.openrouterAPIKey)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Save OpenRouter Key") { settings.saveAPIKey(provider: .openrouter) }
                if let message = settings.saveMessage {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Dictation") {
                Picker("Dictation provider", selection: $settings.dictationProvider) {
                    ForEach(DictationProvider.allCases, id: \.self) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                Picker("Cleanup provider", selection: $settings.cleanupProvider) {
                    ForEach(MobileCleanupProvider.allCases, id: \.self) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                Toggle("Smart Cleanup", isOn: $settings.smartCleanupEnabled)
                Text("Say “verbatim” or “literal” first to bypass cleanup for one dictation.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("API/service configuration") {
                ForEach(MobileSettings.serviceKeys, id: \.self) { key in
                    VStack(alignment: .leading) {
                        Text(key.rawValue).font(.caption)
                        TextField(key.rawValue, text: Binding(
                            get: { settings.serviceValues[key] ?? "" },
                            set: { settings.serviceValues[key] = $0 }
                        ))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    }
                }
                Button("Save service configuration") { settings.saveServiceConfiguration() }
                Text("Environment overrides take precedence over saved settings; blank values restore bundled defaults. API keys stay in Keychain.")
                    .font(.caption).foregroundStyle(.secondary)
                if let message = settings.serviceSaveMessage {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Privacy") {
                Text("Your dictation provider receives audio. Smart Cleanup sends text, including any applied dictionary replacements, to your cleanup provider. Vox does not attach your dictionary. Local history is encrypted; pending keyboard text is not. Cancelling cannot recall data already sent.")
            }
        }
        .navigationTitle("Settings")
    }
}
