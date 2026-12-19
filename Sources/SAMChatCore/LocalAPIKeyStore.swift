import Foundation

public enum LocalAPIKeyStoreError: Error, LocalizedError, Equatable {
    case invalidData
    case cannotRead(String)
    case cannotWrite(String)

    public var errorDescription: String? {
        switch self {
        case .invalidData:
            return "本机的 API Key 数据文件格式不正确。"
        case .cannotRead(let message):
            return "无法读取本机的 API Key 文件：\(message)"
        case .cannotWrite(let message):
            return "无法保存 API Key 到本机文件：\(message)"
        }
    }
}

public enum APIKeyStorageInfo {
    public static let displayPath = "~/Library/Application Support/SAM Chat/api-keys.json"
    public static let riskSummary = "API Key 会以明文保存在本机文件中（权限仅当前用户可读）。它不像钥匙串那样加密；能访问你的 macOS 账户或该文件的程序可能读到它。请勿在共用或被他人控制的 Mac 上保存敏感的 Key。"
}

/// Stores API keys in a local, owner-readable file instead of the login
/// keychain. The file is written with POSIX mode 0600. It is not encrypted.
public final class LocalAPIKeyStore: APIKeyStoring {
    public let fileURL: URL
    private let fileManager: FileManager

    public init(fileURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let supportDirectory = fileManager.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            let directory = supportDirectory.appendingPathComponent("SAM Chat", isDirectory: true)
            self.fileURL = directory.appendingPathComponent("api-keys.json")
        }
    }

    public func apiKey(for providerID: String) throws -> String? {
        let raw = try readAll()[providerID]
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed?.isEmpty ?? true) ? nil : trimmed
    }

    public func save(apiKey: String?, for providerID: String) throws {
        var values: [String: String]
        do {
            values = try readAll()
        } catch LocalAPIKeyStoreError.invalidData {
            // Let the user replace a broken file by entering a key again.
            values = [:]
        }

        if let apiKey {
            let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                values.removeValue(forKey: providerID)
            } else {
                values[providerID] = trimmed
            }
        } else {
            values.removeValue(forKey: providerID)
        }

        let directory = fileURL.deletingLastPathComponent()
        do {
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try fileManager.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: directory.path
            )
            let data = try JSONEncoder().encode(values)
            try data.write(to: fileURL, options: .atomic)
            try fileManager.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: fileURL.path
            )
        } catch {
            throw LocalAPIKeyStoreError.cannotWrite(error.localizedDescription)
        }
    }

    private func readAll() throws -> [String: String] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return [:]
        }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw LocalAPIKeyStoreError.cannotRead(error.localizedDescription)
        }
        guard !data.isEmpty else {
            return [:]
        }
        do {
            return try JSONDecoder().decode([String: String].self, from: data)
        } catch {
            throw LocalAPIKeyStoreError.invalidData
        }
    }
}

public protocol APIKeyRiskStoring {
    func hasAcknowledged() -> Bool
    func acknowledge()
}

public final class UserDefaultsAPIKeyRiskStore: APIKeyRiskStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(
        defaults: UserDefaults = .standard,
        key: String = "samchat.apiKeyStorageRiskAcknowledged.v1"
    ) {
        self.defaults = defaults
        self.key = key
    }

    public func hasAcknowledged() -> Bool {
        defaults.bool(forKey: key)
    }

    public func acknowledge() {
        defaults.set(true, forKey: key)
    }
}
