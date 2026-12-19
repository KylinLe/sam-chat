import Foundation
import Testing

@testable import SAMChatCore

@Suite("Keychain store")
struct KeychainStoreTests {
    @Test func roundTripsAnIsolatedTestItem() throws {
        guard ProcessInfo.processInfo.environment["SAMCHAT_KEYCHAIN_TEST"] == "1" else {
            return
        }

        let service = "com.kylinle.samchat.tests.\(UUID().uuidString)"
        let store = KeychainAPIKeyStore(service: service, account: "live-test")
        defer {
            try? store.save(apiKey: nil, for: "deepseek")
            try? store.save(apiKey: nil, for: "openai")
        }

        try store.save(apiKey: " test-secret ", for: "deepseek")
        try store.save(apiKey: "other-secret", for: "openai")
        #expect(try store.apiKey(for: "deepseek") == "test-secret")
        #expect(try store.apiKey(for: "openai") == "other-secret")

        try store.save(apiKey: nil, for: "deepseek")
        #expect(try store.apiKey(for: "deepseek") == nil)
        #expect(try store.apiKey(for: "openai") == "other-secret")
    }
}
