import Foundation
import Testing

@testable import SAMChatCore

@Suite("EndpointBuilder")
struct EndpointBuilderTests {
    @Test func normalizesBaseURLAndKnownSuffixes() throws {
        #expect(
            try EndpointBuilder.chatCompletionsURL(from: "https://api.example.com/v1/").absoluteString
                == "https://api.example.com/v1/chat/completions"
        )
        #expect(
            try EndpointBuilder.chatCompletionsURL(
                from: "https://api.example.com/v1/chat/completions"
            ).absoluteString == "https://api.example.com/v1/chat/completions"
        )
        #expect(
            try EndpointBuilder.modelsURL(from: "https://api.example.com/v1/models").absoluteString
                == "https://api.example.com/v1/models"
        )
    }

    @Test func allowsHTTPOnlyForLoopback() throws {
        #expect(
            try EndpointBuilder.chatCompletionsURL(from: "http://localhost:11434/v1").absoluteString
                == "http://localhost:11434/v1/chat/completions"
        )

        expectThrows(ChatServiceError.insecureBaseURL) {
            try EndpointBuilder.normalizedBaseURL(from: "http://api.example.com/v1")
        }
        expectThrows(ChatServiceError.invalidBaseURL) {
            try EndpointBuilder.normalizedBaseURL(from: "not a url")
        }
    }

    @Test func chatRequestContainsSystemPromptAndSkipsEmptyMessages() throws {
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: "https://api.example.com/v1",
            model: "example-model"
        )
        let messages = [
            ChatMessage(role: .user, content: "你好"),
            ChatMessage(role: .assistant, content: "")
        ]
        let request = try EndpointBuilder.chatRequest(
            profile: profile,
            apiKey: "test-key",
            messages: messages
        )

        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://api.example.com/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")

        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == "example-model")
        #expect(json["stream"] as? Bool == true)

        let wireMessages = try #require(json["messages"] as? [[String: String]])
        #expect(wireMessages.count == 2)
        #expect(wireMessages.first?["role"] == "system")
        #expect(wireMessages.last?["role"] == "user")
        #expect(wireMessages.last?["content"] == "你好")
    }

    @Test func extractsNestedAndPlainErrorMessages() {
        let nested = Data(#"{"error":{"message":"bad key"}}"#.utf8)
        #expect(EndpointBuilder.extractErrorMessage(from: nested) == "bad key")
        #expect(EndpointBuilder.extractErrorMessage(from: Data("upstream failed".utf8)) == "upstream failed")
    }

    @Test func defaultPromptDefinesSAMIdentityAndAppContext() {
        let prompt = SAMChatDefaults.systemPrompt
        #expect(prompt.contains("你是 SAM"))
        #expect(prompt.contains("smarter ai-agent for Mac"))
        #expect(prompt.contains("SAM Chat"))
        #expect(prompt.contains("macOS 菜单栏"))
        #expect(prompt.contains("API Key"))
        #expect(prompt.contains("本机只读上下文"))
    }

    @Test func systemContextIsPlacedAfterBasePrompt() throws {
        let profile = ProviderProfile(
            presetID: "custom",
            baseURL: "https://api.example.com/v1",
            model: "example-model"
        )
        let messages = [
            ChatMessage(role: .user, content: "现在几点？"),
            ChatMessage(role: .system, content: "[本机只读上下文] 当前时间：19:15")
        ]
        let request = try EndpointBuilder.chatRequest(
            profile: profile,
            apiKey: "test-key",
            messages: messages
        )
        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let wireMessages = try #require(json["messages"] as? [[String: String]])
        #expect(wireMessages.count == 3)
        #expect(wireMessages[0]["content"] == SAMChatDefaults.systemPrompt)
        #expect(wireMessages[1]["content"]?.contains("19:15") == true)
        #expect(wireMessages[2]["content"] == "现在几点？")
    }
}
