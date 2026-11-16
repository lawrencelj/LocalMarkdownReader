// SyntaxHighlighter - Regex-based syntax highlighting engine
//
// Applies programming language syntax rules to produce highlighted attributed strings
// with configurable color themes.

import Foundation

#if canImport(AppKit)
import AppKit
public typealias SyntaxColor = NSColor
public typealias SyntaxFont = NSFont
#else
import UIKit
public typealias SyntaxColor = UIColor
public typealias SyntaxFont = UIFont
#endif

/// Syntax highlighting engine that applies language-specific rules to source code
@MainActor
public class SyntaxHighlighter: Sendable {
    public static let shared = SyntaxHighlighter()

    private init() {}

    /// Apply syntax highlighting to source code
    /// - Parameters:
    ///   - code: The source code to highlight
    ///   - language: The programming language to use for highlighting
    ///   - theme: The color theme to apply
    ///   - fontSize: Base font size (default 13)
    /// - Returns: An NSAttributedString with syntax highlighting applied
    public nonisolated func highlight(
        code: String,
        language: ProgrammingLanguage,
        theme: SyntaxTheme = .default,
        fontSize: CGFloat = 13
    ) -> NSAttributedString {
        let font = SyntaxFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let baseAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: theme.color(for: nil)
        ]

        let attributedString = NSMutableAttributedString(string: code, attributes: baseAttributes)
        let rules = language.syntaxRules

        // Apply each rule in order
        for rule in rules {
            guard let regex = try? NSRegularExpression(
                pattern: rule.pattern,
                options: [.anchorsMatchLines]
            ) else {
                continue
            }

            let range = NSRange(code.startIndex..., in: code)
            let matches = regex.matches(in: code, options: [], range: range)

            for match in matches {
                let tokenColor = theme.color(for: rule.type)
                let tokenFont = theme.font(for: rule.type, baseFont: font)

                var attributes: [NSAttributedString.Key: Any] = [
                    .foregroundColor: tokenColor
                ]
                if tokenFont != font {
                    attributes[.font] = tokenFont
                }

                attributedString.addAttributes(attributes, range: match.range)
            }
        }

        return attributedString
    }

    /// Apply syntax highlighting and return a SwiftUI AttributedString
    public nonisolated func highlightToAttributedString(
        code: String,
        language: ProgrammingLanguage,
        theme: SyntaxTheme = .default,
        fontSize: CGFloat = 13
    ) -> AttributedString {
        let nsAttributedString = highlight(code: code, language: language, theme: theme, fontSize: fontSize)
        return (try? AttributedString(nsAttributedString, including: \.appKit)) ?? AttributedString(code)
    }
}

// MARK: - Syntax Color Theme

/// Color theme for syntax highlighting
public struct SyntaxTheme: Sendable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let isDark: Bool

    private let colors: [TokenType: SyntaxColor]
    private let defaultColor: SyntaxColor
    private let backgroundColor: SyntaxColor

    public init(
        id: String,
        name: String,
        isDark: Bool,
        defaultColor: SyntaxColor,
        backgroundColor: SyntaxColor,
        colors: [TokenType: SyntaxColor]
    ) {
        self.id = id
        self.name = name
        self.isDark = isDark
        self.defaultColor = defaultColor
        self.backgroundColor = backgroundColor
        self.colors = colors
    }

    /// Get color for a token type
    public func color(for type: TokenType?) -> SyntaxColor {
        guard let type = type else { return defaultColor }
        return colors[type] ?? defaultColor
    }

    /// Get font for a token type (may be italic for comments, etc.)
    public func font(for type: TokenType, baseFont: SyntaxFont) -> SyntaxFont {
        switch type {
        case .comment:
            #if canImport(AppKit)
            return NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)
            #else
            let descriptor = baseFont.fontDescriptor.withSymbolicTraits(.traitItalic) ?? baseFont.fontDescriptor
            return UIFont(descriptor: descriptor, size: baseFont.pointSize)
            #endif
        case .keyword:
            #if canImport(AppKit)
            return NSFontManager.shared.convert(baseFont, toHaveTrait: .boldFontMask)
            #else
            let descriptor = baseFont.fontDescriptor.withSymbolicTraits(.traitBold) ?? baseFont.fontDescriptor
            return UIFont(descriptor: descriptor, size: baseFont.pointSize)
            #endif
        default:
            return baseFont
        }
    }

    /// Background color for the editor
    public var background: SyntaxColor { backgroundColor }

    // MARK: - Hashable

    public static func == (lhs: SyntaxTheme, rhs: SyntaxTheme) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - Built-in Themes

public extension SyntaxTheme {
    /// Default theme that adapts to system appearance
    static var `default`: SyntaxTheme {
        #if canImport(AppKit)
        guard let app = NSApp,
              let appearance = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) else {
            return .oneDark
        }
        return appearance == .darkAqua ? .oneDark : .oneLight
        #else
        return .oneDark
        #endif
    }

    /// One Dark theme (popular dark theme)
    static var oneDark: SyntaxTheme {
        SyntaxTheme(
            id: "one-dark",
            name: "One Dark",
            isDark: true,
            defaultColor: color(hex: "#ABB2BF"),
            backgroundColor: color(hex: "#282C34"),
            colors: [
                .keyword: color(hex: "#C678DD"),
                .string: color(hex: "#98C379"),
                .comment: color(hex: "#5C6370"),
                .number: color(hex: "#D19A66"),
                .type: color(hex: "#E5C07B"),
                .function: color(hex: "#61AFEF"),
                .variable: color(hex: "#E06C75"),
                .constant: color(hex: "#D19A66"),
                .operator_: color(hex: "#56B6C2"),
                .punctuation: color(hex: "#ABB2BF"),
                .preprocessor: color(hex: "#C678DD"),
                .attribute: color(hex: "#D19A66"),
                .annotation: color(hex: "#D19A66"),
                .decorator: color(hex: "#D19A66"),
                .tag: color(hex: "#E06C75"),
                .selector: color(hex: "#E06C75"),
                .property: color(hex: "#E06C75"),
                .builtin: color(hex: "#56B6C2"),
                .macro: color(hex: "#56B6C2"),
                .lifetime: color(hex: "#E5C07B"),
                .symbol: color(hex: "#56B6C2"),
                .anchor: color(hex: "#E5C07B"),
                .section: color(hex: "#E06C75"),
                .date: color(hex: "#98C379"),
                .color: color(hex: "#D19A66"),
            ]
        )
    }

    /// One Light theme
    static var oneLight: SyntaxTheme {
        SyntaxTheme(
            id: "one-light",
            name: "One Light",
            isDark: false,
            defaultColor: color(hex: "#383A42"),
            backgroundColor: color(hex: "#FAFAFA"),
            colors: [
                .keyword: color(hex: "#A626A4"),
                .string: color(hex: "#50A14F"),
                .comment: color(hex: "#A0A1A7"),
                .number: color(hex: "#986801"),
                .type: color(hex: "#C18401"),
                .function: color(hex: "#4078F2"),
                .variable: color(hex: "#E45649"),
                .constant: color(hex: "#986801"),
                .operator_: color(hex: "#0184BC"),
                .punctuation: color(hex: "#383A42"),
                .preprocessor: color(hex: "#A626A4"),
                .attribute: color(hex: "#986801"),
                .annotation: color(hex: "#986801"),
                .decorator: color(hex: "#986801"),
                .tag: color(hex: "#E45649"),
                .selector: color(hex: "#E45649"),
                .property: color(hex: "#E45649"),
                .builtin: color(hex: "#0184BC"),
                .macro: color(hex: "#0184BC"),
                .lifetime: color(hex: "#C18401"),
                .symbol: color(hex: "#0184BC"),
                .anchor: color(hex: "#C18401"),
                .section: color(hex: "#E45649"),
                .date: color(hex: "#50A14F"),
                .color: color(hex: "#986801"),
            ]
        )
    }

    /// GitHub-style light theme
    static var github: SyntaxTheme {
        SyntaxTheme(
            id: "github",
            name: "GitHub",
            isDark: false,
            defaultColor: color(hex: "#24292E"),
            backgroundColor: color(hex: "#FFFFFF"),
            colors: [
                .keyword: color(hex: "#D73A49"),
                .string: color(hex: "#032F62"),
                .comment: color(hex: "#6A737D"),
                .number: color(hex: "#005CC5"),
                .type: color(hex: "#6F42C1"),
                .function: color(hex: "#6F42C1"),
                .variable: color(hex: "#E36209"),
                .constant: color(hex: "#005CC5"),
                .operator_: color(hex: "#D73A49"),
                .punctuation: color(hex: "#24292E"),
                .preprocessor: color(hex: "#D73A49"),
                .attribute: color(hex: "#6F42C1"),
                .annotation: color(hex: "#6F42C1"),
                .decorator: color(hex: "#6F42C1"),
                .tag: color(hex: "#22863A"),
                .selector: color(hex: "#6F42C1"),
                .property: color(hex: "#005CC5"),
                .builtin: color(hex: "#005CC5"),
                .macro: color(hex: "#005CC5"),
                .lifetime: color(hex: "#D73A49"),
                .symbol: color(hex: "#0366D6"),
                .anchor: color(hex: "#D73A49"),
                .section: color(hex: "#6F42C1"),
                .date: color(hex: "#032F62"),
                .color: color(hex: "#005CC5"),
            ]
        )
    }

    /// GitHub Dark theme
    static var githubDark: SyntaxTheme {
        SyntaxTheme(
            id: "github-dark",
            name: "GitHub Dark",
            isDark: true,
            defaultColor: color(hex: "#C9D1D9"),
            backgroundColor: color(hex: "#0D1117"),
            colors: [
                .keyword: color(hex: "#FF7B72"),
                .string: color(hex: "#A5D6FF"),
                .comment: color(hex: "#8B949E"),
                .number: color(hex: "#79C0FF"),
                .type: color(hex: "#D2A8FF"),
                .function: color(hex: "#D2A8FF"),
                .variable: color(hex: "#FFA657"),
                .constant: color(hex: "#79C0FF"),
                .operator_: color(hex: "#FF7B72"),
                .punctuation: color(hex: "#C9D1D9"),
                .preprocessor: color(hex: "#FF7B72"),
                .attribute: color(hex: "#D2A8FF"),
                .annotation: color(hex: "#D2A8FF"),
                .decorator: color(hex: "#D2A8FF"),
                .tag: color(hex: "#7EE787"),
                .selector: color(hex: "#D2A8FF"),
                .property: color(hex: "#79C0FF"),
                .builtin: color(hex: "#79C0FF"),
                .macro: color(hex: "#79C0FF"),
                .lifetime: color(hex: "#FF7B72"),
                .symbol: color(hex: "#79C0FF"),
                .anchor: color(hex: "#FF7B72"),
                .section: color(hex: "#D2A8FF"),
                .date: color(hex: "#A5D6FF"),
                .color: color(hex: "#79C0FF"),
            ]
        )
    }

    /// Monokai theme
    static var monokai: SyntaxTheme {
        SyntaxTheme(
            id: "monokai",
            name: "Monokai",
            isDark: true,
            defaultColor: color(hex: "#F8F8F2"),
            backgroundColor: color(hex: "#272822"),
            colors: [
                .keyword: color(hex: "#F92672"),
                .string: color(hex: "#E6DB74"),
                .comment: color(hex: "#75715E"),
                .number: color(hex: "#AE81FF"),
                .type: color(hex: "#66D9EF"),
                .function: color(hex: "#A6E22E"),
                .variable: color(hex: "#F8F8F2"),
                .constant: color(hex: "#AE81FF"),
                .operator_: color(hex: "#F92672"),
                .punctuation: color(hex: "#F8F8F2"),
                .preprocessor: color(hex: "#F92672"),
                .attribute: color(hex: "#A6E22E"),
                .annotation: color(hex: "#A6E22E"),
                .decorator: color(hex: "#A6E22E"),
                .tag: color(hex: "#F92672"),
                .selector: color(hex: "#A6E22E"),
                .property: color(hex: "#66D9EF"),
                .builtin: color(hex: "#66D9EF"),
                .macro: color(hex: "#A6E22E"),
                .lifetime: color(hex: "#FD971F"),
                .symbol: color(hex: "#AE81FF"),
                .anchor: color(hex: "#FD971F"),
                .section: color(hex: "#A6E22E"),
                .date: color(hex: "#E6DB74"),
                .color: color(hex: "#AE81FF"),
            ]
        )
    }

    /// Dracula theme
    static var dracula: SyntaxTheme {
        SyntaxTheme(
            id: "dracula",
            name: "Dracula",
            isDark: true,
            defaultColor: color(hex: "#F8F8F2"),
            backgroundColor: color(hex: "#282A36"),
            colors: [
                .keyword: color(hex: "#FF79C6"),
                .string: color(hex: "#F1FA8C"),
                .comment: color(hex: "#6272A4"),
                .number: color(hex: "#BD93F9"),
                .type: color(hex: "#8BE9FD"),
                .function: color(hex: "#50FA7B"),
                .variable: color(hex: "#F8F8F2"),
                .constant: color(hex: "#BD93F9"),
                .operator_: color(hex: "#FF79C6"),
                .punctuation: color(hex: "#F8F8F2"),
                .preprocessor: color(hex: "#FF79C6"),
                .attribute: color(hex: "#50FA7B"),
                .annotation: color(hex: "#50FA7B"),
                .decorator: color(hex: "#50FA7B"),
                .tag: color(hex: "#FF79C6"),
                .selector: color(hex: "#50FA7B"),
                .property: color(hex: "#8BE9FD"),
                .builtin: color(hex: "#8BE9FD"),
                .macro: color(hex: "#50FA7B"),
                .lifetime: color(hex: "#FFB86C"),
                .symbol: color(hex: "#BD93F9"),
                .anchor: color(hex: "#FFB86C"),
                .section: color(hex: "#50FA7B"),
                .date: color(hex: "#F1FA8C"),
                .color: color(hex: "#BD93F9"),
            ]
        )
    }

    /// Nord theme
    static var nord: SyntaxTheme {
        SyntaxTheme(
            id: "nord",
            name: "Nord",
            isDark: true,
            defaultColor: color(hex: "#D8DEE9"),
            backgroundColor: color(hex: "#2E3440"),
            colors: [
                .keyword: color(hex: "#81A1C1"),
                .string: color(hex: "#A3BE8C"),
                .comment: color(hex: "#616E88"),
                .number: color(hex: "#B48EAD"),
                .type: color(hex: "#8FBCBB"),
                .function: color(hex: "#88C0D0"),
                .variable: color(hex: "#D8DEE9"),
                .constant: color(hex: "#B48EAD"),
                .operator_: color(hex: "#81A1C1"),
                .punctuation: color(hex: "#ECEFF4"),
                .preprocessor: color(hex: "#5E81AC"),
                .attribute: color(hex: "#8FBCBB"),
                .annotation: color(hex: "#8FBCBB"),
                .decorator: color(hex: "#8FBCBB"),
                .tag: color(hex: "#81A1C1"),
                .selector: color(hex: "#8FBCBB"),
                .property: color(hex: "#88C0D0"),
                .builtin: color(hex: "#88C0D0"),
                .macro: color(hex: "#88C0D0"),
                .lifetime: color(hex: "#EBCB8B"),
                .symbol: color(hex: "#B48EAD"),
                .anchor: color(hex: "#EBCB8B"),
                .section: color(hex: "#8FBCBB"),
                .date: color(hex: "#A3BE8C"),
                .color: color(hex: "#B48EAD"),
            ]
        )
    }

    /// Solarized Light theme
    static var solarizedLight: SyntaxTheme {
        SyntaxTheme(
            id: "solarized-light",
            name: "Solarized Light",
            isDark: false,
            defaultColor: color(hex: "#657B83"),
            backgroundColor: color(hex: "#FDF6E3"),
            colors: [
                .keyword: color(hex: "#859900"),
                .string: color(hex: "#2AA198"),
                .comment: color(hex: "#93A1A1"),
                .number: color(hex: "#D33682"),
                .type: color(hex: "#B58900"),
                .function: color(hex: "#268BD2"),
                .variable: color(hex: "#CB4B16"),
                .constant: color(hex: "#D33682"),
                .operator_: color(hex: "#859900"),
                .punctuation: color(hex: "#657B83"),
                .preprocessor: color(hex: "#CB4B16"),
                .attribute: color(hex: "#B58900"),
                .annotation: color(hex: "#B58900"),
                .decorator: color(hex: "#B58900"),
                .tag: color(hex: "#268BD2"),
                .selector: color(hex: "#859900"),
                .property: color(hex: "#268BD2"),
                .builtin: color(hex: "#268BD2"),
                .macro: color(hex: "#268BD2"),
                .lifetime: color(hex: "#CB4B16"),
                .symbol: color(hex: "#6C71C4"),
                .anchor: color(hex: "#CB4B16"),
                .section: color(hex: "#CB4B16"),
                .date: color(hex: "#2AA198"),
                .color: color(hex: "#D33682"),
            ]
        )
    }

    /// Solarized Dark theme
    static var solarizedDark: SyntaxTheme {
        SyntaxTheme(
            id: "solarized-dark",
            name: "Solarized Dark",
            isDark: true,
            defaultColor: color(hex: "#839496"),
            backgroundColor: color(hex: "#002B36"),
            colors: [
                .keyword: color(hex: "#859900"),
                .string: color(hex: "#2AA198"),
                .comment: color(hex: "#586E75"),
                .number: color(hex: "#D33682"),
                .type: color(hex: "#B58900"),
                .function: color(hex: "#268BD2"),
                .variable: color(hex: "#CB4B16"),
                .constant: color(hex: "#D33682"),
                .operator_: color(hex: "#859900"),
                .punctuation: color(hex: "#839496"),
                .preprocessor: color(hex: "#CB4B16"),
                .attribute: color(hex: "#B58900"),
                .annotation: color(hex: "#B58900"),
                .decorator: color(hex: "#B58900"),
                .tag: color(hex: "#268BD2"),
                .selector: color(hex: "#859900"),
                .property: color(hex: "#268BD2"),
                .builtin: color(hex: "#268BD2"),
                .macro: color(hex: "#268BD2"),
                .lifetime: color(hex: "#CB4B16"),
                .symbol: color(hex: "#6C71C4"),
                .anchor: color(hex: "#CB4B16"),
                .section: color(hex: "#CB4B16"),
                .date: color(hex: "#2AA198"),
                .color: color(hex: "#D33682"),
            ]
        )
    }

    /// All available themes
    static var allThemes: [SyntaxTheme] {
        [
            .oneDark, .oneLight,
            .github, .githubDark,
            .monokai, .dracula, .nord,
            .solarizedLight, .solarizedDark
        ]
    }

    /// Helper to create color from hex string
    private static func color(hex: String) -> SyntaxColor {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)

        let red = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        let green = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        let blue = CGFloat(rgb & 0x0000FF) / 255.0

        #if canImport(AppKit)
        return NSColor(red: red, green: green, blue: blue, alpha: 1.0)
        #else
        return UIColor(red: red, green: green, blue: blue, alpha: 1.0)
        #endif
    }
}
