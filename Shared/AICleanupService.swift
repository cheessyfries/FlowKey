import Foundation

enum AIProvider: String, CaseIterable, Identifiable {
    case off
    case openAI = "openai"
    case groq

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .openAI: return "OpenAI"
        case .groq: return "Groq"
        }
    }

    var endpoint: URL? {
        switch self {
        case .off: return nil
        case .openAI: return URL(string: "https://api.openai.com/v1/chat/completions")
        case .groq: return URL(string: "https://api.groq.com/openai/v1/chat/completions")
        }
    }

    var model: String {
        switch self {
        case .off: return ""
        case .openAI: return "gpt-4o-mini"
        case .groq: return "llama-3.1-8b-instant"
        }
    }
}

enum AICleanupError: LocalizedError {
    case missingKey
    case invalidResponse
    case server(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "Add an API key in Settings first."
        case .invalidResponse:
            return "The cleanup service sent an unexpected response."
        case .server(let status, let message):
            return "Cleanup failed (\(status)): \(message)"
        }
    }
}

/// Optional LLM cleanup through the native URLSession API. No SDK is used.
enum AICleanupService {
    static func isConfigured(provider: AIProvider, apiKey: String) -> Bool {
        provider != .off && !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func clean(_ text: String, provider: AIProvider, apiKey: String) async throws -> String {
        guard let endpoint = provider.endpoint else { throw AICleanupError.missingKey }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AICleanupError.missingKey }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": provider.model,
            "temperature": 0.2,
            "messages": [
                [
                    "role": "system",
                    "content": "You clean up dictated text. Remove filler words such as um, uh, and like. Fix grammar, spelling, and punctuation. Keep the meaning and tone. Return only the cleaned text."
                ],
                [
                    "role": "user",
                    "content": text
                ]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AICleanupError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let errorObject = json?["error"] as? [String: Any]
            let rawMessage = String(data: data, encoding: .utf8) ?? "Unknown server error"
            let message = (errorObject?["message"] as? String) ?? String(rawMessage.prefix(160))
            throw AICleanupError.server(status: http.statusCode, message: message)
        }

        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard let choices = json?["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AICleanupError.invalidResponse
        }

        let cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw AICleanupError.invalidResponse }
        return cleaned
    }
}
