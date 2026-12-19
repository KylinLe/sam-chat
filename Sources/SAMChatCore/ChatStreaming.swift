import Foundation

public protocol ChatStreaming {
    func stream(
        profile: ProviderProfile,
        apiKey: String,
        messages: [ChatMessage]
    ) -> AsyncThrowingStream<String, Error>
}

public final class URLSessionChatStreamer: ChatStreaming {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func stream(
        profile: ProviderProfile,
        apiKey: String,
        messages: [ChatMessage]
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let request = try EndpointBuilder.chatRequest(
                        profile: profile,
                        apiKey: apiKey,
                        messages: messages
                    )
                    let (bytes, response) = try await session.bytes(for: request)
                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw ChatServiceError.invalidResponse
                    }

                    guard (200...299).contains(httpResponse.statusCode) else {
                        let errorBody = (try? await Self.collect(bytes)) ?? Data()
                        if Task.isCancelled {
                            continuation.finish()
                            return
                        }
                        throw ChatServiceError.http(
                            status: httpResponse.statusCode,
                            message: EndpointBuilder.extractErrorMessage(from: errorBody)
                        )
                    }

                    let contentType = (httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
                    if contentType.contains("text/event-stream") {
                        for try await line in bytes.lines {
                            if Task.isCancelled {
                                continuation.finish()
                                return
                            }
                            switch try ChatSSEParser.parse(line: line) {
                            case .delta(let text):
                                continuation.yield(text)
                            case .done:
                                continuation.finish()
                                return
                            case .ignored:
                                continue
                            }
                        }
                        continuation.finish()
                    } else {
                        let data = try await Self.collect(bytes)
                        if Task.isCancelled {
                            continuation.finish()
                            return
                        }
                        let content = try ChatResponseDecoder.fullContent(from: data)
                        if !content.isEmpty {
                            continuation.yield(content)
                        }
                        continuation.finish()
                    }
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }

    private static func collect(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
        }
        return data
    }
}

public enum ChatSSEEvent: Equatable, Sendable {
    case delta(String)
    case done
    case ignored
}

public enum ChatSSEParser {
    public static func parse(line: String) throws -> ChatSSEEvent {
        let candidate = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if candidate.isEmpty || candidate.hasPrefix(":") {
            return .ignored
        }
        guard candidate.hasPrefix("data:") else {
            return .ignored
        }

        var payload = String(candidate.dropFirst(5))
        if payload.hasPrefix(" ") {
            payload.removeFirst()
        }
        if payload.trimmingCharacters(in: .whitespacesAndNewlines) == "[DONE]" {
            return .done
        }

        do {
            let chunk = try JSONDecoder().decode(ChatCompletionChunk.self, from: Data(payload.utf8))
            guard let content = chunk.choices.first?.delta?.content, !content.isEmpty else {
                return .ignored
            }
            return .delta(content)
        } catch {
            throw ChatServiceError.malformedResponse
        }
    }
}

struct ChatCompletionChunk: Decodable {
    struct Choice: Decodable {
        let delta: Content?
        let message: Content?
        let text: String?
    }

    struct Content: Decodable {
        let content: String?
    }

    let choices: [Choice]
}

enum ChatResponseDecoder {
    static func fullContent(from data: Data) throws -> String {
        if let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: data),
           let choice = chunk.choices.first {
            if let content = choice.message?.content {
                return content
            }
            if let content = choice.delta?.content {
                return content
            }
            if let text = choice.text {
                return text
            }
        }

        if let message = EndpointBuilder.extractErrorMessage(from: data) {
            throw ChatServiceError.http(status: 200, message: message)
        }
        throw ChatServiceError.invalidResponse
    }
}

public protocol ModelListing {
    func fetchModels(profile: ProviderProfile, apiKey: String) async throws -> [String]
}

public final class OpenAIModelClient: ModelListing {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchModels(profile: ProviderProfile, apiKey: String) async throws -> [String] {
        let request = try EndpointBuilder.modelsRequest(profile: profile, apiKey: apiKey)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ChatServiceError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw ChatServiceError.http(
                status: httpResponse.statusCode,
                message: EndpointBuilder.extractErrorMessage(from: data)
            )
        }

        guard let object = try? JSONSerialization.jsonObject(with: data) else {
            throw ChatServiceError.invalidResponse
        }

        var rawEntries: [[String: Any]] = []
        if let dictionary = object as? [String: Any] {
            if let dataEntries = dictionary["data"] as? [[String: Any]] {
                rawEntries = dataEntries
            } else if let modelEntries = dictionary["models"] as? [[String: Any]] {
                rawEntries = modelEntries
            }
        } else if let array = object as? [[String: Any]] {
            rawEntries = array
        }

        let identifiers = rawEntries.compactMap { entry -> String? in
            if let identifier = entry["id"] as? String, !identifier.isEmpty {
                return identifier
            }
            if let name = entry["name"] as? String, !name.isEmpty {
                return name
            }
            return nil
        }

        return Array(Set(identifiers)).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
    }
}
