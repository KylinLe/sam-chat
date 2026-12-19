import Foundation
import Testing

@testable import SAMChatCore

@Suite("Chat history store")
struct ChatHistoryStoreTests {
    private func makeDirectory() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".cache", isDirectory: true)
            .appendingPathComponent("test-data", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    @Test func roundTripsMultipleConversations() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ChatHistoryStore(fileURL: directory.appendingPathComponent("conversation.json"))
        let first = Conversation(
            title: "第一段",
            messages: [ChatMessage(role: .user, content: "你好")],
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )
        let second = Conversation(title: "第二段")
        let state = ChatHistoryState(
            conversations: [first, second],
            activeConversationID: second.id
        )
        try store.saveState(state)
        let loaded = store.loadState()
        #expect(loaded.conversations == [first, second])
        #expect(loaded.activeConversationID == second.id)
        #expect(loaded.version == 2)
        #expect(Conversation.suggestedTitle(from: first.messages) == "你好")
    }

    @Test func migratesVersionOneConversation() throws {
        struct LegacySnapshot: Encodable {
            let version: Int
            let messages: [ChatMessage]
            let updatedAt: Date
        }

        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("conversation.json")
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        let messages = [
            ChatMessage(role: .user, content: "旧版对话里的第一个问题", createdAt: timestamp),
            ChatMessage(role: .assistant, content: "旧版回复", createdAt: timestamp)
        ]
        try JSONEncoder().encode(
            LegacySnapshot(version: 1, messages: messages, updatedAt: timestamp)
        ).write(to: url)

        let store = ChatHistoryStore(fileURL: url)
        let loaded = store.loadState()
        #expect(loaded.version == 2)
        #expect(loaded.conversations.count == 1)
        #expect(loaded.conversations.first?.messages == messages)
        #expect(loaded.conversations.first?.title == "旧版对话里的第一个问题")
        #expect(loaded.activeConversationID == loaded.conversations.first?.id)

        let migratedJSON = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        let migratedDictionary = try #require(migratedJSON as? [String: Any])
        #expect(migratedDictionary["conversations"] != nil)
    }

    @Test func repairsInvalidActiveConversationID() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ChatHistoryStore(fileURL: directory.appendingPathComponent("conversation.json"))
        let conversation = Conversation(title: "唯一")
        try store.saveState(
            ChatHistoryState(
                conversations: [conversation],
                activeConversationID: UUID()
            )
        )
        #expect(store.loadState().activeConversationID == conversation.id)
    }

    @Test func returnsEmptyStateForMissingOrBrokenFile() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("conversation.json")
        let store = ChatHistoryStore(fileURL: url)
        #expect(store.loadState() == .empty)
        try Data("broken".utf8).write(to: url)
        #expect(store.loadState() == .empty)
    }
}
