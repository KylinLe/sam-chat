import AppKit
import SAMChatCore
import SwiftUI

struct ChatScreenView: View {
    @ObservedObject var model: ChatViewModel
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            ChatHeaderView(model: model, onClose: onClose)
                .padding(.horizontal, 16)
                .padding(.top, 13)
                .padding(.bottom, 10)

            Rectangle()
                .fill(SAMTheme.divider(colorScheme))
                .frame(height: 1)
                .padding(.horizontal, 16)

            if model.messages.isEmpty {
                WelcomeView()
            } else {
                MessageListView(model: model)
            }

            if let error = model.errorMessage {
                ErrorBannerView(model: model, message: error)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            ComposerView(model: model)
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 12)
        }
        .animation(.easeInOut(duration: 0.18), value: model.errorMessage != nil)
    }
}

private struct ChatHeaderView: View {
    @ObservedObject var model: ChatViewModel
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            PanelCloseButton(action: onClose)

            HStack(spacing: 5) {
                Circle()
                    .fill(model.isConfigured ? Color.green.opacity(0.85) : Color.orange)
                    .frame(width: 6, height: 6)
                Text("SAM Chat")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
            }
            .fixedSize()
            .help(model.isConfigured ? "当前模型：\(model.activeProfile.model)" : "尚未连接模型")

            Spacer(minLength: 2)

            WebSearchToggleButton(model: model)

            GlassEffectContainer(spacing: 5) {
                HStack(spacing: 5) {
                    GlassIconButton(
                        systemName: "square.and.pencil",
                        title: "新对话（⌘N）",
                        isEnabled: !model.messages.isEmpty || model.isStreaming
                    ) {
                        model.newConversation()
                    }
                    .keyboardShortcut("n", modifiers: .command)

                    GlassIconButton(systemName: "clock.arrow.circlepath", title: "聊天记录（⌘Y）") {
                        model.openHistory()
                    }
                    .keyboardShortcut("y", modifiers: .command)

                    GlassIconButton(systemName: "gearshape", title: "设置（⌘,）") {
                        model.openSettings()
                    }
                    .keyboardShortcut(",", modifiers: .command)
                }
            }

        }
    }
}

private struct WebSearchToggleButton: View {
    @ObservedObject var model: ChatViewModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {
            model.setWebSearchEnabled(!model.isWebSearchEnabled)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .semibold))
                Text("联网搜索")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(
                model.isWebSearchEnabled
                    ? SAMTheme.accentText(colorScheme)
                    : SAMTheme.secondaryText(colorScheme)
            )
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(
                Capsule()
                    .fill(
                        model.isWebSearchEnabled
                            ? SAMTheme.accent.opacity(0.15)
                            : SAMTheme.fieldFill(colorScheme)
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        model.isWebSearchEnabled
                            ? SAMTheme.accent.opacity(0.32)
                            : SAMTheme.fieldStroke(colorScheme),
                        lineWidth: 1
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(
            model.isWebSearchEnabled
                ? "联网搜索已开启，点击关闭（查询会发送给 Bing）"
                : "开启联网搜索（查询会发送给 Bing）"
        )
        .accessibilityLabel("联网搜索")
        .accessibilityValue(model.isWebSearchEnabled ? "已开启" : "已关闭")
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct AppMarkView: View {
    var size: CGFloat = 32

    var body: some View {
        Group {
            if let icon = NSImage(named: "AppIcon") {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                        .fill(SAMTheme.accentGradient)
                    Image(systemName: "sparkle")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .shadow(color: SAMTheme.accent.opacity(0.18), radius: 6, y: 2)
        .accessibilityHidden(true)
    }
}

private struct WelcomeView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 18)

            ZStack {
                Circle()
                    .fill(SAMTheme.accent.opacity(0.12))
                    .frame(width: 64, height: 64)
                Circle()
                    .fill(SAMTheme.accent.opacity(0.10))
                    .frame(width: 44, height: 44)
                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(SAMTheme.accentGradient)
            }
            .accessibilityHidden(true)

            Text("今天想聊点什么？")
                .font(.system(size: 21, weight: .semibold, design: .rounded))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .padding(.top, 14)

            Text("我是 SAM，就住在你的菜单栏里。")
                .font(.system(size: 12))
                .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                .padding(.top, 5)

            Text("⌥Space 随时呼出")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                .padding(.top, 4)

            Spacer(minLength: 14)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ErrorBannerView: View {
    @ObservedObject var model: ChatViewModel
    let message: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            Spacer(minLength: 4)

            if model.canRetry {
                Button("重试") {
                    model.retryLastResponse()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SAMTheme.accentText(colorScheme))
            }

            Button {
                model.dismissError()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .help("关闭提示")
            .accessibilityLabel("关闭错误提示")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.orange.opacity(0.13))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.24), lineWidth: 1)
        )
    }
}

private struct ComposerView: View {
    @ObservedObject var model: ChatViewModel
    @FocusState private var isFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .bottom, spacing: 7) {
            TextField(
                "",
                text: $model.draft,
                prompt: Text("给 SAM 发消息…")
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme)),
                axis: .vertical
            )
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .lineLimit(1...5)
                .focused($isFocused)
                .onKeyPress(.return, phases: .down) { press in
                    // Enter belongs to the input method while marked text
                    // (for example unfinished Chinese pinyin) exists. Let the
                    // text field commit that text instead of sending a message.
                    guard !isComposingText else {
                        return .ignored
                    }
                    guard !press.modifiers.contains(.shift) else {
                        return .ignored
                    }
                    model.sendMessage()
                    return .handled
                }
                .padding(.leading, 7)
                .padding(.vertical, 8)
                .frame(minHeight: 34)

            if model.isStreaming {
                Button {
                    model.stopStreaming()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(SAMTheme.primaryText(colorScheme))
                        .frame(width: 33, height: 33)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("停止生成")
                .accessibilityLabel("停止生成")
                .glassEffect(.regular, in: Circle())
            } else {
                Button {
                    model.sendMessage()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 33, height: 33)
                        .background(Circle().fill(SAMTheme.userBubble))
                        .opacity(model.canSend ? 1 : 0.35)
                }
                .buttonStyle(.plain)
                .disabled(!model.canSend)
                .help("发送")
                .accessibilityLabel("发送")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .onAppear {
            focusSoon()
        }
        .onChange(of: model.focusRequestID) { _, _ in
            isFocused = true
        }
    }

    private func focusSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            isFocused = true
        }
    }

    private var isComposingText: Bool {
        guard let inputClient = NSApp.keyWindow?.firstResponder as? any NSTextInputClient else {
            return false
        }
        return inputClient.hasMarkedText()
    }
}
