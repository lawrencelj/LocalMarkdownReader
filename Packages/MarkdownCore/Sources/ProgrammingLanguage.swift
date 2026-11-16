// ProgrammingLanguage - Programming language detection and syntax highlighting
//
// Provides language detection from file extensions and content analysis,
// plus regex-based syntax highlighting patterns for IDE-like code display.

import Foundation

/// Supported programming languages for syntax highlighting
public enum ProgrammingLanguage: String, Sendable, Codable, CaseIterable, Identifiable {
    case c = "C"
    case cpp = "C++"
    case python = "Python"
    case javascript = "JavaScript"
    case typescript = "TypeScript"
    case jsx = "JSX"
    case tsx = "TSX"
    case html = "HTML"
    case css = "CSS"
    case scss = "SCSS"
    case json = "JSON"
    case xml = "XML"
    case swift = "Swift"
    case java = "Java"
    case ruby = "Ruby"
    case go = "Go"
    case rust = "Rust"
    case php = "PHP"
    case shell = "Shell"
    case sql = "SQL"
    case yaml = "YAML"
    case toml = "TOML"
    case ini = "INI"
    case plainText = "Plain Text"

    public var id: String { rawValue }

    /// Human-readable display name
    public var displayName: String { rawValue }

    /// File extensions associated with this language
    public var fileExtensions: [String] {
        switch self {
        case .c: return ["c", "h"]
        case .cpp: return ["cpp", "cc", "cxx", "hpp", "hxx", "c++", "h++"]
        case .python: return ["py", "pyw", "pyi"]
        case .javascript: return ["js", "mjs", "cjs"]
        case .typescript: return ["ts"]
        case .jsx: return ["jsx"]
        case .tsx: return ["tsx"]
        case .html: return ["html", "htm", "xhtml"]
        case .css: return ["css"]
        case .scss: return ["scss", "sass", "less"]
        case .json: return ["json", "jsonc"]
        case .xml: return ["xml", "xsl", "xslt", "svg"]
        case .swift: return ["swift"]
        case .java: return ["java"]
        case .ruby: return ["rb", "erb", "rake"]
        case .go: return ["go"]
        case .rust: return ["rs"]
        case .php: return ["php", "phtml"]
        case .shell: return ["sh", "bash", "zsh", "fish"]
        case .sql: return ["sql"]
        case .yaml: return ["yaml", "yml"]
        case .toml: return ["toml"]
        case .ini: return ["ini", "conf", "cfg", "properties"]
        case .plainText: return ["txt", "text", "log"]
        }
    }

    /// Detect language from file extension
    public static func detect(from url: URL) -> ProgrammingLanguage {
        let ext = url.pathExtension.lowercased()
        for language in ProgrammingLanguage.allCases where language != .plainText {
            if language.fileExtensions.contains(ext) {
                return language
            }
        }
        return .plainText
    }

    /// Detect language from content using heuristics
    public static func detect(from content: String, hint: ProgrammingLanguage? = nil) -> ProgrammingLanguage {
        if let hint = hint, hint != .plainText {
            return hint
        }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // Check for shebang
        if trimmed.hasPrefix("#!") {
            let firstLine = String(trimmed.split(separator: "\n").first ?? "")
            if firstLine.contains("python") { return .python }
            if firstLine.contains("node") { return .javascript }
            if firstLine.contains("ruby") { return .ruby }
            if firstLine.contains("php") { return .php }
            if firstLine.contains("bash") || firstLine.contains("sh") || firstLine.contains("zsh") { return .shell }
        }

        // Check for common language patterns
        if trimmed.hasPrefix("<?php") { return .php }
        if trimmed.hasPrefix("<!DOCTYPE html") || trimmed.hasPrefix("<html") { return .html }
        if trimmed.hasPrefix("<?xml") { return .xml }
        if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
            // Could be JSON
            if let _ = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) {
                return .json
            }
        }

        // Pattern-based detection
        let patterns: [(ProgrammingLanguage, [String])] = [
            (.swift, ["import Foundation", "import SwiftUI", "import UIKit", "@Observable", "func ", "let ", "var ", "struct ", "class ", "protocol "]),
            (.python, ["def ", "import ", "from ", "class ", "if __name__", "print(", "async def"]),
            (.javascript, ["const ", "let ", "var ", "function ", "=>", "require(", "import ", "export "]),
            (.typescript, ["interface ", "type ", ": string", ": number", ": boolean", "<T>", "implements "]),
            (.java, ["public class ", "private ", "protected ", "System.out", "void ", "throws "]),
            (.rust, ["fn ", "let mut", "impl ", "pub fn", "use ", "mod ", "match "]),
            (.go, ["func ", "package ", "import (", "type ", "interface {", "defer ", "go "]),
            (.ruby, ["def ", "end", "require ", "attr_", "puts ", "class ", "module "]),
            (.c, ["#include", "int main", "void ", "printf", "sizeof", "malloc"]),
            (.cpp, ["#include", "std::", "cout", "cin", "namespace ", "template", "class "]),
            (.css, ["{", "}", ":", ";", "color:", "background:", "margin:", "padding:", "display:", "@media"]),
            (.sql, ["SELECT", "FROM", "WHERE", "INSERT", "UPDATE", "DELETE", "CREATE TABLE", "DROP", "JOIN"]),
            (.yaml, ["---", "- ", ": "]),
            (.shell, ["#!/", "echo ", "if [", "fi", "for ", "done", "export "]),
        ]

        for (language, keywords) in patterns {
            let matchCount = keywords.filter { content.contains($0) }.count
            if matchCount >= 2 {
                return language
            }
        }

        return .plainText
    }

    /// Get syntax highlighting rules for this language
    public var syntaxRules: [SyntaxRule] {
        var rules: [SyntaxRule] = []

        switch self {
        case .c, .cpp:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .preprocessor, pattern: #"^\s*#\s*\w+"#),
                SyntaxRule(type: .keyword, pattern: #"\b(auto|break|case|char|const|continue|default|do|double|else|enum|extern|float|for|goto|if|inline|int|long|register|return|short|signed|sizeof|static|struct|switch|typedef|union|unsigned|void|volatile|while)\b"#),
            ]
            if self == .cpp {
                rules.append(SyntaxRule(type: .keyword, pattern: #"\b(alignas|alignof|and|and_eq|asm|bitand|bitor|bool|catch|class|compl|constexpr|const_cast|decltype|delete|dynamic_cast|explicit|export|false|friend|mutable|namespace|new|noexcept|not|not_eq|nullptr|operator|or|or_eq|private|protected|public|reinterpret_cast|static_assert|static_cast|template|this|throw|true|try|typeid|typename|using|virtual|wchar_t|xor|xor_eq)\b"#))
            }
            rules.append(SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?[fFlLuU]*\b"#))
            rules.append(SyntaxRule(type: .number, pattern: #"\b0[xX][0-9a-fA-F]+[uUlL]*\b"#))

        case .python:
            rules = [
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .string, pattern: #"'''[\s\S]*?'''"#),
                SyntaxRule(type: .string, pattern: #"\"\"\"[\s\S]*?\"\"\""#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(False|None|True|and|as|assert|async|await|break|class|continue|def|del|elif|else|except|finally|for|from|global|if|import|in|is|lambda|nonlocal|not|or|pass|raise|return|try|while|with|yield)\b"#),
                SyntaxRule(type: .builtin, pattern: #"\b(abs|all|any|bin|bool|bytearray|bytes|callable|chr|classmethod|compile|complex|delattr|dict|dir|divmod|enumerate|eval|exec|filter|float|format|frozenset|getattr|globals|hasattr|hash|help|hex|id|input|int|isinstance|issubclass|iter|len|list|locals|map|max|memoryview|min|next|object|oct|open|ord|pow|print|property|range|repr|reversed|round|set|setattr|slice|sorted|staticmethod|str|sum|super|tuple|type|vars|zip)\b"#),
                SyntaxRule(type: .decorator, pattern: #"@\w+"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?j?\b"#),
            ]

        case .javascript, .typescript, .jsx, .tsx:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #"`(?:[^`\\]|\\.)*`"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(async|await|break|case|catch|class|const|continue|debugger|default|delete|do|else|export|extends|finally|for|function|if|import|in|instanceof|let|new|of|return|static|super|switch|this|throw|try|typeof|var|void|while|with|yield)\b"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|null|undefined|NaN|Infinity)\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
            ]
            if self == .typescript || self == .tsx {
                rules.append(SyntaxRule(type: .keyword, pattern: #"\b(interface|type|enum|namespace|module|declare|readonly|abstract|implements|private|protected|public|as|is|keyof|infer|never|unknown|any)\b"#))
                rules.append(SyntaxRule(type: .type, pattern: #"\b(string|number|boolean|object|symbol|bigint|void)\b"#))
            }
            if self == .jsx || self == .tsx {
                rules.append(SyntaxRule(type: .tag, pattern: #"</?[A-Z][a-zA-Z0-9]*"#))
            }

        case .html:
            rules = [
                SyntaxRule(type: .comment, pattern: #"<!--[\s\S]*?-->"#),
                SyntaxRule(type: .tag, pattern: #"</?[a-zA-Z][a-zA-Z0-9]*"#),
                SyntaxRule(type: .attribute, pattern: #"\b[a-zA-Z-]+(?=\s*=)"#),
                SyntaxRule(type: .string, pattern: #""[^"]*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
            ]

        case .css, .scss:
            rules = [
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .selector, pattern: #"[.#]?[a-zA-Z_-][a-zA-Z0-9_-]*(?=\s*\{)"#),
                SyntaxRule(type: .property, pattern: #"[a-zA-Z-]+(?=\s*:)"#),
                SyntaxRule(type: .string, pattern: #""[^"]*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?(px|em|rem|%|vh|vw|pt|cm|mm|in)?\b"#),
                SyntaxRule(type: .keyword, pattern: #"@(import|media|keyframes|font-face|supports|charset|namespace)"#),
                SyntaxRule(type: .color, pattern: #"#[0-9a-fA-F]{3,8}\b"#),
            ]
            if self == .scss {
                rules.append(SyntaxRule(type: .variable, pattern: #"\$[a-zA-Z_-][a-zA-Z0-9_-]*"#))
                rules.append(SyntaxRule(type: .comment, pattern: #"//.*$"#))
            }

        case .json:
            rules = [
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .number, pattern: #"-?\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|null)\b"#),
            ]

        case .xml:
            rules = [
                SyntaxRule(type: .comment, pattern: #"<!--[\s\S]*?-->"#),
                SyntaxRule(type: .tag, pattern: #"</?[a-zA-Z][a-zA-Z0-9:_-]*"#),
                SyntaxRule(type: .attribute, pattern: #"\b[a-zA-Z:_-]+(?=\s*=)"#),
                SyntaxRule(type: .string, pattern: #""[^"]*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .preprocessor, pattern: #"<\?[\s\S]*?\?>"#),
            ]

        case .swift:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #"\"\"\"[\s\S]*?\"\"\""#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .keyword, pattern: #"\b(associatedtype|class|deinit|enum|extension|fileprivate|func|import|init|inout|internal|let|open|operator|private|precedencegroup|protocol|public|rethrows|static|struct|subscript|typealias|var)\b"#),
                SyntaxRule(type: .keyword, pattern: #"\b(break|case|catch|continue|default|defer|do|else|fallthrough|for|guard|if|in|repeat|return|switch|throw|try|where|while)\b"#),
                SyntaxRule(type: .keyword, pattern: #"\b(Any|Self|Type|as|async|await|catch|false|is|nil|super|self|throws|true)\b"#),
                SyntaxRule(type: .attribute, pattern: #"@\w+"#),
                SyntaxRule(type: .type, pattern: #"\b[A-Z][a-zA-Z0-9_]*\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
                SyntaxRule(type: .number, pattern: #"\b0[xX][0-9a-fA-F]+\b"#),
            ]

        case .java:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(abstract|assert|boolean|break|byte|case|catch|char|class|const|continue|default|do|double|else|enum|extends|final|finally|float|for|goto|if|implements|import|instanceof|int|interface|long|native|new|package|private|protected|public|return|short|static|strictfp|super|switch|synchronized|this|throw|throws|transient|try|void|volatile|while)\b"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|null)\b"#),
                SyntaxRule(type: .annotation, pattern: #"@\w+"#),
                SyntaxRule(type: .type, pattern: #"\b[A-Z][a-zA-Z0-9_]*\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?[fFdDlL]?\b"#),
            ]

        case .ruby:
            rules = [
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .string, pattern: #"%[qQwWiIxsr]?\{[^}]*\}"#),
                SyntaxRule(type: .keyword, pattern: #"\b(alias|and|begin|break|case|class|def|defined|do|else|elsif|end|ensure|false|for|if|in|module|next|nil|not|or|redo|rescue|retry|return|self|super|then|true|undef|unless|until|when|while|yield)\b"#),
                SyntaxRule(type: .symbol, pattern: #":[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .variable, pattern: #"@{1,2}[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .variable, pattern: #"\$[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
            ]

        case .go:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #"`[^`]*`"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .keyword, pattern: #"\b(break|case|chan|const|continue|default|defer|else|fallthrough|for|func|go|goto|if|import|interface|map|package|range|return|select|struct|switch|type|var)\b"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|nil|iota)\b"#),
                SyntaxRule(type: .type, pattern: #"\b(bool|byte|complex64|complex128|error|float32|float64|int|int8|int16|int32|int64|rune|string|uint|uint8|uint16|uint32|uint64|uintptr)\b"#),
                SyntaxRule(type: .builtin, pattern: #"\b(append|cap|close|complex|copy|delete|imag|len|make|new|panic|print|println|real|recover)\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?i?\b"#),
            ]

        case .rust:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #"r"[^"]*""#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(as|async|await|break|const|continue|crate|dyn|else|enum|extern|false|fn|for|if|impl|in|let|loop|match|mod|move|mut|pub|ref|return|self|Self|static|struct|super|trait|true|type|unsafe|use|where|while)\b"#),
                SyntaxRule(type: .type, pattern: #"\b(bool|char|f32|f64|i8|i16|i32|i64|i128|isize|str|u8|u16|u32|u64|u128|usize)\b"#),
                SyntaxRule(type: .attribute, pattern: #"#!?\[[^\]]*\]"#),
                SyntaxRule(type: .macro, pattern: #"\b[a-zA-Z_][a-zA-Z0-9_]*!"#),
                SyntaxRule(type: .lifetime, pattern: #"'[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?(_[a-z0-9]+)?\b"#),
            ]

        case .php:
            rules = [
                SyntaxRule(type: .comment, pattern: #"//.*$"#),
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(abstract|and|array|as|break|callable|case|catch|class|clone|const|continue|declare|default|die|do|echo|else|elseif|empty|enddeclare|endfor|endforeach|endif|endswitch|endwhile|eval|exit|extends|final|finally|fn|for|foreach|function|global|goto|if|implements|include|include_once|instanceof|insteadof|interface|isset|list|match|namespace|new|or|print|private|protected|public|require|require_once|return|static|switch|throw|trait|try|unset|use|var|while|xor|yield)\b"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|null|TRUE|FALSE|NULL)\b"#),
                SyntaxRule(type: .variable, pattern: #"\$[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
            ]

        case .shell:
            rules = [
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .keyword, pattern: #"\b(if|then|else|elif|fi|case|esac|for|while|until|do|done|in|function|select|time|coproc)\b"#),
                SyntaxRule(type: .builtin, pattern: #"\b(alias|bg|bind|break|builtin|caller|cd|command|compgen|complete|compopt|continue|declare|dirs|disown|echo|enable|eval|exec|exit|export|false|fc|fg|getopts|hash|help|history|jobs|kill|let|local|logout|mapfile|popd|printf|pushd|pwd|read|readarray|readonly|return|set|shift|shopt|source|suspend|test|times|trap|true|type|typeset|ulimit|umask|unalias|unset|wait)\b"#),
                SyntaxRule(type: .variable, pattern: #"\$[a-zA-Z_][a-zA-Z0-9_]*"#),
                SyntaxRule(type: .variable, pattern: #"\$\{[^}]+\}"#),
                SyntaxRule(type: .number, pattern: #"\b\d+\b"#),
            ]

        case .sql:
            rules = [
                SyntaxRule(type: .comment, pattern: #"--.*$"#),
                SyntaxRule(type: .comment, pattern: #"/\*[\s\S]*?\*/"#),
                SyntaxRule(type: .string, pattern: #"'(?:[^'\\]|\\.)*'"#),
                SyntaxRule(type: .keyword, pattern: #"(?i)\b(ADD|ALL|ALTER|AND|ANY|AS|ASC|BACKUP|BETWEEN|BY|CASE|CHECK|COLUMN|CONSTRAINT|CREATE|DATABASE|DEFAULT|DELETE|DESC|DISTINCT|DROP|EXEC|EXISTS|FOREIGN|FROM|FULL|GROUP|HAVING|IN|INDEX|INNER|INSERT|INTO|IS|JOIN|KEY|LEFT|LIKE|LIMIT|NOT|NULL|ON|OR|ORDER|OUTER|PRIMARY|PROCEDURE|REPLACE|RIGHT|ROWNUM|SELECT|SET|TABLE|TOP|TRUNCATE|UNION|UNIQUE|UPDATE|VALUES|VIEW|WHERE|WITH)\b"#),
                SyntaxRule(type: .type, pattern: #"(?i)\b(BIGINT|BINARY|BIT|BLOB|BOOLEAN|CHAR|CLOB|DATE|DATETIME|DECIMAL|DOUBLE|FLOAT|INT|INTEGER|INTERVAL|NUMERIC|REAL|SMALLINT|TEXT|TIME|TIMESTAMP|TINYINT|VARBINARY|VARCHAR)\b"#),
                SyntaxRule(type: .function, pattern: #"(?i)\b(AVG|COUNT|FIRST|LAST|MAX|MIN|SUM|UCASE|LCASE|MID|LEN|ROUND|NOW|FORMAT|COALESCE|NULLIF|CAST|CONVERT)\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?\b"#),
            ]

        case .yaml:
            rules = [
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .keyword, pattern: #"^[a-zA-Z_][a-zA-Z0-9_-]*(?=\s*:)"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false|yes|no|null|~)\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
                SyntaxRule(type: .anchor, pattern: #"[&*][a-zA-Z_][a-zA-Z0-9_]*"#),
            ]

        case .toml:
            rules = [
                SyntaxRule(type: .comment, pattern: #"#.*$"#),
                SyntaxRule(type: .section, pattern: #"\[[^\]]+\]"#),
                SyntaxRule(type: .keyword, pattern: #"^[a-zA-Z_][a-zA-Z0-9_-]*(?=\s*=)"#),
                SyntaxRule(type: .string, pattern: #"\"\"\"[\s\S]*?\"\"\""#),
                SyntaxRule(type: .string, pattern: #"'''[\s\S]*?'''"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .constant, pattern: #"\b(true|false)\b"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?([eE][+-]?\d+)?\b"#),
                SyntaxRule(type: .date, pattern: #"\d{4}-\d{2}-\d{2}(T\d{2}:\d{2}:\d{2})?"#),
            ]

        case .ini:
            rules = [
                SyntaxRule(type: .comment, pattern: #"[;#].*$"#),
                SyntaxRule(type: .section, pattern: #"\[[^\]]+\]"#),
                SyntaxRule(type: .keyword, pattern: #"^[a-zA-Z_][a-zA-Z0-9_-]*(?=\s*=)"#),
                SyntaxRule(type: .string, pattern: #""(?:[^"\\]|\\.)*""#),
                SyntaxRule(type: .string, pattern: #"'[^']*'"#),
                SyntaxRule(type: .number, pattern: #"\b\d+(\.\d+)?\b"#),
            ]

        case .plainText:
            rules = []
        }

        return rules
    }

    /// Comment prefix for this language
    public var lineCommentPrefix: String? {
        switch self {
        case .c, .cpp, .javascript, .typescript, .jsx, .tsx, .swift, .java, .go, .rust, .php, .scss:
            return "//"
        case .python, .ruby, .shell, .yaml, .toml, .ini:
            return "#"
        case .sql:
            return "--"
        case .html, .xml, .css, .json, .plainText:
            return nil
        }
    }

    /// Block comment delimiters
    public var blockCommentDelimiters: (start: String, end: String)? {
        switch self {
        case .c, .cpp, .javascript, .typescript, .jsx, .tsx, .css, .scss, .swift, .java, .go, .rust, .php, .sql:
            return ("/*", "*/")
        case .html, .xml:
            return ("<!--", "-->")
        case .python, .ruby, .shell, .yaml, .toml, .ini, .json, .plainText:
            return nil
        }
    }
}

// MARK: - Syntax Rule Definition

/// A single syntax highlighting rule
public struct SyntaxRule: Sendable {
    public let type: TokenType
    public let pattern: String

    public init(type: TokenType, pattern: String) {
        self.type = type
        self.pattern = pattern
    }
}

/// Token types for syntax highlighting
public enum TokenType: String, Sendable, CaseIterable {
    case keyword
    case string
    case comment
    case number
    case type
    case function
    case variable
    case constant
    case operator_
    case punctuation
    case preprocessor
    case attribute
    case annotation
    case decorator
    case tag
    case selector
    case property
    case builtin
    case macro
    case lifetime
    case symbol
    case anchor
    case section
    case date
    case color

    /// Display name for UI
    public var displayName: String {
        switch self {
        case .keyword: return "Keyword"
        case .string: return "String"
        case .comment: return "Comment"
        case .number: return "Number"
        case .type: return "Type"
        case .function: return "Function"
        case .variable: return "Variable"
        case .constant: return "Constant"
        case .operator_: return "Operator"
        case .punctuation: return "Punctuation"
        case .preprocessor: return "Preprocessor"
        case .attribute: return "Attribute"
        case .annotation: return "Annotation"
        case .decorator: return "Decorator"
        case .tag: return "Tag"
        case .selector: return "Selector"
        case .property: return "Property"
        case .builtin: return "Built-in"
        case .macro: return "Macro"
        case .lifetime: return "Lifetime"
        case .symbol: return "Symbol"
        case .anchor: return "Anchor"
        case .section: return "Section"
        case .date: return "Date"
        case .color: return "Color"
        }
    }
}
