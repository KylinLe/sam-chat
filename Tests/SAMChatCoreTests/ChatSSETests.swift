import Foundation
import Testing

@testable import SAMChatCore

@Suite("Chat SSE")
struct ChatSSETests {
    @Test func parsesContentDelta() throws {
        let line = #"data: {"choices":[{"delta":{"content":"Hello"}}]}"#
        #expect(try ChatSSEParser.parse(line: line) == .delta("Hello"))
        #expect(
            try ChatSSEParser.parse(line: #"data:{"choices":[{"delta":{"content":"世界"}}]}"#)
                == .delta("世界")
        )
        #expect(try ChatSSEParser.parse(line: "data: [DONE]") == .done)
    }

    @Test func ignoresMetadataAndRoleOnlyChunks() throws {
        #expect(try ChatSSEParser.parse(line: "") == .ignored)
        #expect(try ChatSSEParser.parse(line: ": keep alive") == .ignored)
        #expect(try ChatSSEParser.parse(line: "event: message") == .ignored)
        #expect(
            try ChatSSEParser.parse(line: #"data: {"choices":[{"delta":{"role":"assistant"}}]}"#)
                == .ignored
        )
    }

    @Test func malformedChunkThrowsReadableError() {
        expectThrows(ChatServiceError.malformedResponse) {
            try ChatSSEParser.parse(line: "data: {not json}")
        }
    }

    @Test func decodesNonStreamingResponse() throws {
        let data = Data(#"{"choices":[{"message":{"role":"assistant","content":"完整回复"}}]}"#.utf8)
        #expect(try ChatResponseDecoder.fullContent(from: data) == "完整回复")
    }
}
