import SAMChatCore
import SwiftUI

private enum PendingHistoryAction: Identifiable {
    case delete(UUID)
    case clearAll

    var id: String {
        switch self {
        case .delete(let id):
            return id.uuidString
        case .clearAll:
            return "clear-all"
        }
    }
}

struct HistoryScreenView: View {
    @ObservedObject var model: ChatViewModel
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var pendingAction: PendingHistoryAction?

    var body: some View {
        VStack(spacing: 0) {
            header
            retentionControl
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(model.sortedConversations) { conversation in
                        HistoryRowView(
                            conversation: conversation,
                            isActive: conversation.id == model.activeConversationID
                        ) {
                            model.openConversation(conversation.id)
                        } onDelete: {
                            pendingAction = .delete(conversation.id)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer
        }
        .alert(item: $pendingAction) { action in
            switch action {
            case .delete(let id):
                return Alert(
                    title: Text("删除这段对话？"),
                    message: Text("删除后无法恢复。"),
                    primaryButton: .destructive(Text("删除")) {
                        model.deleteConversation(id)
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case .clearAll:
                return Alert(
                    title: Text("清空全部聊天记录？"),
                    message: Text("所有对话都会被删除，且无法恢复。自动删除设置仍会保留。"),
                    primaryButton: .destructive(Text("清空")) {
                        model.deleteAllConversations()
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            }
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            PanelCloseButton(action: onClose)

            VStack(alignment: .leading, spacing: 2) {
                Text("聊天记录")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
                Text("\(model.conversations.count) 段对话 · 按最后更新时间排序")
                    .font(.system(size: 10.5))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
            }

            Spacer(minLength: 6)

            GlassIconButton(systemName: "square.and.pencil", title: "新对话") {
                model.newConversation()
            }

            Button("完成") {
                model.closeHistory()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SAMTheme.accentText(colorScheme))

        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var retentionControl: some View {
        HStack(alignment: .center, spacing: 9) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SAMTheme.accentText(colorScheme))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text("自动删除旧对话")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
                Text("按最后更新时间计算")
                    .font(.system(size: 10.5))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
            }

            Spacer(minLength: 6)

            Menu {
                ForEach(HistoryRetention.allCases, id: \.self) { retention in
                    Button {
                        model.setHistoryRetention(retention)
                    } label: {
                        if retention == model.historyRetention {
                            Label(retention.title, systemImage: "checkmark")
                        } else {
                            Text(retention.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(model.historyRetention.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(SAMTheme.fieldFill(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
        )
    }

    private var footer: some View {
        HStack {
            Button {
                pendingAction = .clearAll
            } label: {
                Label("清空全部记录", systemImage: "trash")
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color.red.opacity(colorScheme == .dark ? 0.86 : 0.76))

            Spacer()

            Text("自动删除在启动、打开面板或修改设置时检查")
                .font(.system(size: 9.5))
                .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 18)
        .padding(.top, 9)
        .padding(.bottom, 14)
    }
}

private struct HistoryRowView: View {
    let conversation: Conversation
    let isActive: Bool
    let onOpen: () -> Void
    let onDelete: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(
                                isActive
                                    ? SAMTheme.accent.opacity(0.17)
                                    : SAMTheme.fieldFill(colorScheme)
                            )
                        Image(systemName: isActive ? "checkmark" : "bubble.left")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(
                                isActive
                                    ? SAMTheme.accentText(colorScheme)
                                    : SAMTheme.secondaryText(colorScheme)
                            )
                    }
                    .frame(width: 26, height: 26)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(conversation.title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(SAMTheme.primaryText(colorScheme))
                            .lineLimit(1)

                        Text(preview)
                            .font(.system(size: 10.5))
                            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                            .lineLimit(1)

                        Text("\(conversation.messages.count) 条消息 · \(dateText(conversation.updatedAt))")
                            .font(.system(size: 9.5))
                            .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("删除这段对话")
            .accessibilityLabel("删除对话：\(conversation.title)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    isActive
                        ? SAMTheme.accent.opacity(colorScheme == .dark ? 0.13 : 0.075)
                        : SAMTheme.fieldFill(colorScheme).opacity(0.62)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isActive
                        ? SAMTheme.accent.opacity(0.28)
                        : SAMTheme.fieldStroke(colorScheme),
                    lineWidth: 1
                )
        )
    }

    private var preview: String {
        guard let last = conversation.messages.last(where: {
            !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) else {
            return "还没有消息"
        }
        let compact = last.content
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard compact.count > 46 else { return compact }
        return String(compact.prefix(46)) + "…"
    }

    private func dateText(_ date: Date) -> String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "今天 HH:mm"
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "昨天 HH:mm"
        } else if calendar.component(.year, from: date) == calendar.component(.year, from: Date()) {
            formatter.dateFormat = "M月d日 HH:mm"
        } else {
            formatter.dateFormat = "yyyy年M月d日"
        }
        return formatter.string(from: date)
    }
}
