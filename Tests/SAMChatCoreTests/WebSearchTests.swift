import Foundation
import Testing

@testable import SAMChatCore

@Suite("Web search")
struct WebSearchTests {
    private let rss = """
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0"><channel><title>Bing</title>
    <item>
    <title>Swift &amp; SwiftUI: &lt;b&gt;Guide&lt;/b&gt;</title>
    <link>https://example.com/swift</link>
    <description>&lt;p&gt;Learn &lt;strong&gt;Swift&lt;/strong&gt; &amp;amp; more. &amp;#x4E2D;&amp;#25991;&lt;/p&gt;</description>
    </item>
    <item>
    <title>第二篇 &amp; 新闻</title>
    <link>https://example.cn/news</link>
    <description><![CDATA[<b>中文</b> 摘要]]></description>
    </item>
    <item>
    <title>Unsafe</title>
    <link>javascript:alert(1)</link>
    <description>Ignored</description>
    </item>
    <item>
    <title>Duplicate</title>
    <link>https://example.com/swift</link>
    <description>Ignored duplicate</description>
    </item>
    </channel></rss>
    """

    @Test func parsesBingRSSAndFiltersUnsafeOrDuplicateLinks() throws {
        let results = try BingRSSWebSearchClient.parseRSS(Data(rss.utf8), limit: 5)

        #expect(results.count == 2)
        #expect(results[0].title == "Swift & SwiftUI: Guide")
        #expect(results[0].url == "https://example.com/swift")
        #expect(results[0].snippet == "Learn Swift & more. 中文")
        #expect(results[1].title == "第二篇 & 新闻")
        #expect(results[1].url == "https://example.cn/news")
        #expect(results[1].snippet == "中文 摘要")
    }

    @Test func parserHonorsTheRequestedLimit() throws {
        let results = try BingRSSWebSearchClient.parseRSS(Data(rss.utf8), limit: 1)
        #expect(results.count == 1)
        #expect(results[0].url == "https://example.com/swift")
    }

    @Test func invalidXMLIsReportedAsInvalidResponse() {
        do {
            _ = try BingRSSWebSearchClient.parseRSS(Data("not rss".utf8), limit: 5)
            Issue.record("Expected an invalid response error")
        } catch {
            #expect(error as? WebSearchError == .invalidResponse)
        }
    }

    @Test func blankQueryFailsBeforeMakingANetworkRequest() async {
        let client = BingRSSWebSearchClient(
            endpoint: URL(string: "http://127.0.0.1:1/search")!
        )
        do {
            _ = try await client.search(query: "   \n", limit: 5)
            Issue.record("Expected an empty query error")
        } catch {
            #expect(error as? WebSearchError == .emptyQuery)
        }
    }

    @Test func liveBingSearch() async throws {
        guard ProcessInfo.processInfo.environment["SAMCHAT_LIVE_SEARCH"] == "1" else { return }
        let results = try await BingRSSWebSearchClient().search(
            query: "Swift programming language",
            limit: 3
        )
        #expect(!results.isEmpty)
        #expect(results.count <= 3)
        #expect(results.allSatisfy { $0.title.isEmpty == false && $0.url.hasPrefix("http") })
    }

    @Test func sourcesRoundTripAndLegacyMessagesStillDecode() throws {
        let source = WebSearchSource(
            title: "Example",
            url: "https://example.com/article",
            snippet: "An example search result."
        )
        let message = ChatMessage(role: .assistant, content: "回答", sources: [source])
        let encoded = try JSONEncoder().encode(message)

        let decoded = try JSONDecoder().decode(ChatMessage.self, from: encoded)
        #expect(decoded.sources == [source])

        var legacyObject = try #require(
            try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        )
        legacyObject.removeValue(forKey: "sources")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyObject)
        let legacy = try JSONDecoder().decode(ChatMessage.self, from: legacyData)
        #expect(legacy.sources == nil)
        #expect(legacy.content == "回答")
        #expect(legacy.role == .assistant)
    }
}
