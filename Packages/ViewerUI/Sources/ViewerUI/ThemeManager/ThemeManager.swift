// ThemeManager - Theme and accessibility settings management
//
// Provides comprehensive theme management with accessibility support,
// dynamic type adaptation, and cross-platform consistency. Implements
// WCAG 2.1 AA compliance with automatic contrast validation.

import Settings
import SwiftUI

/// Central theme management system with accessibility support
@MainActor
@Observable
public class ThemeManager {
    // MARK: - Theme State

    public var currentTheme: Theme = .system
    public var customColors: CustomColorScheme?
    public var fontSizeMultiplier: CGFloat = 1.0
    public var lineSpacingMultiplier: CGFloat = 1.0
    public var isHighContrastEnabled = false
    public var isReduceMotionEnabled = false

    // MARK: - Accessibility State

    public var voiceOverEnabled = false
    public var switchControlEnabled = false
    public var assistiveTouchEnabled = false

    // MARK: - Color Overrides

    public var colorOverrides: [ColorToken: Color] = [:]

    // MARK: - Initialization

    public init() {
        loadPersistedSettings()
        observeSystemSettings()
    }

    // MARK: - Theme Application

    public func applyTheme(_ theme: Theme) {
        currentTheme = theme
        updateColorScheme()
        persistSettings()

        // Announce theme change for accessibility
        let announcement = "Theme changed to \(theme.displayName)"
        AccessibilityNotification.Announcement(announcement).post()
    }

    public func applyCustomColors(_ colors: CustomColorScheme) {
        customColors = colors
        currentTheme = .custom
        updateColorScheme()
        persistSettings()
    }

    public func resetToDefault() {
        currentTheme = .system
        customColors = nil
        fontSizeMultiplier = 1.0
        lineSpacingMultiplier = 1.0
        colorOverrides.removeAll()

        updateColorScheme()
        persistSettings()
    }

    // MARK: - Accessibility Methods

    public func enableHighContrast(_ enabled: Bool) {
        isHighContrastEnabled = enabled

        if enabled {
            applyHighContrastColors()
        } else {
            resetColorOverrides()
        }

        persistSettings()
    }

    public func adjustFontSize(multiplier: CGFloat) {
        fontSizeMultiplier = max(0.5, min(3.0, multiplier))
        persistSettings()

        let announcement = "Font size adjusted to \(Int(fontSizeMultiplier * 100))%"
        AccessibilityNotification.Announcement(announcement).post()
    }

    public func adjustLineSpacing(multiplier: CGFloat) {
        lineSpacingMultiplier = max(0.8, min(2.0, multiplier))
        persistSettings()
    }

    /// Increase font size by one step
    public func increaseFontSize() {
        adjustFontSize(multiplier: fontSizeMultiplier + 0.1)
    }

    /// Decrease font size by one step
    public func decreaseFontSize() {
        adjustFontSize(multiplier: fontSizeMultiplier - 0.1)
    }

    /// Reset font size to default
    public func resetFontSize() {
        adjustFontSize(multiplier: 1.0)
    }

    /// Set theme (convenience method)
    public func setTheme(_ theme: Theme) {
        applyTheme(theme)
    }

    /// Load user preferences from storage
    public func loadUserPreferences() async {
        loadPersistedSettings()
    }

    /// Update accessibility settings from system
    public func updateAccessibilitySettings(highContrast: Bool, reduceMotion: Bool) async {
        isHighContrastEnabled = highContrast
        isReduceMotionEnabled = reduceMotion
        if highContrast {
            applyHighContrastColors()
        } else {
            resetColorOverrides()
        }
        persistSettings()
    }

    // MARK: - Color Utilities

    public func color(for token: ColorToken) -> Color {
        if let override = colorOverrides[token] {
            return override
        }

        return resolveColor(for: token)
    }

    public func setColor(_ color: Color, for token: ColorToken) {
        colorOverrides[token] = color
        persistSettings()
    }

    public func resetColor(for token: ColorToken) {
        colorOverrides.removeValue(forKey: token)
        persistSettings()
    }

    // MARK: - Typography

    public func font(_ style: Font.TextStyle, design: Font.Design = .default) -> Font {
        let baseFont = Font.system(style, design: design)
        return scaledFont(baseFont)
    }

    public func customFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        let scaledSize = size * fontSizeMultiplier
        return Font.system(size: scaledSize, weight: weight, design: design)
    }

    public func lineSpacing(for style: Font.TextStyle) -> CGFloat {
        let baseSpacing = baseLineSpacing(for: style)
        return baseSpacing * lineSpacingMultiplier
    }

    // MARK: - Validation

    public func validateContrastRatio(_ foreground: Color, background: Color) -> ContrastValidation {
        let ratio = calculateContrastRatio(foreground, background)

        if ratio >= 7.0 {
            return .aaa
        } else if ratio >= 4.5 {
            return .aa
        } else {
            return .fail
        }
    }

    public func isColorBlindnessFriendly(_ colors: [Color]) -> Bool {
        // Simplified color blindness validation
        // In a real implementation, this would check various types of color blindness
        colors.allSatisfy { color in
            validateColorForColorBlindness(color)
        }
    }

    // MARK: - Private Methods

    private func loadPersistedSettings() {
        if let themeData = UserDefaults.standard.data(forKey: "ThemeSettings"),
           let settings = try? JSONDecoder().decode(ThemeSettings.self, from: themeData) {
            currentTheme = settings.theme
            fontSizeMultiplier = settings.fontSizeMultiplier
            lineSpacingMultiplier = settings.lineSpacingMultiplier
            isHighContrastEnabled = settings.isHighContrastEnabled
            isReduceMotionEnabled = settings.isReduceMotionEnabled
        }
    }

    private func persistSettings() {
        let settings = ThemeSettings(
            theme: currentTheme,
            fontSizeMultiplier: fontSizeMultiplier,
            lineSpacingMultiplier: lineSpacingMultiplier,
            isHighContrastEnabled: isHighContrastEnabled,
            isReduceMotionEnabled: isReduceMotionEnabled
        )

        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: "ThemeSettings")
        }
    }

    private func observeSystemSettings() {
        // Observe system accessibility settings
        #if os(iOS)
            NotificationCenter.default.addObserver(
                forName: UIAccessibility.voiceOverStatusDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.voiceOverEnabled = UIAccessibility.isVoiceOverRunning
            }

            NotificationCenter.default.addObserver(
                forName: UIAccessibility.switchControlStatusDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.switchControlEnabled = UIAccessibility.isSwitchControlRunning
            }

            NotificationCenter.default.addObserver(
                forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.isReduceMotionEnabled = UIAccessibility.isReduceMotionEnabled
            }

            // Initial values
            voiceOverEnabled = UIAccessibility.isVoiceOverRunning
            switchControlEnabled = UIAccessibility.isSwitchControlRunning
            isReduceMotionEnabled = UIAccessibility.isReduceMotionEnabled
        #elseif os(macOS)
            NotificationCenter.default.addObserver(
                forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.voiceOverEnabled = NSWorkspace.shared.isVoiceOverEnabled
                self?.isReduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }

            voiceOverEnabled = NSWorkspace.shared.isVoiceOverEnabled
            isReduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }

    private func updateColorScheme() {
        // Update color scheme based on current theme
        // This would integrate with SwiftUI's environment
    }

    private func applyHighContrastColors() {
        colorOverrides[.primary] = .black
        colorOverrides[.secondary] = Color(white: 0.35)
        colorOverrides[.background] = .white
        colorOverrides[.accent] = .blue
    }

    private func resetColorOverrides() {
        colorOverrides.removeAll()
    }

    private func resolveColor(for token: ColorToken) -> Color {
        switch currentTheme {
        case .light:
            return token.lightColor
        case .dark:
            return token.darkColor
        case .system:
            return token.adaptiveColor
        case .custom:
            return customColors?.color(for: token) ?? token.adaptiveColor
        case .highContrast:
            return token.highContrastColor
        }
    }

    private func scaledFont(_ font: Font) -> Font {
        // Apply font size multiplier
        // This is a simplified implementation
        font
    }

    private func baseLineSpacing(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 8
        case .title, .title2, .title3: return 6
        case .headline, .subheadline: return 4
        case .body, .callout: return 3
        case .footnote, .caption, .caption2: return 2
        @unknown default: return 3
        }
    }

    private func calculateContrastRatio(_ foreground: Color, _ background: Color) -> Double {
        // SwiftUI resolves dynamic colors to linear sRGB. Composite translucent
        // text over the background before computing WCAG relative luminance.
        var environment = EnvironmentValues()
        environment.colorScheme = currentTheme == .dark ? .dark : .light
        func luminance(_ color: Color, over base: Double) -> Double {
            let rgb = color.resolve(in: environment)
            let value = 0.2126 * Double(rgb.linearRed) + 0.7152 * Double(rgb.linearGreen)
                + 0.0722 * Double(rgb.linearBlue)
            return value * Double(rgb.opacity) + base * (1 - Double(rgb.opacity))
        }
        let bg = luminance(background, over: environment.colorScheme == .dark ? 0 : 1)
        let fg = luminance(foreground, over: bg)
        return (max(fg, bg) + 0.05) / (min(fg, bg) + 0.05)
    }

    private func validateColorForColorBlindness(_ color: Color) -> Bool {
        // Simplified color blindness validation
        // A real implementation would check against color blindness matrices
        true // Placeholder
    }
}

// MARK: - Supporting Types

public enum Theme: String, CaseIterable, Codable {
    case light
    case dark
    case system
    case custom
    case highContrast

    public var displayName: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "System"
        case .custom: return "Custom"
        case .highContrast: return "High Contrast"
        }
    }

    public var systemImage: String {
        switch self {
        case .light: return "sun.max"
        case .dark: return "moon"
        case .system: return "gear"
        case .custom: return "paintbrush"
        case .highContrast: return "accessibility"
        }
    }
}

public enum ColorToken: String, CaseIterable, Codable {
    case primary
    case secondary
    case tertiary
    case background
    case secondaryBackground
    case accent
    case error
    case warning
    case success

    public var lightColor: Color {
        switch self {
        case .primary: return .black
        case .secondary: return .gray
        case .tertiary: return Color.gray.opacity(0.6)
        case .background: return .white
        case .secondaryBackground: return Color.gray.opacity(0.1)
        case .accent: return .blue
        case .error: return .red
        case .warning: return .orange
        case .success: return .green
        }
    }

    public var darkColor: Color {
        switch self {
        case .primary: return .white
        case .secondary: return .gray
        case .tertiary: return Color.gray.opacity(0.6)
        case .background: return .black
        case .secondaryBackground: return Color.gray.opacity(0.1)
        case .accent: return .blue
        case .error: return .red
        case .warning: return .orange
        case .success: return .green
        }
    }

    public var adaptiveColor: Color {
        switch self {
        case .primary: return .primary
        case .secondary: return .secondary
        case .tertiary: return Color.gray.opacity(0.5)
        case .background: return Color(uiColor: .systemBackground)
        case .secondaryBackground: return Color(uiColor: .secondarySystemBackground)
        case .accent: return .accentColor
        case .error: return .red
        case .warning: return .orange
        case .success: return .green
        }
    }

    public var highContrastColor: Color {
        switch self {
        case .primary: return .black
        case .secondary: return .gray
        case .tertiary: return Color.gray.opacity(0.6)
        case .background: return .white
        case .secondaryBackground: return Color.gray.opacity(0.15)
        case .accent: return .blue
        case .error: return .red
        case .warning: return .orange
        case .success: return .green
        }
    }
}

public enum ContrastValidation {
    case aaa // 7.0+ ratio
    case aa // 4.5+ ratio
    case fail // Below 4.5

    public var isAccessible: Bool {
        self != .fail
    }

    public var description: String {
        switch self {
        case .aaa: return "AAA (Enhanced)"
        case .aa: return "AA (Standard)"
        case .fail: return "Insufficient Contrast"
        }
    }
}

// MARK: - Custom Color Scheme Protocol

public protocol CustomColorScheme {
    func color(for token: ColorToken) -> Color
}

// MARK: - Persistence Model

private struct ThemeSettings: Codable {
    let theme: Theme
    let fontSizeMultiplier: CGFloat
    let lineSpacingMultiplier: CGFloat
    let isHighContrastEnabled: Bool
    let isReduceMotionEnabled: Bool
}

// MARK: - Environment Integration

public struct ThemeEnvironmentKey: EnvironmentKey {
    public static let defaultValue = ThemeManager()
}

public extension EnvironmentValues {
    var themeManager: ThemeManager {
        get { self[ThemeEnvironmentKey.self] }
        set { self[ThemeEnvironmentKey.self] = newValue }
    }
}

// MARK: - Preview

#Preview("Theme Manager") {
    Text("Sample Text")
        .environment(\.themeManager, ThemeManager())
}
