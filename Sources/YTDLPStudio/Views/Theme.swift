import AppKit
import SwiftUI

public enum AppMotion {
    /// Critically damped Apple spring (damping = 1.0, response = 0.28s)
    public static let snappySpring = Animation.spring(response: 0.28, dampingFraction: 1.0)
    public static let quickFade = Animation.easeOut(duration: 0.15)
}

public enum MagpiePalette {
    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    /// Canvas background (#F6F6F8 light / #111113 dark)
    public static let canvas = dynamic(
        light: NSColor(srgbRed: 0.965, green: 0.965, blue: 0.973, alpha: 1.0),
        dark: NSColor(srgbRed: 0.067, green: 0.067, blue: 0.075, alpha: 1.0)
    )

    /// Elevated surface (#FFFFFF light / #1A1A1E dark)
    public static let surface = dynamic(
        light: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        dark: NSColor(srgbRed: 0.102, green: 0.102, blue: 0.118, alpha: 1.0)
    )

    /// Row hover surface (#F8F8FA light / #202026 dark)
    public static let rowHover = dynamic(
        light: NSColor(srgbRed: 0.973, green: 0.973, blue: 0.982, alpha: 1.0),
        dark: NSColor(srgbRed: 0.125, green: 0.125, blue: 0.149, alpha: 1.0)
    )

    /// Pill / subtle control track (#EFEFF4 light / #25252B dark)
    public static let pill = dynamic(
        light: NSColor(srgbRed: 0.937, green: 0.937, blue: 0.957, alpha: 1.0),
        dark: NSColor(srgbRed: 0.145, green: 0.145, blue: 0.169, alpha: 1.0)
    )

    /// Pill hover (#E4E4EC light / #2F2F37 dark)
    public static let pillHover = dynamic(
        light: NSColor(srgbRed: 0.894, green: 0.894, blue: 0.925, alpha: 1.0),
        dark: NSColor(srgbRed: 0.184, green: 0.184, blue: 0.216, alpha: 1.0)
    )

    /// Hairline border (#E3E3EA light / rgba(255,255,255,0.08) dark)
    public static let hairline = dynamic(
        light: NSColor(srgbRed: 0.890, green: 0.890, blue: 0.918, alpha: 1.0),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.085)
    )

    /// Subtle row divider
    public static let separator = dynamic(
        light: NSColor(srgbRed: 0.922, green: 0.922, blue: 0.945, alpha: 1.0),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.055)
    )

    /// Primary ink (#141417 light / #F4F4F7 dark)
    public static let ink = dynamic(
        light: NSColor(srgbRed: 0.078, green: 0.078, blue: 0.090, alpha: 1.0),
        dark: NSColor(srgbRed: 0.957, green: 0.957, blue: 0.969, alpha: 1.0)
    )

    /// Inverted ink for primary action button
    public static let invertedInk = dynamic(
        light: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        dark: NSColor(srgbRed: 0.078, green: 0.078, blue: 0.090, alpha: 1.0)
    )

    /// Secondary muted text (#686873 light / #9A9AA6 dark)
    public static let muted = dynamic(
        light: NSColor(srgbRed: 0.408, green: 0.408, blue: 0.451, alpha: 1.0),
        dark: NSColor(srgbRed: 0.604, green: 0.604, blue: 0.651, alpha: 1.0)
    )

    /// Faint placeholder / hint text (#9898A3 light / #666672 dark)
    public static let faint = dynamic(
        light: NSColor(srgbRed: 0.596, green: 0.596, blue: 0.639, alpha: 1.0),
        dark: NSColor(srgbRed: 0.400, green: 0.400, blue: 0.447, alpha: 1.0)
    )

    /// Status green
    public static let readyGreen = dynamic(
        light: NSColor(srgbRed: 0.118, green: 0.667, blue: 0.365, alpha: 1.0),
        dark: NSColor(srgbRed: 0.196, green: 0.824, blue: 0.475, alpha: 1.0)
    )
}

/// High-contrast monochrome primary pill button (Magpie signature action button)
public struct MagpiePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(MagpiePalette.invertedInk)
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(
                Capsule(style: .continuous)
                    .fill(MagpiePalette.ink.opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1.0) : 0.18))
            )
            .scaleEffect(!reduceMotion && configuration.isPressed && isEnabled ? 0.97 : 1.0)
            .animation(reduceMotion ? AppMotion.quickFade : AppMotion.snappySpring, value: configuration.isPressed)
    }
}

/// Soft rounded pill button for chips & inline secondary actions
public struct MagpiePillButtonStyle: ButtonStyle {
    @State private var isHovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isEnabled ? MagpiePalette.ink.opacity(0.86) : MagpiePalette.faint)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(
                Capsule(style: .continuous)
                    .fill((isHovering || configuration.isPressed) ? MagpiePalette.pillHover : MagpiePalette.pill)
            )
            .scaleEffect(!reduceMotion && configuration.isPressed && isEnabled ? 0.97 : 1.0)
            .animation(reduceMotion ? AppMotion.quickFade : AppMotion.snappySpring, value: configuration.isPressed)
            .onHover { hovering in
                isHovering = hovering
            }
    }
}

/// Quiet 28×28 icon button that lights up subtly on hover
public struct MagpieIconButton: View {
    public let systemName: String
    public let helpText: String
    public var tint: Color? = nil
    public let action: () -> Void

    @State private var isHovering = false

    public init(systemName: String, helpText: String, tint: Color? = nil, action: @escaping () -> Void) {
        self.systemName = systemName
        self.helpText = helpText
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint ?? (isHovering ? MagpiePalette.ink : MagpiePalette.muted))
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isHovering ? MagpiePalette.pillHover : Color.clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(helpText)
        .onHover { hovering in
            withAnimation(AppMotion.quickFade) {
                isHovering = hovering
            }
        }
    }
}

/// Subtle site tag chip without loud colors
public struct SiteTagView: View {
    public let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(shortName)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(MagpiePalette.muted)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(MagpiePalette.pill)
            )
    }

    private var shortName: String {
        if text.contains("抖音") {
            return "抖音无水印"
        }
        return text
    }
}

/// Custom Magpie pill menu button that preserves capsule background + hover and pops up a native NSMenu
public struct MagpieMenuPill<Item: Hashable>: View {
    public struct Option {
        public let value: Item
        public let title: String
        public init(value: Item, title: String) {
            self.value = value
            self.title = title
        }
    }

    public let icon: String
    public let label: String
    public let selection: Item?
    public let options: [Option]
    public let onSelect: (Item) -> Void

    @State private var isHovering = false

    public init(
        icon: String,
        label: String,
        selection: Item?,
        options: [Option],
        onSelect: @escaping (Item) -> Void
    ) {
        self.icon = icon
        self.label = label
        self.selection = selection
        self.options = options
        self.onSelect = onSelect
    }

    public var body: some View {
        Button {
            presentMenu()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(MagpiePalette.muted)
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(MagpiePalette.ink.opacity(0.86))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(MagpiePalette.faint)
            }
            .padding(.horizontal, 10)
            .frame(height: 25)
            .background(
                Capsule(style: .continuous)
                    .fill(isHovering ? MagpiePalette.pillHover : MagpiePalette.pill)
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AppMotion.quickFade) {
                isHovering = hovering
            }
        }
    }

    private func presentMenu() {
        let menu = NSMenu()
        let opts = options
        let handler = MenuIndexTarget { idx in
            guard idx >= 0 && idx < opts.count else { return }
            onSelect(opts[idx].value)
        }

        for (idx, opt) in opts.enumerated() {
            let item = NSMenuItem(title: opt.title, action: #selector(MenuIndexTarget.pick(_:)), keyEquivalent: "")
            item.target = handler
            item.tag = idx
            if let selection, selection == opt.value {
                item.state = NSControl.StateValue.on
            }
            menu.addItem(item)
        }

        withExtendedLifetime(handler) {
            if let event = NSApp.currentEvent {
                NSMenu.popUpContextMenu(menu, with: event, for: NSApp.keyWindow?.contentView ?? NSView())
            }
        }
    }
}

private final class MenuIndexTarget: NSObject {
    let onPick: (Int) -> Void

    init(onPick: @escaping (Int) -> Void) {
        self.onPick = onPick
    }

    @objc func pick(_ sender: NSMenuItem) {
        onPick(sender.tag)
    }
}

/// Configures the hosting NSWindow for seamless hidden-titlebar Magpie chrome
public struct WindowConfigurator: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
        }
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {}
}
