import SAMChatCore
import SwiftUI

struct RootView: View {
    @ObservedObject var model: ChatViewModel
    var onClose: () -> Void = {}
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch model.screen {
            case .chat:
                ChatScreenView(model: model, onClose: onClose)
            case .settings:
                SettingsScreenView(model: model, onClose: onClose)
            case .history:
                HistoryScreenView(model: model, onClose: onClose)
            }
        }
        .frame(width: SAMChatDefaults.panelWidth, height: SAMChatDefaults.panelHeight)
        .modifier(
            PanelSurfaceModifier(
                reduceTransparency: reduceTransparency,
                colorScheme: colorScheme
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.25 : 0.60),
                            Color.white.opacity(colorScheme == .dark ? 0.06 : 0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .overlay {
            if model.isShowingAPIKeyRiskNotice {
                APIKeyRiskNoticeView {
                    model.acknowledgeAPIKeyRiskNotice()
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: model.isShowingAPIKeyRiskNotice)
        .background(Color.clear)
    }
}

private struct PanelSurfaceModifier: ViewModifier {
    let reduceTransparency: Bool
    let colorScheme: ColorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(
                    RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous)
                        .fill(Color(nsColor: .windowBackgroundColor))
                )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color.black.opacity(0.24)
                                : Color.white.opacity(0.42)
                        )
                )
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: SAMTheme.panelRadius, style: .continuous)
                )
        }
    }
}
