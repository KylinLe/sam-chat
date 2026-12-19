import Foundation
import Testing

@testable import SAMChatCore

@Suite("Local API key store")
struct LocalAPIKeyStoreTests {
    @Test func storesKeysInAnOwnerOnlyFile() throws {
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".cache", isDirectory: true)
            .appendingPathComponent("test-data", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let fileURL = directory.appendingPathComponent("api-keys.json")
        let store = LocalAPIKeyStore(fileURL: fileURL)

        try store.save(apiKey: "  sk-test-key  ", for: "deepseek")
        #expect(try store.apiKey(for: "deepseek") == "sk-test-key")

        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let permissions = (attributes[.posixPermissions] as? NSNumber)?.intValue
        #expect(permissions == 0o600)

        let raw = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(raw.contains("sk-test-key"))

        try store.save(apiKey: "other-key", for: "openai")
        try store.save(apiKey: nil, for: "deepseek")
        #expect(try store.apiKey(for: "deepseek") == nil)
        #expect(try store.apiKey(for: "openai") == "other-key")
    }

    @Test func reportsBrokenJSON() throws {
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".cache", isDirectory: true)
            .appendingPathComponent("test-data", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("api-keys.json")
        try Data("not json".utf8).write(to: fileURL)

        let store = LocalAPIKeyStore(fileURL: fileURL)
        expectThrows(LocalAPIKeyStoreError.invalidData) {
            try store.apiKey(for: "deepseek")
        }
    }
}
