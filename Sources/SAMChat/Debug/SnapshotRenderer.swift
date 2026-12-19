#if DEBUG
import AppKit
import SAMChatCore
import SwiftUI

private final class SnapshotSettingsStore: SettingsStoring {
    var profile: ProviderProfile?

    init(_ profile: ProviderProfile?) {
        self.profile = profile
    }

    func load() -> ProviderProfile? {
        profile
    }

    func save(_ profile: ProviderProfile) {
        self.profile = profile
    }
}

private final class SnapshotKeyStore: APIKeyStoring {
    var keys: [String: String]

    init(_ keys: [String: String]) {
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

private final class SnapshotStreamer: ChatStreaming {
    func stream(
        profile: ProviderProfile,
        apiKey: String,
        messages: [ChatMessage]
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish()
        }
    }
}

private final class SnapshotModelClient: ModelListing {
    func fetchModels(profile: ProviderProfile, apiKey: String) async throws -> [String] {
        []
    }
}

private final class SnapshotHistoryPreferencesStore: HistoryPreferencesStoring {
    var retention: HistoryRetention

    init(_ retention: HistoryRetention = .never) {
        self.retention = retention
    }

    func loadRetention() -> HistoryRetention {
        retention
    }

    func saveRetention(_ retention: HistoryRetention) {
        self.retention = retention
    }
}

private final class SnapshotRiskStore: APIKeyRiskStoring {
    var acknowledged: Bool

    init(_ acknowledged: Bool) {
        self.acknowledged = acknowledged
    }

    func hasAcknowledged() -> Bool {
        acknowledged
    }

    func acknowledge() {
        acknowledged = true
    }
}

private final class SnapshotWebSearchPreferencesStore: WebSearchPreferencesStoring {
    var enabled: Bool

    init(_ enabled: Bool = false) {
        self.enabled = enabled
    }

    func loadEnabled() -> Bool {
        enabled
    }

    func saveEnabled(_ enabled: Bool) {
        self.enabled = enabled
    }
}

@MainActor
enum SnapshotRenderer {
    private static let canvas = CGSize(
        width: SAMChatDefaults.panelWidth + 60,
        height: SAMChatDefaults.panelHeight + 60
    )

    static func makeDebugViewModel() -> ChatViewModel {
        makeModel(
            profile: .starter,
            configured: true,
            history: makeConversation(messages: [], name: "debug-session")
        )
    }

    static func renderIfRequested() -> Bool {
        let arguments = CommandLine.arguments
        guard let flagIndex = arguments.firstIndex(of: "--snapshot"),
              flagIndex + 1 < arguments.count
        else {
            return false
        }

        let directory = URL(fileURLWithPath: arguments[flagIndex + 1], isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let settings = ProviderProfile.starter

            let chatModel = makeModel(
                profile: settings,
                configured: true,
                history: makeConversation(messages: sampleMessages, name: "conversation")
            )
            let emptyModel = makeModel(
                profile: settings,
                configured: true,
                history: makeConversation(messages: [], name: "empty")
            )
            let searchModel = makeModel(
                profile: settings,
                configured: true,
                history: makeConversation(messages: sampleSearchMessages, name: "search"),
                webSearchEnabled: true
            )
            let settingsModel = makeModel(
                profile: nil,
                configured: false,
                history: makeConversation(messages: [], name: "settings")
            )
            let historyModel = makeModel(
                profile: settings,
                configured: true,
                history: makeHistoryStore(),
                retention: .sevenDays
            )
            historyModel.openHistory()
            let riskModel = makeModel(
                profile: settings,
                configured: true,
                history: makeConversation(messages: [], name: "risk"),
                riskAcknowledged: false
            )

            try renderWithHostingView(
                RootView(model: chatModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("chat-light.png")
            )
            try renderWithHostingView(
                RootView(model: chatModel),
                colorScheme: .dark,
                to: directory.appendingPathComponent("chat-dark.png")
            )
            chatModel.openSettings()
            try renderWithHostingView(
                RootView(model: chatModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("settings-configured-light.png")
            )
            try renderWithHostingView(
                RootView(model: emptyModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("empty-light.png")
            )
            try renderWithHostingView(
                RootView(model: searchModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("search-light.png")
            )
            try renderWithHostingView(
                RootView(model: settingsModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("settings-light.png")
            )
            try renderWithHostingView(
                RootView(model: settingsModel),
                colorScheme: .dark,
                to: directory.appendingPathComponent("settings-dark.png")
            )
            try renderWithHostingView(
                RootView(model: historyModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("history-light.png")
            )
            try renderWithHostingView(
                RootView(model: riskModel),
                colorScheme: .light,
                to: directory.appendingPathComponent("risk-light.png")
            )
            print("Snapshots written to \(directory.path)")
            return true
        } catch {
            fputs("Snapshot rendering failed: \(error)\n", stderr)
            exit(1)
        }
    }

    private static var sampleMessages: [ChatMessage] {
        [
            ChatMessage(
                role: .user,
                content: "用一张小表格对比一下 Liquid Glass 和普通材质。"
            ),
            ChatMessage(
                role: .assistant,
                content: """
                **Liquid Glass** 适合悬浮在内容之上的控件；普通材质更适合长时间阅读的正文。

                | 场景 | 建议 | 原因 |
                | --- | :---: | --- |
                | 浮层、工具栏 | Liquid Glass | 层次清晰 |
                | 长段正文 | 高对比底面 | 更易阅读 |

                要一起看看你的界面适合哪一种吗？
                """
            )
        ]
    }

    private static var sampleSearchMessages: [ChatMessage] {
        [
            ChatMessage(
                role: .user,
                content: "最近 Swift 有什么值得关注的新变化？"
            ),
            ChatMessage(
                role: .assistant,
                content: """
                根据搜索结果，近期值得关注的方向包括：

                1. Swift 6 的严格并发检查帮助在编译期发现数据竞争 [1]。
                2. Swift Testing 提供了更简洁的测试写法 [2]。

                如果你愿意，我可以继续展开其中某一项。
                """,
                sources: [
                    WebSearchSource(
                        title: "Swift 6: Eliminate data races",
                        url: "https://www.swift.org/blog/swift-6/",
                        snippet: "Swift 6 helps developers eliminate data races at compile time."
                    ),
                    WebSearchSource(
                        title: "Swift Testing",
                        url: "https://developer.apple.com/xcode/swift-testing/",
                        snippet: "A modern testing library for Swift."
                    ),
                ]
            ),
        ]
    }

    private static func makeModel(
        profile: ProviderProfile?,
        configured: Bool,
        history: ChatHistoryStore,
        retention: HistoryRetention = .never,
        riskAcknowledged: Bool = true,
        webSearchEnabled: Bool = false
    ) -> ChatViewModel {
        ChatViewModel(
            settingsStore: SnapshotSettingsStore(profile),
            keyStore: SnapshotKeyStore(configured ? ["deepseek": "sk-snapshot"] : [:]),
            historyStore: history,
            historyPreferences: SnapshotHistoryPreferencesStore(retention),
            apiKeyRiskStore: SnapshotRiskStore(riskAcknowledged),
            streamer: SnapshotStreamer(),
            modelClient: SnapshotModelClient(),
            webSearchPreferences: SnapshotWebSearchPreferencesStore(webSearchEnabled)
        )
    }

    private static func makeHistoryStore() -> ChatHistoryStore {
        let now = Date()
        let items: [(String, String, TimeInterval)] = [
            ("解释一下这个报错", "这个报错通常是因为...", -600),
            ("帮我写一段 Swift 代码", "下面是一个最小的示例...", -6 * 3600),
            ("周末去哪儿玩", "可以考虑城市周边的...", -30 * 3600),
            ("如何练习英语口语", "每天花十分钟...", -4 * 86_400)
        ]
        let conversations = items.enumerated().map { index, item in
            let date = now.addingTimeInterval(item.2)
            return Conversation(
                title: item.0,
                messages: [
                    ChatMessage(role: .user, content: item.1, createdAt: date),
                    ChatMessage(role: .assistant, content: "这是第 \(index + 1) 段对话的回复。", createdAt: date)
                ],
                createdAt: date,
                updatedAt: date
            )
        }
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("samchat-snapshots", isDirectory: true)
        let store = ChatHistoryStore(
            fileURL: directory.appendingPathComponent("history-\(UUID().uuidString).json")
        )
        try? store.saveState(
            ChatHistoryState(
                conversations: conversations,
                activeConversationID: conversations.first?.id
            )
        )
        return store
    }

    private static func makeConversation(
        messages: [ChatMessage],
        name: String
    ) -> ChatHistoryStore {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("samchat-snapshots", isDirectory: true)
        let store = ChatHistoryStore(
            fileURL: directory.appendingPathComponent("\(name)-\(UUID().uuidString).json")
        )
        if messages.isEmpty {
            try? store.saveState(.empty)
        } else {
            let conversation = Conversation(
                title: Conversation.suggestedTitle(from: messages),
                messages: messages,
                createdAt: messages.first?.createdAt ?? Date(),
                updatedAt: Date()
            )
            try? store.saveState(
                ChatHistoryState(
                    conversations: [conversation],
                    activeConversationID: conversation.id
                )
            )
        }
        return store
    }

    private static func renderWithHostingView(
        _ rootView: RootView,
        colorScheme: ColorScheme,
        to url: URL
    ) throws {
        let content = SnapshotBackdrop(colorScheme: colorScheme) {
            rootView
        }
        let frame = NSRect(origin: .zero, size: canvas)
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let hostingView = NSHostingView(rootView: content)
        hostingView.frame = frame
        hostingView.wantsLayer = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = hostingView
        window.isReleasedWhenClosed = false
        window.alphaValue = 0.01
        window.orderFrontRegardless()

        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        hostingView.layoutSubtreeIfNeeded()
        hostingView.displayIfNeeded()

        guard let bitmap = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) else {
            window.orderOut(nil)
            throw SnapshotError.renderFailed(url.lastPathComponent)
        }
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        let png = bitmap.representation(using: .png, properties: [:])
        window.orderOut(nil)
        window.close()

        guard let png else {
            throw SnapshotError.renderFailed(url.lastPathComponent)
        }
        try png.write(to: url)
    }
}

private enum SnapshotError: Error {
    case renderFailed(String)
}

private struct SnapshotBackdrop<Content: View>: View {
    let colorScheme: ColorScheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [
                        Color(red: 0.05, green: 0.06, blue: 0.11),
                        Color(red: 0.11, green: 0.08, blue: 0.20)
                    ]
                    : [
                        Color(red: 0.93, green: 0.95, blue: 1.0),
                        Color(red: 0.86, green: 0.88, blue: 0.98)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(colorScheme == .dark
                    ? Color(red: 0.18, green: 0.48, blue: 0.95).opacity(0.55)
                    : Color(red: 0.35, green: 0.70, blue: 1.0).opacity(0.55))
                .frame(width: 300, height: 300)
                .blur(radius: 70)
                .offset(x: 150, y: -200)

            Circle()
                .fill(colorScheme == .dark
                    ? Color(red: 0.58, green: 0.30, blue: 0.90).opacity(0.55)
                    : Color(red: 0.65, green: 0.48, blue: 0.99).opacity(0.42))
                .frame(width: 330, height: 330)
                .blur(radius: 80)
                .offset(x: -160, y: 220)

            content()
        }
        .frame(
            width: SAMChatDefaults.panelWidth + 60,
            height: SAMChatDefaults.panelHeight + 60
        )
        .environment(\.colorScheme, colorScheme)
    }
}
#endif
