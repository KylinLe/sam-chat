import Foundation
import Testing

@testable import SAMChatCore

@MainActor
private struct Harness {
    let model: ChatViewModel
    let settings: MemorySettingsStore
    let keys: MemoryAPIKeyStore
    let history: ChatHistoryStore
    let historyPreferences: MemoryHistoryPreferencesStore
    let riskStore: MemoryAPIKeyRiskStore
    let searchPreferences: MemoryWebSearchPreferencesStore
    let directory: URL

    func cleanup() {
        try? FileManager.default.removeItem(at: directory)
    }
}

@Suite("ChatViewModel")
@MainActor
struct ChatViewModelTests {
    private func waitUntil(
        timeout: TimeInterval = 3,
        _ condition: @escaping @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return condition()
    }

    private func makeHarness(
        streamer: ScriptedStreamer,
        configured: Bool = true,
        retention: HistoryRetention = .never,
        acknowledged: Bool = true,
        contextProvider: LocalContextProviding = FixedContextProvider(),
        modelClient: ModelListing? = nil,
        existingState: ChatHistoryState? = nil,
        searchProvider: WebSearchProviding? = nil,
        webSearchEnabled: Bool = false
    ) -> Harness {
        let settings = MemorySettingsStore(profile: .starter)
        let keys = MemoryAPIKeyStore(keys: configured ? ["deepseek": "test-key"] : [:])
        let storage = makeTemporaryConversationStore()
        if let existingState {
            try? storage.store.saveState(existingState)
        }
        let preferences = MemoryHistoryPreferencesStore(retention: retention)
        let riskStore = MemoryAPIKeyRiskStore(acknowledged: acknowledged)
        let searchPreferences = MemoryWebSearchPreferencesStore(enabled: webSearchEnabled)
        let model = ChatViewModel(
            settingsStore: settings,
            keyStore: keys,
            historyStore: storage.store,
            historyPreferences: preferences,
            apiKeyRiskStore: riskStore,
            streamer: streamer,
            modelClient: modelClient ?? StubModelClient(result: .success([])),
            contextProvider: contextProvider,
            searchProvider: searchProvider ?? StubWebSearchProvider(),
            webSearchPreferences: searchPreferences
        )
        return Harness(
            model: model,
            settings: settings,
            keys: keys,
            history: storage.store,
            historyPreferences: preferences,
            riskStore: riskStore,
            searchPreferences: searchPreferences,
            directory: storage.directory
        )
    }

    @Test func sendStreamsAndPersistsAssistantReply() async throws {
        let streamer = ScriptedStreamer([.success(["你", "好！"])])
        let harness = makeHarness(streamer: streamer)
        defer { harness.cleanup() }

        #expect(harness.model.isConfigured)
        #expect(harness.model.screen == .chat)
        harness.model.draft = " 你好 "
        harness.model.sendMessage()

        let finished = await waitUntil { !harness.model.isStreaming }
        #expect(finished)
        #expect(harness.model.draft == "")
        #expect(harness.model.messages.map(\.role) == [.user, .assistant])
        #expect(harness.model.messages.map(\.content) == ["你好", "你好！"])
        #expect(harness.model.activeConversation?.title == "你好")
        #expect(harness.model.errorMessage == nil)

        let stored = harness.history.loadState()
        #expect(stored.conversations.count == 1)
        #expect(stored.conversations.first?.messages.map(\.content) == ["你好", "你好！"])
        #expect(stored.activeConversationID == harness.model.activeConversationID)
    }

    @Test func failureShowsErrorAndRetryRecovers() async {
        let firstFailure = ChatServiceError.http(status: 500, message: "upstream down")
        let harness = makeHarness(
            streamer: ScriptedStreamer([
                .failure(firstFailure),
                .success(["恢复了"])
            ])
        )
        defer { harness.cleanup() }

        harness.model.draft = "你好"
        harness.model.sendMessage()
        let firstFinished = await waitUntil { !harness.model.isStreaming }
        #expect(firstFinished)
        #expect(harness.model.messages.map(\.role) == [.user])
        #expect(harness.model.errorMessage != nil)
        #expect(harness.model.canRetry)

        harness.model.retryLastResponse()
        let retryFinished = await waitUntil { !harness.model.isStreaming }
        #expect(retryFinished)
        #expect(harness.model.messages.map(\.content) == ["你好", "恢复了"])
        #expect(harness.model.errorMessage == nil)
    }

    @Test func newConversationKeepsPreviousConversationInHistory() async {
        let harness = makeHarness(streamer: ScriptedStreamer([.success(["hi"])]))
        defer { harness.cleanup() }

        harness.model.draft = "hello"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })
        let oldID = harness.model.activeConversationID
        #expect(oldID != nil)

        harness.model.newConversation()
        #expect(harness.model.messages.isEmpty)
        #expect(harness.model.conversations.count == 2)
        #expect(harness.model.activeConversationID != oldID)

        let stored = harness.history.loadState()
        #expect(stored.conversations.count == 2)
        #expect(
            stored.conversations.first(where: { $0.id == oldID })?.messages.map(\.content)
                == ["hello", "hi"]
        )
        #expect(stored.activeConversationID == harness.model.activeConversationID)
    }

    @Test func savingSettingsWritesProfileAndKeyStore() throws {
        let harness = makeHarness(
            streamer: ScriptedStreamer([]),
            configured: false
        )
        defer { harness.cleanup() }

        #expect(!harness.model.isConfigured)
        #expect(harness.model.screen == .settings)
        harness.model.draftProfile = ProviderProfile(
            presetID: "deepseek",
            baseURL: "https://api.deepseek.com/v1/",
            model: " deepseek-chat ",
            includeComputerContext: false
        )
        harness.model.draftAPIKey = " new-key "
        harness.model.saveSettingsAndContinue()

        #expect(harness.model.isConfigured)
        #expect(harness.model.screen == .chat)
        #expect(harness.model.activeProfile.baseURL == "https://api.deepseek.com/v1")
        #expect(harness.model.activeProfile.model == "deepseek-chat")
        #expect(harness.model.activeProfile.includeComputerContext == false)
        #expect(harness.keys.keys["deepseek"] == "new-key")
        #expect(harness.settings.profile?.baseURL == "https://api.deepseek.com/v1")
    }

    @Test func testConnectionPopulatesModelsAndFirstModel() async throws {
        let client = StubModelClient(result: .success(["deepseek-reasoner", "deepseek-chat"]))
        let harness = makeHarness(streamer: ScriptedStreamer([]), modelClient: client)
        defer { harness.cleanup() }

        harness.model.openSettings()
        harness.model.draftProfile.model = ""
        harness.model.testConnection()
        #expect(await waitUntil { !harness.model.isFetchingModels })
        #expect(harness.model.availableModels == ["deepseek-chat", "deepseek-reasoner"])
        #expect(harness.model.draftProfile.model == "deepseek-chat")
        #expect(harness.model.settingsError == nil)
        #expect(client.callCount == 1)
    }

    @Test func unconfiguredLaunchStartsOnSettings() {
        let harness = makeHarness(streamer: ScriptedStreamer([]), configured: false)
        defer { harness.cleanup() }
        #expect(harness.model.screen == .settings)
        #expect(harness.model.draftProfile == .starter)
    }

    @Test func computerContextIsInjectedOnlyWhenAllowedAndIsNotPersisted() async {
        let streamer = ScriptedStreamer([
            .success(["第一次回复"]),
            .success(["第二次回复"])
        ])
        let harness = makeHarness(streamer: streamer)
        defer { harness.cleanup() }

        harness.model.draft = "现在几点？"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })

        let firstRequest = streamer.receivedMessages.last ?? []
        #expect(
            firstRequest.contains {
                $0.role == .system && $0.content.contains("当前时间：2026-12-19 19:15:00")
            }
        )
        let stored = harness.history.loadState()
        #expect(stored.conversations.flatMap(\.messages).allSatisfy { $0.role != .system })

        harness.model.openSettings()
        harness.model.draftProfile.includeComputerContext = false
        harness.model.saveSettingsAndContinue()
        harness.model.draft = "再说一次"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })

        let secondRequest = streamer.receivedMessages.last ?? []
        #expect(!secondRequest.contains(where: { $0.role == .system }))
        #expect(harness.model.messages.last?.content == "第二次回复")
    }

    @Test func riskNoticeIsAcknowledgedOnceThroughTheStore() {
        let first = makeHarness(streamer: ScriptedStreamer([]), acknowledged: false)
        defer { first.cleanup() }
        #expect(first.model.isShowingAPIKeyRiskNotice)
        first.model.acknowledgeAPIKeyRiskNotice()
        #expect(!first.model.isShowingAPIKeyRiskNotice)
        #expect(first.riskStore.acknowledged)

        let second = makeHarness(streamer: ScriptedStreamer([]), acknowledged: first.riskStore.acknowledged)
        defer { second.cleanup() }
        #expect(!second.model.isShowingAPIKeyRiskNotice)
    }

    @Test func historySelectionDeletionAndClearAllWork() throws {
        let now = Date()
        let oldConversation = Conversation(
            title: "旧对话",
            messages: [ChatMessage(role: .user, content: "旧问题")],
            createdAt: now.addingTimeInterval(-4_000),
            updatedAt: now.addingTimeInterval(-4_000)
        )
        let newerConversation = Conversation(
            title: "新对话记录",
            messages: [ChatMessage(role: .user, content: "新问题")],
            createdAt: now.addingTimeInterval(-1_000),
            updatedAt: now.addingTimeInterval(-1_000)
        )
        let harness = makeHarness(
            streamer: ScriptedStreamer([]),
            existingState: ChatHistoryState(
                conversations: [oldConversation, newerConversation],
                activeConversationID: oldConversation.id
            )
        )
        defer { harness.cleanup() }

        #expect(harness.model.activeConversationID == oldConversation.id)
        harness.model.openHistory()
        #expect(harness.model.screen == .history)

        harness.model.openConversation(newerConversation.id)
        #expect(harness.model.screen == .chat)
        #expect(harness.model.activeConversationID == newerConversation.id)
        #expect(harness.history.loadState().activeConversationID == newerConversation.id)

        harness.model.deleteConversation(newerConversation.id)
        #expect(harness.model.conversations.count == 1)
        #expect(harness.model.activeConversationID == oldConversation.id)

        harness.model.deleteAllConversations()
        #expect(harness.model.conversations.count == 1)
        #expect(harness.model.messages.isEmpty)
        #expect(harness.history.loadState().activeConversationID == harness.model.activeConversationID)
    }

    @Test func retentionPrunesExpiredConversationsOnLaunch() throws {
        let now = Date()
        let stale = Conversation(
            title: "过期",
            messages: [ChatMessage(role: .user, content: "旧消息")],
            updatedAt: now.addingTimeInterval(-40 * 86_400)
        )
        let recent = Conversation(
            title: "最近",
            messages: [ChatMessage(role: .user, content: "新消息")],
            updatedAt: now.addingTimeInterval(-2 * 86_400)
        )
        let harness = makeHarness(
            streamer: ScriptedStreamer([]),
            retention: .thirtyDays,
            existingState: ChatHistoryState(
                conversations: [stale, recent],
                activeConversationID: stale.id
            )
        )
        defer { harness.cleanup() }

        #expect(harness.model.conversations.map(\.id) == [recent.id])
        #expect(harness.model.activeConversationID == recent.id)
        #expect(harness.history.loadState().conversations.map(\.id) == [recent.id])
        #expect(harness.model.historyRetention == .thirtyDays)
    }

    @Test func changingRetentionPersistsAndDeletesImmediately() throws {
        let now = Date()
        let recent = Conversation(
            title: "两天前",
            messages: [ChatMessage(role: .user, content: "旧消息")],
            updatedAt: now.addingTimeInterval(-2 * 86_400)
        )
        let harness = makeHarness(
            streamer: ScriptedStreamer([]),
            existingState: ChatHistoryState(
                conversations: [recent],
                activeConversationID: recent.id
            )
        )
        defer { harness.cleanup() }

        #expect(harness.model.conversations.count == 1)
        harness.model.setHistoryRetention(.oneDay)
        #expect(harness.model.historyRetention == .oneDay)
        #expect(harness.historyPreferences.retention == .oneDay)
        #expect(harness.model.conversations.count == 1)
        #expect(harness.model.messages.isEmpty)
        #expect(harness.model.activeConversationID != recent.id)
        #expect(harness.history.loadState().conversations.count == 1)
    }

    @Test func emptyCompletionShowsErrorAndRemovesAssistantPlaceholder() async {
        let streamer = ScriptedStreamer([.success([])])
        let harness = makeHarness(streamer: streamer)
        defer { harness.cleanup() }

        harness.model.draft = "你好"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })
        #expect(harness.model.messages.map(\.role) == [.user])
        #expect(harness.model.errorMessage != nil)
    }

    @Test func webSearchAddsContextAndPersistsSources() async throws {
        let sources = [
            WebSearchSource(
                title: "Swift 文档",
                url: "https://example.com/swift",
                snippet: "Swift programming language documentation"
            ),
            WebSearchSource(
                title: "Swift 新闻",
                url: "https://example.com/news",
                snippet: "Recent Swift announcements"
            ),
        ]
        let searchProvider = StubWebSearchProvider(result: .success(sources))
        let streamer = ScriptedStreamer([.success(["根据资料回答 [1]。"])])
        let harness = makeHarness(streamer: streamer, searchProvider: searchProvider)
        defer { harness.cleanup() }

        harness.model.setWebSearchEnabled(true)
        #expect(harness.model.isWebSearchEnabled)
        #expect(harness.searchPreferences.enabled)

        harness.model.draft = "Swift 是什么？"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })

        #expect(searchProvider.queries == ["Swift 是什么？"])
        #expect(searchProvider.limits == [5])
        #expect(streamer.callCount == 1)
        let requestMessages = try #require(streamer.receivedMessages.first)
        let context = try #require(
            requestMessages.first { $0.role == .system && $0.content.hasPrefix("[联网搜索结果]") }
        )
        #expect(context.content.contains("Swift 文档"))
        #expect(context.content.contains("https://example.com/swift"))
        #expect(context.content.contains("[2]"))
        #expect(harness.model.messages.last?.sources == sources)
        #expect(
            harness.history.loadState().conversations.first?
                .messages.last?.sources == sources
        )
        #expect(harness.model.errorMessage == nil)
    }

    @Test func webSearchIsOffByDefaultAndSkipsProvider() async {
        let searchProvider = StubWebSearchProvider(result: .success([]))
        let streamer = ScriptedStreamer([.success(["正常回答"])])
        let harness = makeHarness(streamer: streamer, searchProvider: searchProvider)
        defer { harness.cleanup() }

        harness.model.draft = "普通问题"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })

        #expect(!harness.model.isWebSearchEnabled)
        #expect(searchProvider.queries.isEmpty)
        #expect(streamer.callCount == 1)
        #expect(
            streamer.receivedMessages.first?.contains {
                $0.role == .system && $0.content.hasPrefix("[联网搜索结果]")
            } == false
        )
    }

    @Test func webSearchFailureStopsBeforeModelRequest() async {
        let searchProvider = StubWebSearchProvider(
            result: .failure(WebSearchError.network("离线"))
        )
        let streamer = ScriptedStreamer([.success(["不应发送"])])
        let harness = makeHarness(streamer: streamer, searchProvider: searchProvider)
        defer { harness.cleanup() }

        harness.model.setWebSearchEnabled(true)
        harness.model.draft = "查一下新闻"
        harness.model.sendMessage()
        #expect(await waitUntil { !harness.model.isStreaming })

        #expect(searchProvider.queries == ["查一下新闻"])
        #expect(streamer.callCount == 0)
        #expect(harness.model.messages.map(\.role) == [.user])
        #expect(harness.model.errorMessage?.contains("联网搜索") == true)
        #expect(harness.model.canRetry)
    }

    @Test func stoppingDuringWebSearchCancelsTheSearch() async {
        let searchProvider = DelayedWebSearchProvider(delayNanoseconds: 300_000_000)
        let streamer = ScriptedStreamer([.success(["不应发送"])])
        let harness = makeHarness(streamer: streamer, searchProvider: searchProvider)
        defer { harness.cleanup() }

        harness.model.setWebSearchEnabled(true)
        harness.model.draft = "慢查询"
        harness.model.sendMessage()
        #expect(await waitUntil { harness.model.isSearchingWeb })
        harness.model.stopStreaming()
        try? await Task.sleep(nanoseconds: 50_000_000)

        #expect(!harness.model.isStreaming)
        #expect(!harness.model.isSearchingWeb)
        #expect(streamer.callCount == 0)
        #expect(harness.model.messages.map(\.role) == [.user])
        #expect(harness.model.errorMessage == nil)
    }
}
