import Foundation

public enum ChatServiceError: Error, LocalizedError, Equatable, Sendable {
    case invalidBaseURL
    case insecureBaseURL
    case missingAPIKey
    case missingModel
    case http(status: Int, message: String?)
    case invalidResponse
    case malformedResponse
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "Base URL 格式不正确。请填写完整地址，例如 https://api.deepseek.com/v1。"
        case .insecureBaseURL:
            return "为了保护 API Key，只允许使用 HTTPS；本机地址（localhost / 127.0.0.1）可以使用 HTTP。"
        case .missingAPIKey:
            return "还没有填写 API Key。"
        case .missingModel:
            return "请填写模型名称，或先点击「获取模型」选择一个。"
        case .http(let status, let message):
            let summary: String
            switch status {
            case 401:
                summary = "API Key 无效或没有权限（HTTP 401）。"
            case 403:
                summary = "服务商拒绝了这次请求（HTTP 403）。"
            case 404:
                summary = "找不到接口或模型（HTTP 404）。请检查 Base URL 和模型名称。"
            case 429:
                summary = "请求过于频繁或额度不足（HTTP 429）。"
            case 500...599:
                summary = "服务商暂时不可用（HTTP \(status)）。"
            default:
                summary = "请求失败（HTTP \(status)）。"
            }
            guard let message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return summary
            }
            let trimmed = String(message.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
            return "\(summary) \(trimmed)"
        case .invalidResponse:
            return "服务器返回了无法识别的响应。请确认该服务兼容 OpenAI Chat Completions 接口。"
        case .malformedResponse:
            return "服务器返回了不完整的数据。请稍后重试。"
        case .network(let message):
            return message
        }
    }
}

public enum ErrorPresenter {
    public static func message(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription,
           !description.isEmpty {
            return description
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "网络连接中断，请检查网络后重试。"
            case .timedOut:
                return "请求超时了。请检查网络，或稍后再试。"
            case .cannotFindHost, .dnsLookupFailed:
                return "找不到这个服务器。请检查 Base URL。"
            case .cannotConnectToHost:
                return "无法连接到这个服务器。请检查 Base URL 和网络。"
            default:
                return urlError.localizedDescription
            }
        }

        return error.localizedDescription
    }
}
