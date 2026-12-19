import Foundation
import Testing

@testable import SAMChatCore

@Suite("Local computer context")
struct LocalContextTests {
    @Test @MainActor func snapshotContainsClockAndSafeSystemInformation() throws {
        let context = try #require(MacLocalContextProvider().contextText())
        #expect(context.contains("[本机只读上下文]"))
        #expect(context.contains("当前时间："))
        #expect(context.contains("操作系统：macOS"))
        #expect(context.contains("内存："))
        #expect(context.contains("未读取文件、屏幕、剪贴板"))
    }

    @Test func legacyProfileDefaultsToSharingReadOnlyContext() throws {
        let json = #"{"presetID":"deepseek","baseURL":"https://api.deepseek.com/v1","model":"deepseek-chat"}"#
        let profile = try JSONDecoder().decode(ProviderProfile.self, from: Data(json.utf8))
        #expect(profile.includeComputerContext)
    }
}
