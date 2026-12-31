import Foundation

public enum BrainMode: String, Codable, CaseIterable, Sendable {
    case none
    case ollama
    case byok

    public var label: String {
        switch self {
        case .none: return "No brain yet"
        case .ollama: return "Local brain (Ollama)"
        case .byok: return "BYOK (your own key)"
        }
    }
}

public struct AxlionSettings: Codable, Equatable, Sendable {
    public var mode: BrainMode
    public var ollamaModel: String
    public var byokEndpoint: String
    public var byokModel: String
    public var byokKey: String
    public var appName: String
    public var welcome: String
    public var accentHex: String

    public init(
        mode: BrainMode = .none,
        ollamaModel: String = "mistral",
        byokEndpoint: String = "https://api.openai.com/v1",
        byokModel: String = "",
        byokKey: String = "",
        appName: String = "Axlion",
        welcome: String = "Your machine, your brain.",
        accentHex: String = "#111111"
    ) {
        self.mode = mode
        self.ollamaModel = ollamaModel
        self.byokEndpoint = byokEndpoint
        self.byokModel = byokModel
        self.byokKey = byokKey
        self.appName = appName
        self.welcome = welcome
        self.accentHex = accentHex
    }

    public var laneLabel: String {
        switch mode {
        case .none: return "no brain yet"
        case .ollama: return "Local · \(ollamaModel)"
        case .byok: return "BYOK · \(byokModel)"
        }
    }
}

public struct ChatMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var role: String
    public var content: String

    public init(id: UUID = UUID(), role: String, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }
}

public struct APIMessage: Codable, Equatable, Sendable {
    public var role: String
    public var content: String
    public init(role: String, content: String) {
        self.role = role
        self.content = content
    }
}

public struct OllamaChatBody: Codable, Equatable, Sendable {
    public var model: String
    public var messages: [APIMessage]
    public var stream: Bool
    public init(model: String, messages: [APIMessage], stream: Bool = false) {
        self.model = model
        self.messages = messages
        self.stream = stream
    }
}

public struct BYOKChatBody: Codable, Equatable, Sendable {
    public var model: String
    public var messages: [APIMessage]
    public var temperature: Double
    public init(model: String, messages: [APIMessage], temperature: Double = 0.6) {
        self.model = model
        self.messages = messages
        self.temperature = temperature
    }
}

public enum AxlionError: LocalizedError, Equatable {
    case noBrain
    case noKey
    case noModel
    case badEndpoint(String)
    case http(Int, String)
    case emptyReply

    public var errorDescription: String? {
        switch self {
        case .noBrain:
            return "Pick a brain first: Local (Ollama) or BYOK in the Brain tab."
        case .noKey:
            return "No BYOK key saved yet — add it in the Brain tab."
        case .noModel:
            return "No model name saved yet — add one in the Brain tab."
        case .badEndpoint(let value):
            return "That endpoint does not look like a valid URL: \(value)"
        case .http(let status, let detail):
            return "Brain answered \(status). \(detail)"
        case .emptyReply:
            return "The brain answered, but the reply was empty."
        }
    }
}

public enum Brain {
    public static let ollamaBase = "http://localhost:11434"
    public static let recommendedModels = ["mistral", "llama3.2:3b", "qwen2.5:7b"]

    public static func normalizedEndpoint(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }

    public static func apiMessages(from messages: [ChatMessage]) -> [APIMessage] {
        messages.map { APIMessage(role: $0.role, content: $0.content) }
    }

    // MARK: Ollama

    private struct OllamaTags: Decodable {
        struct Model: Decodable { let name: String }
        let models: [Model]?
    }

    private struct OllamaChatResponse: Decodable {
        struct Message: Decodable { let content: String? }
        let message: Message?
    }

    public static func detectOllama(session: URLSession = .shared) async -> (running: Bool, models: [String], error: String?) {
        guard let url = URL(string: "\(ollamaBase)/api/tags") else {
            return (false, [], "Bad Ollama URL.")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                return (false, [], "Ollama answered \(status).")
            }
            let decoded = try JSONDecoder().decode(OllamaTags.self, from: data)
            return (true, (decoded.models ?? []).map(\.name), nil)
        } catch {
            return (false, [], "Ollama not reachable at localhost:11434 — install it from ollama.com, then pull a model.")
        }
    }

    // MARK: BYOK

    private struct BYOKResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message?
        }
        let choices: [Choice]?
    }

    // MARK: Chat

    public static func chat(
        settings: AxlionSettings,
        messages: [ChatMessage],
        session: URLSession = .shared
    ) async throws -> (text: String, lane: String) {
        let api = apiMessages(from: messages)
        switch settings.mode {
        case .none:
            throw AxlionError.noBrain

        case .ollama:
            guard !settings.ollamaModel.isEmpty else { throw AxlionError.noModel }
            guard let url = URL(string: "\(ollamaBase)/api/chat") else {
                throw AxlionError.badEndpoint(ollamaBase)
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 120
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(
                OllamaChatBody(model: settings.ollamaModel, messages: api)
            )
            let (data, response) = try await session.data(for: request)
            try check(response, data: data, hint: "Is the model pulled? Run: ollama pull \(settings.ollamaModel)")
            let decoded = try JSONDecoder().decode(OllamaChatResponse.self, from: data)
            guard let text = decoded.message?.content, !text.isEmpty else {
                throw AxlionError.emptyReply
            }
            return (text, "local")

        case .byok:
            guard !settings.byokKey.isEmpty else { throw AxlionError.noKey }
            guard !settings.byokModel.isEmpty else { throw AxlionError.noModel }
            let base = normalizedEndpoint(settings.byokEndpoint)
            guard let url = URL(string: "\(base)/chat/completions"),
                  url.scheme == "https" || url.host == "localhost" || url.host == "127.0.0.1"
            else {
                throw AxlionError.badEndpoint(settings.byokEndpoint)
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 60
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(settings.byokKey)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONEncoder().encode(
                BYOKChatBody(model: settings.byokModel, messages: api)
            )
            let (data, response) = try await session.data(for: request)
            try check(response, data: data, hint: "Check the key, endpoint, and model name.")
            let decoded = try JSONDecoder().decode(BYOKResponse.self, from: data)
            guard let text = decoded.choices?.first?.message?.content, !text.isEmpty else {
                throw AxlionError.emptyReply
            }
            return (text, "byok")
        }
    }

    private static func check(_ response: URLResponse, data: Data, hint: String) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw AxlionError.http(http.statusCode, hint)
        }
    }
}

// MARK: - Hex colour

public struct RGB: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

public func rgb(fromHex hex: String) -> RGB {
    var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.hasPrefix("#") { value.removeFirst() }
    guard value.count == 6, let number = UInt32(value, radix: 16) else {
        return RGB(red: 0.07, green: 0.07, blue: 0.07)
    }
    return RGB(
        red: Double((number >> 16) & 0xFF) / 255,
        green: Double((number >> 8) & 0xFF) / 255,
        blue: Double(number & 0xFF) / 255
    )
}

public func hexString(red: Double, green: Double, blue: Double) -> String {
    func byte(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
    return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
}
