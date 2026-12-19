import SwiftUI

enum SAMTheme {
    static let accent = Color(red: 0.30, green: 0.45, blue: 0.99)
    static let accentSecondary = Color(red: 0.52, green: 0.36, blue: 0.96)
    static let accentWarm = Color(red: 0.27, green: 0.70, blue: 1.0)

    static let accentGradient = LinearGradient(
        colors: [accentWarm, accent, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let userBubble = LinearGradient(
        colors: [
            Color(red: 0.29, green: 0.46, blue: 0.99),
            Color(red: 0.45, green: 0.37, blue: 0.96)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let panelRadius: CGFloat = 30

    static func primaryText(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white
            : Color(red: 0.035, green: 0.05, blue: 0.09)
    }

    static func secondaryText(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.82)
            : Color(red: 0.20, green: 0.23, blue: 0.31)
    }

    static func tertiaryText(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.60)
            : Color(red: 0.31, green: 0.34, blue: 0.43)
    }

    static func fieldFill(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.07)
    }

    static func fieldStroke(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.14)
            : Color.black.opacity(0.11)
    }

    static func divider(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.13)
            : Color.black.opacity(0.11)
    }

    static func accentText(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.58, green: 0.72, blue: 1.0)
            : Color(red: 0.16, green: 0.28, blue: 0.82)
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    let colorScheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                Capsule(style: .continuous)
                    .fill(SAMTheme.userBubble)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: SAMTheme.accent.opacity(0.25), radius: 8, y: 3)
            .opacity(!isEnabled ? 0.45 : (configuration.isPressed ? 0.82 : 1))
            .contentShape(Capsule(style: .continuous))
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    let colorScheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SAMTheme.primaryText(colorScheme))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(SAMTheme.fieldFill(colorScheme))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
            )
            .opacity(!isEnabled ? 0.45 : (configuration.isPressed ? 0.72 : 1))
            .contentShape(Capsule(style: .continuous))
    }
}

struct GlassIconButton: View {
    let systemName: String
    let title: String
    var isEnabled: Bool = true
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SAMTheme.primaryText(colorScheme))
                .frame(width: 30, height: 30)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .help(title)
        .accessibilityLabel(title)
        .glassEffect(.regular, in: Circle())
    }
}

struct PanelCloseButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(SAMTheme.secondaryText(colorScheme))
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(SAMTheme.fieldFill(colorScheme).opacity(0.8))
                )
                .overlay(
                    Circle()
                        .strokeBorder(SAMTheme.fieldStroke(colorScheme), lineWidth: 1)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("关闭窗口（Esc）")
        .accessibilityLabel("关闭窗口")
    }
}

struct ToolbarGlassButton: View {
    let systemName: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
        }
        .buttonStyle(.glass)
        .controlSize(.small)
        .help(title)
        .accessibilityLabel(title)
    }
}
