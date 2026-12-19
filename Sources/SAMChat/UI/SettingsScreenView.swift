import AppKit
import SAMChatCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreenView: View {
    @ObservedObject var model: ChatViewModel
    let onClose: () -> Void
    @State private var isImporting = false
    @Environment(\.colorScheme) private var colorScheme

    private var currentPreset: ProviderPreset? {
        ProviderPreset.preset(id: model.draftProfile.presetID)
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    computerContextField
                    providerField
                    apiKeyField
                    baseURLField
                    modelField
                    messageArea
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 10)
            }
            .scrollIndicators(.visible)

            footer
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.json, .plainText, .data]
        ) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                model.importCredentials(from: url)
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            case .failure:
                break
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 11) {
            PanelCloseButton(action: onClose)

            AppMarkView(size: 32)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(model.isConfigured ? "模型连接" : "连接你的 AI")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))

                Text("SAM 是 smarter ai-agent for Mac 的简写。API Key 保存在本机文件中，请注意下方风险提示。")
                    .font(.system(size: 11))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            if model.isConfigured {
                Button("完成") {
                    model.returnToChat()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SAMTheme.accentText(colorScheme))
                .padding(.top, 2)
                .help("返回聊天，不保存当前修改")
            }

        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    private var providerField: some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldTitle("服务商")

            HStack(spacing: 8) {
                Menu {
                    ForEach(ProviderPreset.all) { preset in
                        Button {
                            model.selectPreset(preset.id)
                        } label: {
                            if preset.id == model.draftProfile.presetID {
                                Label(preset.name, systemImage: "checkmark")
                            } else {
                                Text(preset.name)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "building.2")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                        Text(currentPreset?.name ?? "自定义 / 本地")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    }
                    .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()

                Spacer(minLength: 0)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .samInputBackground(colorScheme: colorScheme)
        }
    }

    private var apiKeyField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                fieldTitle("API Key")
                Spacer()
                if let consoleURL = currentPreset?.consoleURL,
                   let url = URL(string: consoleURL) {
                    Link("获取 API Key ↗", destination: url)
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SAMTheme.accentText(colorScheme))
                }
            }

            HStack(spacing: 8) {
                Group {
                    if model.isAPIKeyVisible {
                        TextField("sk-…", text: $model.draftAPIKey)
                    } else {
                        SecureField("sk-…", text: $model.draftAPIKey)
                    }
                }
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .autocorrectionDisabled(true)

                Button {
                    model.isAPIKeyVisible.toggle()
                } label: {
                    Image(systemName: model.isAPIKeyVisible ? "eye.slash" : "eye")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.isAPIKeyVisible ? "隐藏 API Key" : "显示 API Key")
                .accessibilityLabel(model.isAPIKeyVisible ? "隐藏 API Key" : "显示 API Key")
            }
            .samInputBackground(colorScheme: colorScheme)

            HStack(spacing: 8) {
                Button {
                    isImporting = true
                } label: {
                    Label("导入 .env / JSON…", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(SecondaryActionButtonStyle(colorScheme: colorScheme))

                Text("或直接粘贴到上方")
                    .font(.system(size: 10.5))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                    .lineLimit(1)
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .padding(.top, 1)
                Text(APIKeyStorageInfo.riskSummary)
                    .font(.system(size: 10.5))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.orange.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.orange.opacity(0.22), lineWidth: 1)
            )
        }
    }

    private var baseURLField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                fieldTitle("Base URL")
                Spacer()
                Text("兼容 OpenAI Chat Completions")
                    .font(.system(size: 10.5))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
            }

            TextField("https://api.example.com/v1", text: $model.draftProfile.baseURL)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .autocorrectionDisabled(true)
                .samInputBackground(colorScheme: colorScheme)
        }
    }

    private var modelField: some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldTitle("模型")

            HStack(spacing: 8) {
                TextField("例如 deepseek-chat", text: $model.draftProfile.model)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    .autocorrectionDisabled(true)

                if !model.availableModels.isEmpty {
                    Menu {
                        ForEach(model.availableModels, id: \.self) { identifier in
                            Button(identifier) {
                                model.draftProfile.model = identifier
                            }
                        }
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(SAMTheme.accentText(colorScheme))
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("从已获取的模型中选择")
                }
            }
            .samInputBackground(colorScheme: colorScheme)

            HStack(spacing: 9) {
                Button {
                    model.testConnection()
                } label: {
                    HStack(spacing: 6) {
                        if model.isFetchingModels {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(model.isFetchingModels ? "正在连接…" : "获取可用模型")
                    }
                }
                .buttonStyle(SecondaryActionButtonStyle(colorScheme: colorScheme))
                .disabled(model.isFetchingModels)

                if !model.availableModels.isEmpty {
                    Text("已获取 \(model.availableModels.count) 个模型")
                        .font(.system(size: 10.5))
                        .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                }
            }
        }
    }

    private var computerContextField: some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldTitle("本机上下文")

            HStack(alignment: .center, spacing: 9) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SAMTheme.accentText(colorScheme))
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 3) {
                    Text("允许 SAM 查看本机只读状态")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    Text("发送消息时附带当前时间、macOS 版本、硬件、电源、磁盘余量和前台应用。不读取文件、屏幕或剪贴板。")
                        .font(.system(size: 10.5))
                        .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Toggle("", isOn: $model.draftProfile.includeComputerContext)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityLabel("允许 SAM 查看本机只读状态")
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(SAMTheme.fieldFill(colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
            )
        }
    }

    @ViewBuilder
    private var messageArea: some View {
        if let notice = model.settingsNotice {
            Label(notice, systemImage: "checkmark.circle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                .symbolRenderingMode(.hierarchical)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
        }

        if let error = model.settingsError {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button {
                model.saveSettingsAndContinue()
            } label: {
                Text(model.isConfigured ? "保存并返回聊天" : "保存并开始聊天")
            }
            .buttonStyle(PrimaryActionButtonStyle(colorScheme: colorScheme))
            .disabled(model.isFetchingModels)

            HStack(spacing: 10) {
                if model.isConfigured {
                    Button("返回聊天，不保存修改") {
                        model.returnToChat()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                }

                Spacer(minLength: 0)

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("退出 SAM Chat", systemImage: "power")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                .help("退出 SAM Chat")
                .accessibilityLabel("退出 SAM Chat")
            }

            Text("由 KylinLe 开发")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(
            LinearGradient(
                colors: [Color.clear, SAMTheme.fieldFill(colorScheme).opacity(0.4)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    @ViewBuilder
    private func fieldTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(SAMTheme.secondaryText(colorScheme))
    }
}

private extension View {
    func samInputBackground(colorScheme: ColorScheme, cornerRadius: CGFloat = 12) -> some View {
        self
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(SAMTheme.fieldFill(colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
            )
    }
}
