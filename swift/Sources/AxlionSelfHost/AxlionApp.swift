import SwiftUI
import AppKit
import AxlionCore

// MARK: - Settings store (local file only, 0600)

@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AxlionSettings {
        didSet { save() }
    }

    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        let dir = base.appendingPathComponent("AxlionSelfHost", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("axlion-selfhost-settings.json")
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(AxlionSettings.self, from: data) {
            settings = decoded
        } else {
            settings = AxlionSettings()
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        try? data.write(to: fileURL, options: [.atomic])
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600], ofItemAtPath: fileURL.path
        )
    }

    var accent: Color {
        let rgb = rgb(fromHex: settings.accentHex)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

@main
struct AxlionApp: App {
    @StateObject private var store = SettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 760, minHeight: 560)
        }
        .windowResizability(.contentMinSize)
    }
}

// MARK: - Root

struct ContentView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }
                .tag(0)
            BrainView()
                .tabItem { Label("Brain", systemImage: "brain.head.profile") }
                .tag(1)
            CloudView(selectedTab: $selectedTab)
                .tabItem { Label("Cloud", systemImage: "cloud") }
                .tag(2)
            CustomizeView()
                .tabItem { Label("Customize", systemImage: "paintbrush") }
                .tag(3)
        }
        .tint(store.accent)
        .background(Color.white)
    }
}

// MARK: - Axlion Cloud placeholder (Axlion BYOK for now)

struct CloudView: View {
    @EnvironmentObject private var store: SettingsStore
    @Binding var selectedTab: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Header()

            HStack(spacing: 10) {
                Image(systemName: "cloud")
                    .font(.system(size: 34))
                    .foregroundStyle(store.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Axlion Cloud")
                        .font(.title2.weight(.semibold))
                    Text("Coming later — placeholder for now")
                        .foregroundStyle(.secondary)
                }
            }

            Text("Axlion Cloud will be the paid tier where Axlion manages the quota for you: no pay-as-you-go meter, no dragging on your own limited quota, and it is still your Axlion.")
            Text("It is not switched on yet because it still needs a real payment rail — Stripe on the web, or Apple IAP inside an Apple app — plus the adult-owned account and tax paperwork behind it. No fake checkout, no fake subscription button.")
                .foregroundStyle(.secondary)

            GroupBox("For now: Axlion BYOK") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Until Cloud exists, use Axlion BYOK: bring your own key, it stays on this Mac, and your quota is yours. Or use the local Ollama brain for free and fully offline.")
                    HStack(spacing: 10) {
                        Button("Use Axlion BYOK") {
                            store.settings.mode = .byok
                            selectedTab = 1
                        }
                        Button("Use local brain") {
                            store.settings.mode = .ollama
                            selectedTab = 1
                        }
                    }
                    Text("Current lane: \(store.settings.laneLabel)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            Spacer()
        }
        .padding(24)
    }
}

private struct Header: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        HStack(spacing: 10) {
            Text(store.settings.appName.isEmpty ? "Axlion" : store.settings.appName)
                .font(.title2.weight(.semibold))
            badge("Self-Host")
            badge(store.settings.laneLabel)
            Spacer()
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Color.gray.opacity(0.12), in: Capsule())
    }
}

// MARK: - Chat

struct ChatView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var messages: [ChatMessage] = []
    @State private var prompt = ""
    @State private var status = ""
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Header()
            Text(store.settings.welcome)
                .foregroundStyle(.secondary)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if messages.isEmpty {
                            Text(store.settings.mode == .none
                                ? "Pick a brain in the Brain tab first — local Ollama, or your own key. No account, no gate code."
                                : "Ask Astra anything. \(store.settings.mode == .ollama ? "Local brain, fully offline." : "Using your own key.")")
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 24)
                        }
                        ForEach(messages) { message in
                            HStack {
                                if message.role == "user" { Spacer(minLength: 60) }
                                Text(message.content)
                                    .textSelection(.enabled)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(
                                        message.role == "user" ? store.accent : Color.gray.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 14)
                                    )
                                    .foregroundStyle(message.role == "user" ? Color.white : Color.primary)
                                if message.role != "user" { Spacer(minLength: 60) }
                            }
                            .id(message.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Ask Astra anything…", text: $prompt, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)
                    .onSubmit { send() }
                Button(isWorking ? "Working…" : "Send") { send() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(isWorking || prompt.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if !status.isEmpty {
                Text(status)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
    }

    private func send() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isWorking else { return }
        prompt = ""
        messages.append(ChatMessage(role: "user", content: text))
        isWorking = true
        status = "Working — Astra is thinking…"
        let settings = store.settings
        let history = messages
        let started = Date()
        Task {
            do {
                let reply = try await Brain.chat(settings: settings, messages: history)
                messages.append(ChatMessage(role: "assistant", content: reply.text))
                let seconds = Date().timeIntervalSince(started)
                status = String(
                    format: "Done in %.1fs · %@",
                    seconds,
                    reply.lane == "local" ? "local brain, fully offline" : "your BYOK key"
                )
            } catch {
                status = "Needs attention: \(error.localizedDescription)"
            }
            isWorking = false
        }
    }
}

// MARK: - Brain picker

struct BrainView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var ollamaStatus = "Not checked yet."
    @State private var installedModels: [String] = []
    @State private var testStatus = ""
    @State private var isTesting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Header()
                Text("Your machine, your brain. No account, no gate code — it is your computer.")
                    .foregroundStyle(.secondary)

                GroupBox("Option 1 — Local brain (free, private, offline)") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Install Ollama from ollama.com, then pull a model in Terminal:")
                        Text("ollama pull mistral")
                            .font(.system(.body, design: .monospaced))
                            .padding(8)
                            .background(Color.gray.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                            .textSelection(.enabled)
                        Text("Mistral 7B is about 4.1 GB and wants 8 GB+ RAM. Weaker laptop: ollama pull llama3.2:3b (about 2 GB).")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Text(ollamaStatus)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        HStack {
                            Picker("Local model", selection: $store.settings.ollamaModel) {
                                ForEach(modelChoices, id: \.self) { model in
                                    Text(model).tag(model)
                                }
                            }
                            .frame(maxWidth: 320)
                            Button("Check Ollama") { checkOllama() }
                        }
                        Button("Use local brain") {
                            store.settings.mode = .ollama
                            testStatus = "Local brain selected: \(store.settings.ollamaModel)"
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox("Option 2 — Axlion BYOK (bring your own key)") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your key is stored only in a settings file on this Mac. Axlion never uploads it anywhere except to the endpoint you choose.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        TextField("Endpoint (OpenAI-compatible)", text: $store.settings.byokEndpoint)
                            .textFieldStyle(.roundedBorder)
                        TextField("Model name, e.g. gpt-4o-mini", text: $store.settings.byokModel)
                            .textFieldStyle(.roundedBorder)
                        SecureField("API key — stays on this Mac", text: $store.settings.byokKey)
                            .textFieldStyle(.roundedBorder)
                        Button("Use Axlion BYOK") {
                            store.settings.mode = .byok
                            testStatus = "Axlion BYOK selected: \(store.settings.byokModel)"
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                HStack(spacing: 10) {
                    Button(isTesting ? "Testing…" : "Test brain") { testBrain() }
                        .disabled(isTesting)
                    if !testStatus.isEmpty {
                        Text(testStatus)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(24)
        }
        .onAppear { checkOllama() }
    }

    private var modelChoices: [String] {
        var seen = Set<String>()
        return (installedModels + Brain.recommendedModels + [store.settings.ollamaModel])
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private func checkOllama() {
        ollamaStatus = "Checking for Ollama…"
        Task {
            let result = await Brain.detectOllama()
            installedModels = result.models
            if result.running {
                ollamaStatus = result.models.isEmpty
                    ? "Ollama is running, but no models are pulled yet."
                    : "Ollama is running. Installed: \(result.models.joined(separator: ", "))"
            } else {
                ollamaStatus = result.error ?? "Ollama not reachable."
            }
        }
    }

    private func testBrain() {
        isTesting = true
        testStatus = "Testing…"
        let settings = store.settings
        Task {
            do {
                let reply = try await Brain.chat(
                    settings: settings,
                    messages: [ChatMessage(role: "user", content: "Say the single word: alive")]
                )
                testStatus = "Brain alive (\(reply.lane)): \(reply.text)"
            } catch {
                testStatus = "Needs attention: \(error.localizedDescription)"
            }
            isTesting = false
        }
    }
}

// MARK: - Customize

struct CustomizeView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var accentColor = Color.black

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Header()
            Text("No coding needed. Changes save on this Mac and apply live.")
                .foregroundStyle(.secondary)

            TextField("App name", text: $store.settings.appName)
                .textFieldStyle(.roundedBorder)
            TextField("Welcome text", text: $store.settings.welcome)
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 12) {
                ColorPicker("Accent colour", selection: $accentColor, supportsOpacity: false)
                    .frame(maxWidth: 240)
                Text(store.settings.accentHex)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Divider()

            Text("Pro route — edit the source")
                .font(.headline)
            Text("This Mac app is native Swift and MIT licensed. Open the source, change anything, rebuild the .dmg, ship your version.")
                .foregroundStyle(.secondary)
            Button("Reset customization") {
                store.settings.appName = "Axlion"
                store.settings.welcome = "Your machine, your brain."
                store.settings.accentHex = "#111111"
                accentColor = .black
            }
            Spacer()
        }
        .padding(24)
        .onAppear {
            let rgb = rgb(fromHex: store.settings.accentHex)
            accentColor = Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        .onChange(of: accentColor) { newColor in
            let nsColor = NSColor(newColor).usingColorSpace(.sRGB) ?? .black
            store.settings.accentHex = hexString(
                red: Double(nsColor.redComponent),
                green: Double(nsColor.greenComponent),
                blue: Double(nsColor.blueComponent)
            )
        }
    }
}
