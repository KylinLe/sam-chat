import Foundation

public enum EndpointBuilder {
    private struct WireMessage: Encodable {
        let role: String
        let content: String
    }

    private struct ChatCompletionRequestPayload: Encodable {
        let model: String
        let messages: [WireMessage]
        let stream: Bool
    }

    public static func normalizedBaseURL(from raw: String) throws -> URL {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              var components = URLComponents(string: trimmed),
              let rawScheme = components.scheme,
              let host = components.host,
              !host.isEmpty,
              components.user == nil,
              components.password == nil
        else {
            throw ChatServiceError.invalidBaseURL
        }

        let scheme = rawScheme.lowercased()
        let isLoopback = ["localhost", "127.0.0.1", "::1", "0:0:0:0:0:0:0:1"].contains(host.lowercased())
        guard scheme == "https" || (scheme == "http" && isLoopback) else {
            throw ChatServiceError.insecureBaseURL
        }

        guard components.query == nil, components.fragment == nil else {
            throw ChatServiceError.invalidBaseURL
        }

        components.scheme = scheme
        var path = components.path
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        for suffix in ["/chat/completions", "/models"] where path.lowercased().hasSuffix(suffix) {
            path.removeLast(suffix.count)
            break
        }
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        if path == "/" {
            path = ""
        }
        components.path = path

        guard let result = components.url else {
            throw ChatServiceError.invalidBaseURL
        }
        return result
    }

    public static func chatCompletionsURL(from rawBaseURL: String) throws -> URL {
        try append("chat/completions", to: normalizedBaseURL(from: rawBaseURL))
    }

    public static func modelsURL(from rawBaseURL: String) throws -> URL {
        try append("models", to: normalizedBaseURL(from: rawBaseURL))
    }

    private static func append(_ suffix: String, to base: URL) throws -> URL {
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw ChatServiceError.invalidBaseURL
        }
        let basePath = components.path
        components.path = (basePath.isEmpty ? "" : basePath) + "/" + suffix
        guard let result = components.url else {
            throw ChatServiceError.invalidBaseURL
        }
        return result
    }

    public static func chatRequest(
        profile: ProviderProfile,
        apiKey: String,
        messages: [ChatMessage]
    ) throws -> URLRequest {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            throw ChatServiceError.missingAPIKey
        }

        let model = profile.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            throw ChatServiceError.missingModel
        }

        let url = try chatCompletionsURL(from: profile.baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("SAMChat/0.1", forHTTPHeaderField: "User-Agent")

        var wireMessages = [WireMessage(role: ChatRole.system.rawValue, content: SAMChatDefaults.systemPrompt)]
        for message in messages where message.role == .system && !message.content.isEmpty {
            wireMessages.append(WireMessage(role: ChatRole.system.rawValue, content: message.content))
        }
        for message in messages where message.role != .system {
            let content = message.content
            guard !content.isEmpty else { continue }
            wireMessages.append(WireMessage(role: message.role.rawValue, content: content))
        }

        let payload = ChatCompletionRequestPayload(
            model: model,
            messages: wireMessages,
            stream: true
        )
        request.httpBody = try JSONEncoder().encode(payload)
        return request
    }

    public static func modelsRequest(profile: ProviderProfile, apiKey: String) throws -> URLRequest {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            throw ChatServiceError.missingAPIKey
        }

        var request = URLRequest(url: try modelsURL(from: profile.baseURL))
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("SAMChat/0.1", forHTTPHeaderField: "User-Agent")
        return request
    }

    static func extractErrorMessage(from data: Data) -> String? {
        if let object = try? JSONSerialization.jsonObject(with: data) {
            if let message = extractErrorMessage(fromJSON: object) {
                return message
            }
        }

        guard let text = String(data: data, encoding: .utf8) else {
            return nil
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 500 else {
            return nil
        }
        return trimmed
    }

    private static func extractErrorMessage(fromJSON object: Any) -> String? {
        if let dictionary = object as? [String: Any] {
            if let error = dictionary["error"] {
                if let string = error as? String, !string.isEmpty {
                    return string
                }
                if let errorDictionary = error as? [String: Any] {
                    for key in ["message", "detail", "code"] {
                        if let string = errorDictionary[key] as? String, !string.isEmpty {
                            return string
                        }
                    }
                }
            }
            for key in ["message", "detail", "error_description"] {
                if let string = dictionary[key] as? String, !string.isEmpty {
                    return string
                }
            }
        }
        return nil
    }
}
