import Foundation
import Testing

@testable import SAMChatCore

private func mockEnvironment() -> (baseURL: String, apiKey: String)? {
    let environment = ProcessInfo.processInfo.environment
    guard let baseURL = environment["SAMCHAT_MOCK_BASE_URL"],
          let apiKey = environment["SAMCHAT_MOCK_API_KEY"]
    else {
        return nil
    }
    return (baseURL, apiKey)
}

@Suite("Local HTTP integration")
struct LocalHTTPIntegrationTests {
    @Test func streamsSSEFromLocalCompatibleServer() async throws {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-stream"
        )
        let streamer = URLSessionChatStreamer()
        var reply = ""
        for try await delta in streamer.stream(
            profile: profile,
            apiKey: environment.apiKey,
            messages: [ChatMessage(role: .user, content: "请回复问候")]
        ) {
            reply += delta
        }
        #expect(reply == "你好，我是 SAM。")
    }

    @Test func decodesNonStreamingJSONFallback() async throws {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-json"
        )
        let streamer = URLSessionChatStreamer()
        var reply = ""
        for try await delta in streamer.stream(
            profile: profile,
            apiKey: environment.apiKey,
            messages: [ChatMessage(role: .user, content: "你好")]
        ) {
            reply += delta
        }
        #expect(reply == "非流式回复")
    }

    @Test func surfacesHTTP401WithProviderMessage() async {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-stream"
        )
        do {
            for try await _ in URLSessionChatStreamer().stream(
                profile: profile,
                apiKey: "wrong-key",
                messages: [ChatMessage(role: .user, content: "你好")]
            ) {}
            Issue.record("Expected an unauthorized error")
        } catch {
            #expect(error as? ChatServiceError == .http(status: 401, message: "mock: invalid api key"))
        }
    }

    @Test func modelListingFromLocalServer() async throws {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-stream"
        )
        let models = try await OpenAIModelClient().fetchModels(
            profile: profile,
            apiKey: environment.apiKey
        )
        #expect(models == ["mock-json", "mock-stream"])
    }

    @Test
    @MainActor
    func viewModelStreamsAndPersistsFromLocalServer() async throws {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-stream"
        )
        let settings = MemorySettingsStore(profile: profile)
        let keys = MemoryAPIKeyStore(keys: ["custom": environment.apiKey])
        let conversation = makeTemporaryConversationStore()
        defer { try? FileManager.default.removeItem(at: conversation.directory) }

        let model = ChatViewModel(
            settingsStore: settings,
            keyStore: keys,
            historyStore: conversation.store,
            historyPreferences: MemoryHistoryPreferencesStore(),
            apiKeyRiskStore: MemoryAPIKeyRiskStore(),
            streamer: URLSessionChatStreamer(),
            modelClient: OpenAIModelClient(),
            contextProvider: FixedContextProvider()
        )
        model.draft = "你好"
        model.sendMessage()

        let deadline = Date().addingTimeInterval(5)
        while model.isStreaming && Date() < deadline {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        #expect(!model.isStreaming)
        #expect(model.errorMessage == nil)
        #expect(model.messages.map(\.role) == [.user, .assistant])
        #expect(model.messages.map(\.content) == ["你好", "你好，我是 SAM。"])
        #expect(
            conversation.store.loadState().conversations.first?
                .messages.last?.content == "你好，我是 SAM。"
        )
    }

    @Test
    @MainActor
    func viewModelUsesRSSSearchFromLocalServer() async throws {
        guard let environment = mockEnvironment() else { return }
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: environment.baseURL,
            model: "mock-stream"
        )
        let searchEndpoint = URL(string: environment.baseURL)!
            .deletingLastPathComponent()
            .appendingPathComponent("search")
        let settings = MemorySettingsStore(profile: profile)
        let keys = MemoryAPIKeyStore(keys: ["custom": environment.apiKey])
        let conversation = makeTemporaryConversationStore()
        defer { try? FileManager.default.removeItem(at: conversation.directory) }

        let model = ChatViewModel(
            settingsStore: settings,
            keyStore: keys,
            historyStore: conversation.store,
            historyPreferences: MemoryHistoryPreferencesStore(),
            apiKeyRiskStore: MemoryAPIKeyRiskStore(),
            streamer: URLSessionChatStreamer(),
            modelClient: OpenAIModelClient(),
            contextProvider: FixedContextProvider(),
            searchProvider: BingRSSWebSearchClient(endpoint: searchEndpoint),
            webSearchPreferences: MemoryWebSearchPreferencesStore(enabled: true)
        )
        model.draft = "联网搜索测试"
        model.sendMessage()

        let deadline = Date().addingTimeInterval(5)
        while model.isStreaming && Date() < deadline {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        #expect(!model.isStreaming)
        #expect(model.errorMessage == nil)
        #expect(model.messages.map(\.role) == [.user, .assistant])
        #expect(model.messages.last?.sources?.count == 2)
        #expect(model.messages.last?.sources?.first?.title == "Mock result for 联网搜索测试")
        #expect(model.messages.last?.sources?.first?.url == "https://example.com/mock-search")
        #expect(
            conversation.store.loadState().conversations.first?
                .messages.last?.sources?.count == 2
        )
    }
}
