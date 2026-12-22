import SwiftUI

public enum AppMotion {
    /// Critically damped Apple spring (damping = 1.0, response = 0.32s)
    public static let snappySpring = Animation.spring(response: 0.32, dampingFraction: 1.0)
    public static let quickFade = Animation.easeOut(duration: 0.16)
}

public struct TactileButtonStyle: ButtonStyle {
    public enum RoleKind {
        case primary
        case secondary
        case subtle
    }

    public var kind: RoleKind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    public init(kind: RoleKind = .secondary) {
        self.kind = kind
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: kind == .primary ? .semibold : .medium))
            .padding(.horizontal, kind == .subtle ? 8 : 13)
            .padding(.vertical, kind == .subtle ? 5 : 7)
            .foregroundStyle(foregroundColor)
            .background(backgroundView(isPressed: configuration.isPressed))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: kind == .primary ? 0 : 1)
            )
            .scaleEffect(!reduceMotion && configuration.isPressed && isEnabled ? 0.97 : 1.0)
            .opacity(isEnabled ? (configuration.isPressed ? 0.9 : 1.0) : 0.45)
            .animation(reduceMotion ? AppMotion.quickFade : AppMotion.snappySpring, value: configuration.isPressed)
    }

    private var foregroundColor: Color {
        switch kind {
        case .primary:
            return .white
        case .secondary:
            return .primary
        case .subtle:
            return .secondary
        }
    }

    @ViewBuilder
    private func backgroundView(isPressed: Bool) -> some View {
        switch kind {
        case .primary:
            Color.accentColor.brightness(isPressed ? -0.05 : 0)
        case .secondary:
            Color(nsColor: .controlBackgroundColor).opacity(isPressed ? 0.75 : 1.0)
        case .subtle:
            Color.primary.opacity(isPressed ? 0.08 : 0.04)
        }
    }

    private var borderColor: Color {
        switch kind {
        case .primary:
            return .clear
        case .secondary:
            return Color.primary.opacity(0.12)
        case .subtle:
            return Color.primary.opacity(0.06)
        }
    }
}

public struct SiteBadgeView: View {
    public let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .foregroundStyle(tintColor)
            .background(tintColor.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }

    private var tintColor: Color {
        if text.contains("抖音") || text.contains("TikTok") {
            return Color(red: 0.90, green: 0.22, blue: 0.36)
        }
        if text.contains("Bilibili") {
            return Color(red: 0.0, green: 0.62, blue: 0.84)
        }
        if text.contains("YouTube") {
            return Color(red: 0.86, green: 0.18, blue: 0.18)
        }
        if text.contains("小红书") {
            return Color(red: 0.88, green: 0.16, blue: 0.24)
        }
        return .accentColor
    }
}
