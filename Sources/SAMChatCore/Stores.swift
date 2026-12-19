import Foundation
import Security

public protocol SettingsStoring {
    func load() -> ProviderProfile?
    func save(_ profile: ProviderProfile)
}

public final class UserDefaultsSettingsStore: SettingsStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "samchat.providerProfile.v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> ProviderProfile? {
        guard let data = defaults.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(ProviderProfile.self, from: data)
    }

    public func save(_ profile: ProviderProfile) {
        guard let data = try? JSONEncoder().encode(profile) else {
            return
        }
        defaults.set(data, forKey: key)
    }
}

public protocol APIKeyStoring {
    func apiKey(for providerID: String) throws -> String?
    func save(apiKey: String?, for providerID: String) throws
}

public struct KeychainStoreError: LocalizedError, Equatable {
    public let status: OSStatus

    public init(status: OSStatus) {
        self.status = status
    }

    public var errorDescription: String? {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
        return "无法访问 macOS 钥匙串：\(message)"
    }
}

public final class KeychainAPIKeyStore: APIKeyStoring {
    private let service: String
    private let account: String

    public init(
        service: String = "com.kylinle.samchat",
        account: String = "apiKeys.v1"
    ) {
        self.service = service
        self.account = account
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private func readAll() throws -> [String: String] {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return [:]
        }
        guard status == errSecSuccess else {
            throw KeychainStoreError(status: status)
        }
        guard let data = result as? Data else {
            return [:]
        }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }

    private func writeAll(_ values: [String: String]) throws {
        if values.isEmpty {
            let status = SecItemDelete(baseQuery() as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainStoreError(status: status)
            }
            return
        }

        let data = try JSONEncoder().encode(values)
        let query = baseQuery()
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addition = query
            addition[kSecValueData as String] = data
            addition[kSecAttrLabel as String] = "SAM Chat API Keys"
            let addStatus = SecItemAdd(addition as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainStoreError(status: addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainStoreError(status: updateStatus)
        }
    }

    public func apiKey(for providerID: String) throws -> String? {
        guard let raw = try readAll()[providerID] else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public func save(apiKey: String?, for providerID: String) throws {
        var all = try readAll()
        if let apiKey {
            let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                all.removeValue(forKey: providerID)
            } else {
                all[providerID] = trimmed
            }
        } else {
            all.removeValue(forKey: providerID)
        }
        try writeAll(all)
    }
}
