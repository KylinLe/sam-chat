import Foundation

public struct Conversation: Identifiable, Codable, Equatable, Sendable {
    public static let defaultTitle = "新对话"

    public let id: UUID
    public var title: String
    public var messages: [ChatMessage]
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = Conversation.defaultTitle,
        messages: [ChatMessage] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.messages = messages
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func suggestedTitle(from messages: [ChatMessage]) -> String {
        guard let first = messages.first(where: { $0.role == .user }) else {
            return defaultTitle
        }
        let compact = first.content
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !compact.isEmpty else {
            return defaultTitle
        }
        let limit = 28
        return compact.count > limit
            ? String(compact.prefix(limit)) + "…"
            : compact
    }
}

public struct ChatHistoryState: Codable, Equatable, Sendable {
    public var version: Int
    public var conversations: [Conversation]
    public var activeConversationID: UUID?

    public init(
        version: Int = 2,
        conversations: [Conversation] = [],
        activeConversationID: UUID? = nil
    ) {
        self.version = version
        self.conversations = conversations
        self.activeConversationID = activeConversationID
    }

    public static let empty = ChatHistoryState()
}

public final class ChatHistoryStore {
    private struct LegacySnapshot: Decodable {
        let version: Int?
        let messages: [ChatMessage]
        let updatedAt: Date
    }

    public let fileURL: URL

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let supportDirectory = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            let directory = supportDirectory.appendingPathComponent("SAM Chat", isDirectory: true)
            self.fileURL = directory.appendingPathComponent("conversation.json")
        }
    }

    public func loadState() -> ChatHistoryState {
        guard let data = try? Data(contentsOf: fileURL) else {
            return .empty
        }
        let decoder = JSONDecoder()

        if let state = try? decoder.decode(ChatHistoryState.self, from: data) {
            var repaired = state
            if let active = repaired.activeConversationID,
               repaired.conversations.contains(where: { $0.id == active }) {
                // valid selection
            } else {
                repaired.activeConversationID = repaired.conversations
                    .sorted { $0.updatedAt > $1.updatedAt }
                    .first?
                    .id
            }
            return repaired
        }

        // Version 1 stored one array of messages. Convert it into the first
        // conversation and immediately persist the version 2 shape.
        if let legacy = try? decoder.decode(LegacySnapshot.self, from: data) {
            let messages = legacy.messages.filter {
                !($0.role == .assistant && $0.content.isEmpty)
            }
            guard !messages.isEmpty else {
                return .empty
            }
            let conversation = Conversation(
                title: Conversation.suggestedTitle(from: messages),
                messages: messages,
                createdAt: messages.first?.createdAt ?? legacy.updatedAt,
                updatedAt: legacy.updatedAt
            )
            let migrated = ChatHistoryState(
                conversations: [conversation],
                activeConversationID: conversation.id
            )
            try? saveState(migrated)
            return migrated
        }

        return .empty
    }

    public func saveState(_ state: ChatHistoryState) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var snapshot = state
        snapshot.version = 2
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }
}

public enum HistoryRetention: Int, CaseIterable, Codable, Sendable {
    case never = 0
    case oneDay = 1
    case sevenDays = 7
    case thirtyDays = 30
    case ninetyDays = 90

    public var title: String {
        switch self {
        case .never:
            return "永不"
        case .oneDay:
            return "1 天后"
        case .sevenDays:
            return "7 天后"
        case .thirtyDays:
            return "30 天后"
        case .ninetyDays:
            return "90 天后"
        }
    }

    public var days: Int? {
        self == .never ? nil : rawValue
    }

    public func cutoff(referenceDate: Date = Date()) -> Date? {
        guard let days else { return nil }
        return Calendar.current.date(byAdding: .day, value: -days, to: referenceDate)
    }
}

public protocol HistoryPreferencesStoring {
    func loadRetention() -> HistoryRetention
    func saveRetention(_ retention: HistoryRetention)
}

public final class UserDefaultsHistoryPreferencesStore: HistoryPreferencesStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(
        defaults: UserDefaults = .standard,
        key: String = "samchat.historyRetention.v1"
    ) {
        self.defaults = defaults
        self.key = key
    }

    public func loadRetention() -> HistoryRetention {
        guard defaults.object(forKey: key) != nil else {
            return .never
        }
        return HistoryRetention(rawValue: defaults.integer(forKey: key)) ?? .never
    }

    public func saveRetention(_ retention: HistoryRetention) {
        defaults.set(retention.rawValue, forKey: key)
    }
}
