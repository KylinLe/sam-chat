import Foundation

public struct WebSearchSource: Codable, Hashable, Identifiable, Sendable {
    public let title: String
    public let url: String
    public let snippet: String

    public var id: String { url }

    public init(title: String, url: String, snippet: String) {
        self.title = title
        self.url = url
        self.snippet = snippet
    }
}

public enum WebSearchError: Error, LocalizedError, Equatable, Sendable {
    case emptyQuery
    case noResults
    case httpStatus(Int)
    case invalidResponse
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .emptyQuery:
            return "没有可用于联网搜索的内容。"
        case .noResults:
            return "联网搜索没有找到相关结果。可以换个说法，或关闭联网搜索后再发送。"
        case .httpStatus(let status):
            return "联网搜索服务返回 HTTP \(status)。请稍后再试，或关闭联网搜索后再发送。"
        case .invalidResponse:
            return "联网搜索返回了无法识别的内容。请稍后再试，或关闭联网搜索后再发送。"
        case .network(let message):
            return message.isEmpty
                ? "联网搜索请求失败，请检查网络后重试。"
                : "联网搜索请求失败：\(message)"
        }
    }
}

public protocol WebSearchProviding {
    func search(query: String, limit: Int) async throws -> [WebSearchSource]
}

public protocol WebSearchPreferencesStoring {
    func loadEnabled() -> Bool
    func saveEnabled(_ enabled: Bool)
}

public final class UserDefaultsWebSearchPreferencesStore: WebSearchPreferencesStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(
        defaults: UserDefaults = .standard,
        key: String = "samchat.webSearchEnabled.v1"
    ) {
        self.defaults = defaults
        self.key = key
    }

    public func loadEnabled() -> Bool {
        defaults.bool(forKey: key)
    }

    public func saveEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: key)
    }
}

/// Uses Bing's keyless RSS search endpoint. The RSS response is a small,
/// structured XML document containing each result's title, URL and snippet.
public final class BingRSSWebSearchClient: WebSearchProviding {
    public static let defaultEndpoint = URL(string: "https://www.bing.com/search")!

    private let session: URLSession
    private let endpoint: URL
    private let userAgent: String

    public init(
        session: URLSession = .shared,
        endpoint: URL = BingRSSWebSearchClient.defaultEndpoint,
        userAgent: String = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
    ) {
        self.session = session
        self.endpoint = endpoint
        self.userAgent = userAgent
    }

    public func search(query: String, limit: Int = 5) async throws -> [WebSearchSource] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw WebSearchError.emptyQuery
        }
        let resultLimit = min(max(limit, 1), 10)

        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw WebSearchError.invalidResponse
        }
        var queryItems = components.queryItems ?? []
        queryItems.removeAll { ["q", "format", "count"].contains($0.name) }
        queryItems.append(URLQueryItem(name: "q", value: String(trimmed.prefix(400))))
        queryItems.append(URLQueryItem(name: "format", value: "rss"))
        queryItems.append(URLQueryItem(name: "count", value: String(resultLimit)))
        components.queryItems = queryItems
        guard let url = components.url else {
            throw WebSearchError.invalidResponse
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("application/rss+xml, application/xml;q=0.9, text/xml;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw WebSearchError.network(error.localizedDescription)
        } catch {
            throw WebSearchError.network(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw WebSearchError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw WebSearchError.httpStatus(httpResponse.statusCode)
        }

        return try Self.parseRSS(data, limit: resultLimit)
    }

    static func parseRSS(_ data: Data, limit: Int) throws -> [WebSearchSource] {
        let delegate = BingRSSParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            throw WebSearchError.invalidResponse
        }

        let results = delegate.items.compactMap { item -> WebSearchSource? in
            let title = WebSearchText.clean(item.title)
            let url = item.link.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !url.isEmpty,
                  let parsedURL = URL(string: url),
                  let scheme = parsedURL.scheme?.lowercased(),
                  scheme == "http" || scheme == "https"
            else {
                return nil
            }

            let fallbackTitle = parsedURL.host ?? url
            let resolvedTitle = title.isEmpty ? fallbackTitle : title
            let snippet = WebSearchText.clean(item.description)
            return WebSearchSource(
                title: String(resolvedTitle.prefix(180)),
                url: url,
                snippet: String(snippet.prefix(360))
            )
        }

        var seen = Set<String>()
        let unique = results.filter { seen.insert($0.url).inserted }
        let limited = Array(unique.prefix(limit))
        guard !limited.isEmpty else {
            throw WebSearchError.noResults
        }
        return limited
    }
}

private final class BingRSSParser: NSObject, XMLParserDelegate {
    struct Item {
        var title = ""
        var link = ""
        var description = ""
    }

    private(set) var items: [Item] = []
    private var currentItem: Item?
    private var currentField: String?

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let name = Self.localName(elementName)
        if name == "item" {
            currentItem = Item()
        } else if currentItem != nil, ["title", "link", "description"].contains(name) {
            currentField = name
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        append(string)
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let string = String(data: CDATABlock, encoding: .utf8) {
            append(string)
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = Self.localName(elementName)
        if name == "item" {
            if let currentItem {
                items.append(currentItem)
            }
            currentItem = nil
            currentField = nil
        } else if currentItem != nil {
            currentField = nil
        }
    }

    private func append(_ string: String) {
        guard var currentItem, let currentField else { return }
        switch currentField {
        case "title":
            currentItem.title += string
        case "link":
            currentItem.link += string
        case "description":
            currentItem.description += string
        default:
            break
        }
        self.currentItem = currentItem
    }

    private static func localName(_ name: String) -> String {
        (name.split(separator: ":").last.map(String.init) ?? name).lowercased()
    }
}

private enum WebSearchText {
    static func clean(_ text: String) -> String {
        var result = text.replacingOccurrences(
            of: "<[^>]+>",
            with: " ",
            options: [.regularExpression, .caseInsensitive]
        )
        result = decodeEntities(result)
        result = result.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeEntities(_ text: String) -> String {
        var result = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")

        guard let expression = try? NSRegularExpression(
            pattern: "&#(?:x([0-9A-Fa-f]+)|([0-9]+));"
        ) else {
            return result
        }
        let matches = expression.matches(
            in: result,
            range: NSRange(result.startIndex..<result.endIndex, in: result)
        )
        for match in matches.reversed() {
            guard let matchRange = Range(match.range, in: result) else { continue }
            let hexText = match.range(at: 1).location == NSNotFound
                ? nil
                : (result as NSString).substring(with: match.range(at: 1))
            let decimalText = match.range(at: 2).location == NSNotFound
                ? nil
                : (result as NSString).substring(with: match.range(at: 2))
            let scalarValue = hexText.flatMap { UInt32($0, radix: 16) }
                ?? decimalText.flatMap { UInt32($0, radix: 10) }
            guard let scalarValue, let scalar = UnicodeScalar(scalarValue) else { continue }
            result.replaceSubrange(matchRange, with: String(scalar))
        }
        return result
    }
}
