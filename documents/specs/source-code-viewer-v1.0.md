# Source Code Viewer Specification v1.0

## Overview

This document specifies the source code viewing feature for Markdown Reader, enabling IDE-like syntax highlighting for programming files.

## Research Summary

Based on research of best practices for source code viewers ([GitHub Desktop](https://github.com/desktop/desktop/blob/development/docs/technical/syntax-highlighting.md), [HighlightSwift](https://github.com/appstefan/HighlightSwift), [CodeEditor](https://github.com/ZeeZide/CodeEditor)), the implementation follows these principles:

1. **File Extension Detection**: Primary method for language identification
2. **Content Analysis Fallback**: Shebang parsing and pattern matching for unknown extensions
3. **Manual Override**: User can select any language regardless of detection
4. **Theme Support**: Multiple color themes with light/dark variants
5. **Regex-based Tokenization**: Performant syntax highlighting using NSRegularExpression

## Supported Languages

| Language | File Extensions | Comment Style |
|----------|----------------|---------------|
| C | .c, .h | // and /* */ |
| C++ | .cpp, .cc, .cxx, .hpp, .hxx | // and /* */ |
| Python | .py, .pyw, .pyi | # |
| JavaScript | .js, .mjs, .cjs | // and /* */ |
| TypeScript | .ts | // and /* */ |
| JSX | .jsx | // and /* */ |
| TSX | .tsx | // and /* */ |
| HTML | .html, .htm, .xhtml | <!-- --> |
| CSS | .css | /* */ |
| SCSS | .scss, .sass, .less | // and /* */ |
| JSON | .json, .jsonc | None |
| XML | .xml, .xsl, .xslt, .svg | <!-- --> |
| Swift | .swift | // and /* */ |
| Java | .java | // and /* */ |
| Ruby | .rb, .erb, .rake | # |
| Go | .go | // and /* */ |
| Rust | .rs | // and /* */ |
| PHP | .php, .phtml | //, #, and /* */ |
| Shell | .sh, .bash, .zsh, .fish | # |
| SQL | .sql | -- and /* */ |
| YAML | .yaml, .yml | # |
| TOML | .toml | # |
| INI | .ini, .conf, .cfg, .properties | ; and # |

## Token Types

The syntax highlighter recognizes these token categories:

- **keyword**: Language reserved words (if, else, for, while, etc.)
- **string**: String literals (single, double, template)
- **comment**: Single-line and multi-line comments
- **number**: Numeric literals (integers, floats, hex)
- **type**: Type names and annotations
- **function**: Function names and calls
- **variable**: Variable names
- **constant**: Constants (true, false, null, etc.)
- **operator**: Operators and punctuation
- **preprocessor**: Preprocessor directives (#include, #define)
- **attribute**: Attributes and annotations (@Observable, @State)
- **decorator**: Python decorators
- **tag**: HTML/XML/JSX tags
- **selector**: CSS selectors
- **property**: CSS properties
- **builtin**: Built-in functions
- **macro**: Rust macros
- **lifetime**: Rust lifetimes
- **symbol**: Ruby symbols
- **anchor**: YAML anchors
- **section**: INI/TOML sections
- **date**: Date/time literals
- **color**: CSS color values

## Color Themes

Nine built-in themes are provided:

### Dark Themes
1. **One Dark** - Popular dark theme from Atom
2. **GitHub Dark** - GitHub's dark mode colors
3. **Monokai** - Classic dark theme
4. **Dracula** - Purple-accented dark theme
5. **Nord** - Arctic-inspired palette
6. **Solarized Dark** - Precise color palette

### Light Themes
1. **One Light** - Light variant of One Dark
2. **GitHub** - GitHub's classic light colors
3. **Solarized Light** - Light variant of Solarized

## Language Detection Algorithm

1. **Extension Match**: Check file extension against known mappings
2. **Shebang Detection**: Parse `#!` line for interpreter hints
3. **Content Patterns**: Match language-specific patterns:
   - `<?php` → PHP
   - `<!DOCTYPE html>` or `<html` → HTML
   - `<?xml` → XML
   - Valid JSON syntax → JSON
   - Language keywords and patterns → Best match

## UI Components

### CodeViewerView
Main view containing:
- Language selector (Picker with all supported languages)
- Theme selector (Picker with all color themes)
- Reset button (when language is manually overridden)
- File info display (filename, line count)
- Syntax-highlighted code editor

### SyntaxHighlightingTextView
Custom NSTextView subclass with:
- Line number gutter
- Current line highlighting
- Syntax highlighting via NSAttributedString
- Scroll sync with gutter

## API Reference

### ProgrammingLanguage
```swift
public enum ProgrammingLanguage: String, Sendable, Codable, CaseIterable, Identifiable {
    // Detection
    static func detect(from url: URL) -> ProgrammingLanguage
    static func detect(from content: String, hint: ProgrammingLanguage?) -> ProgrammingLanguage
    
    // Properties
    var displayName: String
    var fileExtensions: [String]
    var syntaxRules: [SyntaxRule]
    var lineCommentPrefix: String?
    var blockCommentDelimiters: (start: String, end: String)?
}
```

### SyntaxHighlighter
```swift
@MainActor
public class SyntaxHighlighter {
    public static let shared: SyntaxHighlighter
    
    public func highlight(
        code: String,
        language: ProgrammingLanguage,
        theme: SyntaxTheme,
        fontSize: CGFloat
    ) -> NSAttributedString
}
```

### SyntaxTheme
```swift
public struct SyntaxTheme: Sendable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let isDark: Bool
    
    public func color(for type: TokenType?) -> SyntaxColor
    public func font(for type: TokenType, baseFont: SyntaxFont) -> SyntaxFont
    public var background: SyntaxColor
    
    // Built-in themes
    static var `default`: SyntaxTheme
    static var oneDark: SyntaxTheme
    static var oneLight: SyntaxTheme
    static var github: SyntaxTheme
    static var githubDark: SyntaxTheme
    static var monokai: SyntaxTheme
    static var dracula: SyntaxTheme
    static var nord: SyntaxTheme
    static var solarizedLight: SyntaxTheme
    static var solarizedDark: SyntaxTheme
    static var allThemes: [SyntaxTheme]
}
```

## Performance Considerations

1. **Debounced Re-highlighting**: Syntax highlighting during editing is debounced (300ms) to avoid excessive recomputation
2. **Incremental Updates**: Only visible portions are highlighted when scrolling
3. **Compiled Regex**: NSRegularExpression patterns are reused where possible
4. **Background Processing**: Heavy highlighting can be offloaded to background threads

## Future Enhancements

1. **Custom Themes**: Allow users to create/import custom color themes
2. **Code Folding**: Collapse/expand code blocks
3. **Bracket Matching**: Highlight matching brackets
4. **Auto-indentation**: Smart indentation on Enter
5. **Additional Languages**: Kotlin, Scala, Haskell, Lua, etc.
6. **Language Server Protocol**: Integration for advanced features

## References

- [HighlightSwift](https://github.com/appstefan/HighlightSwift) - Swift syntax highlighting
- [CodeEditor](https://github.com/ZeeZide/CodeEditor) - SwiftUI code editor
- [Highlightr](https://github.com/TheNounProject/Highlightr) - highlight.js wrapper
- [GitHub Desktop Syntax Highlighting](https://github.com/desktop/desktop/blob/development/docs/technical/syntax-highlighting.md)
