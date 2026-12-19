import AppKit
import SAMChatCore
import SwiftUI

struct MessageListView: View {
    @ObservedObject var model: ChatViewModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(model.messages) { message in
                        MessageRowView(
                            message: message,
                            isStreaming: model.streamingMessageID == message.id,
                            isSearching: model.isSearchingWeb && model.streamingMessageID == message.id
                        ) { expanded in
                            guard expanded else { return }
                            DispatchQueue.main.async {
                                scrollToBottom(proxy, animated: true)
                            }
                        }
                        .id(message.id)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .onChange(of: model.messages.count) { _, _ in
                scrollToBottom(proxy, animated: true)
            }
            .onChange(of: model.messages.last?.content) { _, _ in
                scrollToBottom(proxy, animated: false)
            }
            .onChange(of: model.messages.last?.sources?.count) { _, _ in
                scrollToBottom(proxy, animated: false)
            }
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.easeOut(duration: 0.16)) {
                proxy.scrollTo("bottom-anchor", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("bottom-anchor", anchor: .bottom)
        }
    }
}

private struct MessageRowView: View {
    let message: ChatMessage
    let isStreaming: Bool
    let isSearching: Bool
    let onSourcesExpanded: (Bool) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch message.role {
        case .user:
            userRow
        case .assistant:
            assistantRow
        case .system:
            EmptyView()
        }
    }

    private var userRow: some View {
        HStack(alignment: .top, spacing: 0) {
            Spacer(minLength: 46)
            Text(message.content)
                .font(.system(size: 14))
                .foregroundStyle(.white)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(SAMTheme.userBubble)
                )
                .contextMenu {
                    Button("复制") {
                        Pasteboard.copy(message.content)
                    }
                }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var assistantRow: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .fill(SAMTheme.accent.opacity(0.13))
                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SAMTheme.accent)
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                if message.content.isEmpty && isStreaming {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(isSearching ? "正在联网搜索…" : "正在思考…")
                            .font(.system(size: 13))
                            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    }
                    .frame(minHeight: 26)
                } else {
                    MarkdownMessageView(markdown: message.content)
                }

                if isStreaming && !message.content.isEmpty {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(SAMTheme.accent)
                            .frame(width: 5, height: 5)
                        Text("正在生成…")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    }
                } else if !message.content.isEmpty {
                    CopyMessageButton(text: message.content)
                }

                if let sources = message.sources, !sources.isEmpty {
                    WebSearchSourcesView(sources: sources, onExpansionChange: onSourcesExpanded)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct WebSearchSourcesView: View {
    let sources: [WebSearchSource]
    let onExpansionChange: (Bool) -> Void
    @State private var isExpanded = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button {
                isExpanded.toggle()
                onExpansionChange(isExpanded)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text("联网搜索 · \(sources.count) 个来源")
                        .font(.system(size: 10.5, weight: .semibold))
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("联网搜索，\(sources.count) 个来源")
            .accessibilityValue(isExpanded ? "已展开" : "已折叠")

            if isExpanded {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
                        if let destination = URL(string: source.url),
                           let scheme = destination.scheme?.lowercased(),
                           scheme == "http" || scheme == "https" {
                            Link(destination: destination) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                                        .frame(width: 12, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(source.title.isEmpty ? source.url : source.title)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(SAMTheme.accentText(colorScheme))
                                            .lineLimit(1)
                                        Text(destination.host ?? source.url)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 8, weight: .semibold))
                                        .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(source.snippet.isEmpty ? source.url : source.snippet)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SAMTheme.fieldFill(colorScheme).opacity(0.8))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
        }
        .animation(.easeInOut(duration: 0.18), value: isExpanded)
    }
}

struct CopyMessageButton: View {
    let text: String
    @State private var copied = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {
            Pasteboard.copy(text)
            copied = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                copied = false
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(copied ? "已复制" : "复制")
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(SAMTheme.fieldFill(colorScheme))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("复制回复")
        .accessibilityLabel(copied ? "已复制" : "复制回复")
    }
}

enum Pasteboard {
    @MainActor
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

struct MarkdownMessageView: View {
    let markdown: String

    var body: some View {
        let blocks = MarkdownBlockParser.parse(markdown)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .prose(let text):
                    ProseText(text: text)
                case .code(let language, let code):
                    CodeBlockView(language: language, code: code)
                case .table(let headers, let rows, let alignments):
                    MarkdownTableView(headers: headers, rows: rows, alignments: alignments)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ProseText: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let attributed = try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        ) {
            Text(attributed)
                .font(.system(size: 14))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .textSelection(.enabled)
                .lineSpacing(4.5)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .textSelection(.enabled)
                .lineSpacing(4.5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct CodeBlockView: View {
    let language: String
    let code: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "代码" : language)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                Spacer()
                CopyMessageButton(text: code)
            }
            .padding(.horizontal, 11)
            .padding(.top, 8)
            .padding(.bottom, 5)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 11)
                    .padding(.bottom, 11)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(SAMTheme.fieldFill(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
        )
    }
}

private struct MarkdownTableView: View {
    let headers: [String]
    let rows: [[String]]
    let alignments: [MarkdownTableAlignment]
    @Environment(\.colorScheme) private var colorScheme

    private var columnCount: Int {
        headers.count
    }

    private var columnWidth: CGFloat {
        switch columnCount {
        case 0:
            return 0
        case 1:
            return 270
        case 2:
            return 150
        case 3:
            return 104
        default:
            return 92
        }
    }

    var body: some View {
        if columnCount > 0 {
            ScrollView(.horizontal, showsIndicators: true) {
                Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                    GridRow {
                        ForEach(0..<columnCount, id: \.self) { column in
                            tableCell(
                                headers[column],
                                isHeader: true,
                                alignment: alignment(at: column),
                                rowIndex: nil,
                                columnIndex: column
                            )
                        }
                    }

                    ForEach(rows.indices, id: \.self) { row in
                        GridRow {
                            ForEach(0..<columnCount, id: \.self) { column in
                                tableCell(
                                    column < rows[row].count ? rows[row][column] : "",
                                    isHeader: false,
                                    alignment: alignment(at: column),
                                    rowIndex: row,
                                    columnIndex: column
                                )
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
                }
            }
        }
    }

    private func alignment(at column: Int) -> MarkdownTableAlignment {
        column < alignments.count ? alignments[column] : .leading
    }

    private func tableCell(
        _ text: String,
        isHeader: Bool,
        alignment: MarkdownTableAlignment,
        rowIndex: Int?,
        columnIndex: Int
    ) -> some View {
        let textAlignment: TextAlignment
        let frameAlignment: Alignment
        switch alignment {
        case .leading:
            textAlignment = .leading
            frameAlignment = .leading
        case .center:
            textAlignment = .center
            frameAlignment = .center
        case .trailing:
            textAlignment = .trailing
            frameAlignment = .trailing
        }

        let isAlternate = rowIndex.map { $0 % 2 == 1 } ?? false
        let fill: Color
        if isHeader {
            fill = SAMTheme.accent.opacity(0.14)
        } else if isAlternate {
            fill = SAMTheme.fieldFill(colorScheme).opacity(0.55)
        } else {
            fill = SAMTheme.fieldFill(colorScheme)
        }

        let attributed = (try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        )) ?? AttributedString(text)

        return Text(attributed)
            .font(.system(size: 11.5, weight: isHeader ? .semibold : .regular))
            .foregroundStyle(SAMTheme.primaryText(colorScheme))
            .multilineTextAlignment(textAlignment)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: max(columnWidth - 16, 1), alignment: frameAlignment)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(width: columnWidth)
            .background(fill)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(SAMTheme.divider(colorScheme))
                    .frame(height: 1)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .trailing) {
                if columnIndex < columnCount - 1 {
                    Rectangle()
                        .fill(SAMTheme.divider(colorScheme))
                        .frame(width: 1)
                        .allowsHitTesting(false)
                }
            }
    }
}
