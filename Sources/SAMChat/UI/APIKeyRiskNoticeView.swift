import SAMChatCore
import SwiftUI

struct APIKeyRiskNoticeView: View {
    let onAcknowledge: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.48 : 0.24))
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.orange)
                    Text("关于 API Key 的存储")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(SAMTheme.primaryText(colorScheme))
                }

                Text("为了不再每次输入钥匙串密码，SAM Chat 会把 API Key 保存在本机文件中，而不是钥匙串里。该文件仅当前用户可读，但内容是明文，没有加密保护。")
                    .font(.system(size: 12))
                    .foregroundStyle(SAMTheme.primaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)

                Text("任何能访问你的 macOS 账户或该文件的程序，都可能读取到 Key。请避免在共用或不受你控制的 Mac 上保存 API Key；如果怀疑泄露，请立即前往服务商控制台撤销并重新生成。")
                    .font(.system(size: 12))
                    .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)

                Text(APIKeyStorageInfo.displayPath)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(SAMTheme.tertiaryText(colorScheme))
                    .textSelection(.enabled)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(SAMTheme.fieldFill(colorScheme))
                    )

                Button("我知道了，继续") {
                    onAcknowledge()
                }
                .buttonStyle(PrimaryActionButtonStyle(colorScheme: colorScheme))
                .padding(.top, 2)
            }
            .padding(18)
            .frame(maxWidth: 316)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 24, y: 10)
            .padding(.horizontal, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous))
        .accessibilityAddTraits(.isModal)
    }
}
