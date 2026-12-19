import Foundation

public struct ImportedCredentials: Equatable, Sendable {
    public var apiKey: String
    public var sourceKey: String?
    public var providerID: String?
    public var baseURL: String?
    public var model: String?

    public init(
        apiKey: String,
        sourceKey: String? = nil,
        providerID: String? = nil,
        baseURL: String? = nil,
        model: String? = nil
    ) {
        self.apiKey = apiKey
        self.sourceKey = sourceKey
        self.providerID = providerID
        self.baseURL = baseURL
        self.model = model
    }
}

public enum CredentialImportError: Error, LocalizedError, Equatable {
    case emptyFile
    case invalidJSON
    case noAPIKey
    case unreadableFile

    public var errorDescription: String? {
        switch self {
        case .emptyFile:
            return "这个文件是空的。"
        case .invalidJSON:
            return "JSON 文件格式不正确，无法读取。"
        case .noAPIKey:
            return "文件里没有找到 API Key。请使用 API_KEY、OPENAI_API_KEY 或 apiKey 这类字段。"
        case .unreadableFile:
            return "无法读取这个文件，请确认它是 UTF-8 文本。"
        }
    }
}

public enum CredentialImporter {
    public static func parse(text: String, fileName: String) throws -> ImportedCredentials {
        let cleaned = text.replacingOccurrences(of: "\u{FEFF}", with: "")
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CredentialImportError.emptyFile
        }

        let isJSON = fileName.lowercased().hasSuffix(".json") || trimmed.hasPrefix("{")
        if isJSON {
            return try parseJSON(cleaned)
        }
        return try parseEnvironmentFile(cleaned)
    }

    private static func parseJSON(_ text: String) throws -> ImportedCredentials {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any]
        else {
            throw CredentialImportError.invalidJSON
        }

        func stringValue(for names: [String]) -> (key: String, value: String)? {
            let lowered = Set(names.map { $0.lowercased() })
            for (key, value) in dictionary.sorted(by: { $0.key < $1.key }) {
                guard lowered.contains(key.lowercased()), let string = value as? String else {
                    continue
                }
                let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    return (key, trimmed)
                }
            }
            return nil
        }

        func fallbackValue(suffixes: [String]) -> (key: String, value: String)? {
            for (key, value) in dictionary.sorted(by: { $0.key < $1.key }) {
                let upper = key.uppercased()
                guard suffixes.contains(where: { upper.hasSuffix($0) }),
                      let string = value as? String
                else {
                    continue
                }
                let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    return (key, trimmed)
                }
            }
            return nil
        }

        let directKey = stringValue(for: ["apiKey", "api_key", "api-key", "key", "token"])
        let envKey = fallbackValue(suffixes: ["_API_KEY", "_APIKEY"])
        guard let selectedKey = directKey ?? envKey else {
            throw CredentialImportError.noAPIKey
        }

        let providerValue = stringValue(for: ["provider", "providerID", "provider_id", "preset", "presetID"])?.value
        var providerID: String?
        if let providerValue {
            let candidate = providerValue.lowercased()
            providerID = ProviderPreset.preset(id: candidate)?.id
        }
        if providerID == nil {
            providerID = ProviderPreset.preset(forEnvironmentKey: selectedKey.key)?.id
        }

        let baseURL = stringValue(for: ["baseURL", "base_url", "baseUrl", "api_base", "endpoint"])?.value
            ?? fallbackValue(suffixes: ["_BASE_URL", "_API_BASE", "_ENDPOINT"])?.value
        let model = stringValue(for: ["model", "defaultModel", "default_model"])?.value
            ?? fallbackValue(suffixes: ["_MODEL"])?.value

        return ImportedCredentials(
            apiKey: selectedKey.value,
            sourceKey: selectedKey.key,
            providerID: providerID,
            baseURL: baseURL,
            model: model
        )
    }

    private static func parseEnvironmentFile(_ text: String) throws -> ImportedCredentials {
        var entries: [(key: String, value: String)] = []
        for rawLine in text.components(separatedBy: .newlines) {
            var line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            if line.hasPrefix("export ") {
                line = String(line.dropFirst("export ".count)).trimmingCharacters(in: .whitespaces)
            }
            guard let equals = line.firstIndex(of: "=") else {
                continue
            }
            let key = String(line[..<equals]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty,
                  key.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" })
            else {
                continue
            }
            let rawValue = String(line[line.index(after: equals)...])
            entries.append((key, parseValue(rawValue)))
        }

        guard let chosen = selectAPIKey(from: entries) else {
            throw CredentialImportError.noAPIKey
        }

        var prefix: String?
        let upper = chosen.key.uppercased()
        if upper.hasSuffix("_API_KEY") {
            prefix = String(upper.dropLast("_API_KEY".count))
        } else if upper.hasSuffix("_APIKEY") {
            prefix = String(upper.dropLast("_APIKEY".count))
        }

        func lookup(_ names: [String]) -> String? {
            for name in names {
                if let entry = entries.first(where: { $0.key.uppercased() == name }),
                   !entry.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            return nil
        }

        var baseURL: String?
        var model: String?
        if let prefix {
            baseURL = lookup(["\(prefix)_BASE_URL", "\(prefix)_API_BASE", "\(prefix)_ENDPOINT"])
            model = lookup(["\(prefix)_MODEL", "\(prefix)_DEFAULT_MODEL"])
        }
        if baseURL == nil {
            baseURL = lookup(["BASE_URL", "API_BASE_URL", "API_BASE", "ENDPOINT", "OPENAI_BASE_URL"])
        }
        if model == nil {
            model = lookup(["MODEL", "DEFAULT_MODEL", "OPENAI_MODEL"])
        }

        return ImportedCredentials(
            apiKey: chosen.value,
            sourceKey: chosen.key,
            providerID: ProviderPreset.preset(forEnvironmentKey: chosen.key)?.id,
            baseURL: baseURL,
            model: model
        )
    }

    private static func selectAPIKey(from entries: [(key: String, value: String)]) -> (key: String, value: String)? {
        let preferred = [
            "SAM_API_KEY",
            "DEEPSEEK_API_KEY",
            "MOONSHOT_API_KEY",
            "KIMI_API_KEY",
            "DASHSCOPE_API_KEY",
            "QWEN_API_KEY",
            "OPENAI_API_KEY"
        ]
        for name in preferred {
            if let match = entries.first(where: {
                $0.key.uppercased() == name
                    && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }) {
                return match
            }
        }
        for entry in entries {
            let key = entry.key.uppercased()
            let value = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            if key == "API_KEY" || key == "APIKEY" || key.hasSuffix("_API_KEY") || key.hasSuffix("_APIKEY") {
                return entry
            }
        }
        return nil
    }

    private static func parseValue(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first, first == "\"" || first == "'" else {
            if let hash = trimmed.firstIndex(of: "#") {
                let before = trimmed[..<hash]
                if before.last?.isWhitespace == true {
                    return String(before).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            return trimmed
        }

        let quote = first
        var result = ""
        var escaped = false
        for character in trimmed.dropFirst() {
            if escaped {
                switch character {
                case "n":
                    result.append("\n")
                case "r":
                    result.append("\r")
                case "t":
                    result.append("\t")
                default:
                    result.append(character)
                }
                escaped = false
            } else if character == "\\" && quote == "\"" {
                escaped = true
            } else if character == quote {
                break
            } else {
                result.append(character)
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
