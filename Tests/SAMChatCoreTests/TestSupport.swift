import Foundation
import Testing

@testable import SAMChatCore

func expectThrows<E: Error & Equatable, R>(
    _ expected: E,
    _ expression: () throws -> R
) {
    do {
        _ = try expression()
        Issue.record("Expected \(expected) but no error was thrown")
    } catch {
        #expect(error as? E == expected)
    }
}

final class MemorySettingsStore: SettingsStoring {
    var profile: ProviderProfile?

    init(profile: ProviderProfile? = nil) {
        self.profile = profile
    }

    func load() -> ProviderProfile? {
        profile
    }

    func save(_ profile: ProviderProfile) {
        self.profile = profile
    }
}

final class MemoryAPIKeyStore: APIKeyStoring {
    var keys: [String: String]

    init(keys: [String: String] = [:]) {
        self.keys = keys
    }

    func apiKey(for providerID: String) throws -> String? {
        keys[providerID]
    }

    func save(apiKey: String?, for providerID: String) throws {
        if let apiKey {
            keys[providerID] = apiKey
        } else {
            keys.removeValue(forKey: providerID)
        }
    }
}

enum StreamOutcome {
    case success([String])
    case failure(Error)
}

final class ScriptedStreamer: ChatStreaming {
    private var outcomes: [StreamOutcome]
    private(set) var callCount = 0
    private(set) var receivedMessages: [[ChatMessage]] = []

    init(_ outcomes: [StreamOutcome]) {
        self.outcomes = outcomes
    }

    func stream(
        profile: ProviderProfile,
        apiKey: String,
        messages: [ChatMessage]
    ) -> AsyncThrowingStream<String, Error> {
        callCount += 1
        receivedMessages.append(messages)
        guard !outcomes.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: ChatServiceError.malformedResponse)
            }
        }
        let outcome = outcomes.removeFirst()
        return AsyncThrowingStream { continuation in
            let task = Task {
                switch outcome {
                case .success(let deltas):
                    for delta in deltas {
                        continuation.yield(delta)
                    }
                    continuation.finish()
                case .failure(let error):
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
}

final class StubModelClient: ModelListing {
    var result: Result<[String], Error>
    private(set) var callCount = 0

    init(result: Result<[String], Error>) {
        self.result = result
    }

    func fetchModels(profile: ProviderProfile, apiKey: String) async throws -> [String] {
        callCount += 1
        return try result.get()
    }
}

final class MemoryHistoryPreferencesStore: HistoryPreferencesStoring {
    var retention: HistoryRetention

    init(retention: HistoryRetention = .never) {
        self.retention = retention
    }

    func loadRetention() -> HistoryRetention {
        retention
    }

    func saveRetention(_ retention: HistoryRetention) {
        self.retention = retention
    }
}

final class MemoryAPIKeyRiskStore: APIKeyRiskStoring {
    var acknowledged: Bool

    init(acknowledged: Bool = true) {
        self.acknowledged = acknowledged
    }

    func hasAcknowledged() -> Bool {
        acknowledged
    }

    func acknowledge() {
        acknowledged = true
    }
}

final class FixedContextProvider: LocalContextProviding {
    var text: String?

    init(text: String? = "当前时间：2026-12-19 19:15:00 星期六；操作系统：macOS 27.3") {
        self.text = text
    }

    func contextText() -> String? {
        text
    }
}

func makeTemporaryConversationStore() -> (store: ChatHistoryStore, directory: URL) {
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".cache", isDirectory: true)
        .appendingPathComponent("test-data", isDirectory: true)
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    return (
        ChatHistoryStore(fileURL: directory.appendingPathComponent("conversation.json")),
        directory
    )
}
