// ProgrammingLanguageTests - Tests for programming language detection and syntax highlighting

import XCTest
@testable import MarkdownCore

final class ProgrammingLanguageTests: XCTestCase {

    // MARK: - Language Detection from File Extension

    func testDetectSwiftFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.swift")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .swift)
    }

    func testDetectPythonFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.py")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .python)
    }

    func testDetectJavaScriptFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.js")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .javascript)

        let urlMjs = URL(fileURLWithPath: "/test/file.mjs")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlMjs), .javascript)
    }

    func testDetectTypeScriptFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.ts")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .typescript)

        let urlTsx = URL(fileURLWithPath: "/test/file.tsx")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlTsx), .tsx)
    }

    func testDetectCFromExtension() {
        let urlC = URL(fileURLWithPath: "/test/file.c")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlC), .c)

        let urlH = URL(fileURLWithPath: "/test/file.h")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlH), .c)
    }

    func testDetectCppFromExtension() {
        let urlCpp = URL(fileURLWithPath: "/test/file.cpp")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlCpp), .cpp)

        let urlHpp = URL(fileURLWithPath: "/test/file.hpp")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlHpp), .cpp)
    }

    func testDetectHTMLFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.html")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .html)

        let urlHtm = URL(fileURLWithPath: "/test/file.htm")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlHtm), .html)
    }

    func testDetectCSSFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.css")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .css)
    }

    func testDetectSCSSFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.scss")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .scss)

        let urlSass = URL(fileURLWithPath: "/test/file.sass")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlSass), .scss)
    }

    func testDetectJSONFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.json")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .json)
    }

    func testDetectJavaFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.java")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .java)
    }

    func testDetectRubyFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.rb")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .ruby)
    }

    func testDetectGoFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.go")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .go)
    }

    func testDetectRustFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.rs")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .rust)
    }

    func testDetectPHPFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.php")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .php)
    }

    func testDetectShellFromExtension() {
        let urlSh = URL(fileURLWithPath: "/test/file.sh")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlSh), .shell)

        let urlBash = URL(fileURLWithPath: "/test/file.bash")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlBash), .shell)

        let urlZsh = URL(fileURLWithPath: "/test/file.zsh")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlZsh), .shell)
    }

    func testDetectSQLFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.sql")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .sql)
    }

    func testDetectYAMLFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.yaml")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .yaml)

        let urlYml = URL(fileURLWithPath: "/test/file.yml")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlYml), .yaml)
    }

    func testDetectTOMLFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.toml")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .toml)
    }

    func testDetectINIFromExtension() {
        let url = URL(fileURLWithPath: "/test/file.ini")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .ini)

        let urlConf = URL(fileURLWithPath: "/test/file.conf")
        XCTAssertEqual(ProgrammingLanguage.detect(from: urlConf), .ini)
    }

    func testUnknownExtensionReturnsPlainText() {
        let url = URL(fileURLWithPath: "/test/file.unknown")
        XCTAssertEqual(ProgrammingLanguage.detect(from: url), .plainText)
    }

    // MARK: - Language Detection from Content

    func testDetectPythonShebang() {
        let content = "#!/usr/bin/env python3\nprint('Hello')"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .python)
    }

    func testDetectNodeShebang() {
        let content = "#!/usr/bin/env node\nconsole.log('Hello')"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .javascript)
    }

    func testDetectBashShebang() {
        let content = "#!/bin/bash\necho 'Hello'"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .shell)
    }

    func testDetectPHPTag() {
        let content = "<?php\necho 'Hello';"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .php)
    }

    func testDetectHTMLDoctype() {
        let content = "<!DOCTYPE html>\n<html></html>"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .html)
    }

    func testDetectXMLDeclaration() {
        let content = "<?xml version=\"1.0\"?>\n<root></root>"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .xml)
    }

    func testDetectJSONContent() {
        let content = "{\"key\": \"value\"}"
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .json)
    }

    func testDetectSwiftPatterns() {
        let content = """
        import Foundation
        import SwiftUI

        struct MyView: View {
            var body: some View {
                Text("Hello")
            }
        }
        """
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .swift)
    }

    func testDetectPythonPatterns() {
        let content = """
        def main():
            print("Hello")

        if __name__ == "__main__":
            main()
        """
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .python)
    }

    func testDetectJavaScriptPatterns() {
        let content = """
        const express = require('express');
        const app = express();
        export default app;
        """
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .javascript)
    }

    func testDetectRustPatterns() {
        let content = """
        fn main() {
            let mut x = 5;
            println!("{}", x);
        }
        """
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .rust)
    }

    func testDetectGoPatterns() {
        let content = """
        package main

        import (
            "fmt"
        )

        func main() {
            fmt.Println("Hello")
        }
        """
        XCTAssertEqual(ProgrammingLanguage.detect(from: content), .go)
    }

    // MARK: - Syntax Rules Tests

    func testSwiftHasSyntaxRules() {
        let rules = ProgrammingLanguage.swift.syntaxRules
        XCTAssertFalse(rules.isEmpty)
        XCTAssertTrue(rules.contains { $0.type == .keyword })
        XCTAssertTrue(rules.contains { $0.type == .comment })
        XCTAssertTrue(rules.contains { $0.type == .string })
    }

    func testPythonHasSyntaxRules() {
        let rules = ProgrammingLanguage.python.syntaxRules
        XCTAssertFalse(rules.isEmpty)
        XCTAssertTrue(rules.contains { $0.type == .keyword })
        XCTAssertTrue(rules.contains { $0.type == .decorator })
    }

    func testJavaScriptHasSyntaxRules() {
        let rules = ProgrammingLanguage.javascript.syntaxRules
        XCTAssertFalse(rules.isEmpty)
        XCTAssertTrue(rules.contains { $0.type == .keyword })
    }

    func testCSSHasSyntaxRules() {
        let rules = ProgrammingLanguage.css.syntaxRules
        XCTAssertFalse(rules.isEmpty)
        XCTAssertTrue(rules.contains { $0.type == .selector })
        XCTAssertTrue(rules.contains { $0.type == .property })
    }

    func testPlainTextHasNoSyntaxRules() {
        let rules = ProgrammingLanguage.plainText.syntaxRules
        XCTAssertTrue(rules.isEmpty)
    }

    // MARK: - Comment Prefix Tests

    func testCStyleLineComment() {
        XCTAssertEqual(ProgrammingLanguage.c.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.cpp.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.swift.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.java.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.javascript.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.rust.lineCommentPrefix, "//")
        XCTAssertEqual(ProgrammingLanguage.go.lineCommentPrefix, "//")
    }

    func testHashLineComment() {
        XCTAssertEqual(ProgrammingLanguage.python.lineCommentPrefix, "#")
        XCTAssertEqual(ProgrammingLanguage.ruby.lineCommentPrefix, "#")
        XCTAssertEqual(ProgrammingLanguage.shell.lineCommentPrefix, "#")
        XCTAssertEqual(ProgrammingLanguage.yaml.lineCommentPrefix, "#")
    }

    func testSQLLineComment() {
        XCTAssertEqual(ProgrammingLanguage.sql.lineCommentPrefix, "--")
    }

    func testNoLineComment() {
        XCTAssertNil(ProgrammingLanguage.html.lineCommentPrefix)
        XCTAssertNil(ProgrammingLanguage.css.lineCommentPrefix)
        XCTAssertNil(ProgrammingLanguage.json.lineCommentPrefix)
    }

    // MARK: - Block Comment Tests

    func testCStyleBlockComment() {
        XCTAssertEqual(ProgrammingLanguage.c.blockCommentDelimiters?.start, "/*")
        XCTAssertEqual(ProgrammingLanguage.c.blockCommentDelimiters?.end, "*/")
    }

    func testHTMLBlockComment() {
        XCTAssertEqual(ProgrammingLanguage.html.blockCommentDelimiters?.start, "<!--")
        XCTAssertEqual(ProgrammingLanguage.html.blockCommentDelimiters?.end, "-->")
    }

    func testNoBlockComment() {
        XCTAssertNil(ProgrammingLanguage.python.blockCommentDelimiters)
        XCTAssertNil(ProgrammingLanguage.yaml.blockCommentDelimiters)
    }

    // MARK: - File Extensions Tests

    func testFileExtensionsComplete() {
        // Every language should have at least one extension
        for language in ProgrammingLanguage.allCases where language != .plainText {
            XCTAssertFalse(
                language.fileExtensions.isEmpty,
                "\(language) should have file extensions"
            )
        }
    }

    func testDisplayNames() {
        XCTAssertEqual(ProgrammingLanguage.swift.displayName, "Swift")
        XCTAssertEqual(ProgrammingLanguage.javascript.displayName, "JavaScript")
        XCTAssertEqual(ProgrammingLanguage.cpp.displayName, "C++")
        XCTAssertEqual(ProgrammingLanguage.plainText.displayName, "Plain Text")
    }

    // MARK: - Language Hint Override

    func testHintOverridesDetection() {
        let pythonContent = "def foo(): pass"
        // When hint is provided and not plainText, it should be returned
        XCTAssertEqual(
            ProgrammingLanguage.detect(from: pythonContent, hint: .javascript),
            .javascript
        )
    }

    func testPlainTextHintAllowsDetection() {
        let pythonContent = "def foo(): pass\nimport os"
        // When hint is plainText, normal detection should occur
        XCTAssertEqual(
            ProgrammingLanguage.detect(from: pythonContent, hint: .plainText),
            .python
        )
    }
}

// MARK: - SyntaxHighlighter Tests

final class SyntaxHighlighterTests: XCTestCase {

    func testHighlightProducesAttributedString() async throws {
        let code = "let x = 42"
        let result = await MainActor.run {
            SyntaxHighlighter.shared.highlight(code: code, language: .swift)
        }
        XCTAssertEqual(result.string, code)
    }

    func testHighlightWithDifferentThemes() async throws {
        let code = "const x = 42"

        let darkResult = await MainActor.run {
            SyntaxHighlighter.shared.highlight(
                code: code,
                language: .javascript,
                theme: .oneDark
            )
        }

        let lightResult = await MainActor.run {
            SyntaxHighlighter.shared.highlight(
                code: code,
                language: .javascript,
                theme: .oneLight
            )
        }

        // Both should produce valid attributed strings with the same content
        XCTAssertEqual(darkResult.string, code)
        XCTAssertEqual(lightResult.string, code)
    }

    func testHighlightEmptyCode() async throws {
        let result = await MainActor.run {
            SyntaxHighlighter.shared.highlight(code: "", language: .python)
        }
        XCTAssertEqual(result.string, "")
    }

    func testHighlightMultilineCode() async throws {
        let code = """
        def hello():
            print("Hello, World!")

        hello()
        """

        let result = await MainActor.run {
            SyntaxHighlighter.shared.highlight(code: code, language: .python)
        }
        XCTAssertEqual(result.string, code)
    }
}

// MARK: - SyntaxTheme Tests

final class SyntaxThemeTests: XCTestCase {

    func testAllThemesHaveUniqueIDs() {
        let ids = SyntaxTheme.allThemes.map { $0.id }
        let uniqueIDs = Set(ids)
        XCTAssertEqual(ids.count, uniqueIDs.count, "All themes should have unique IDs")
    }

    func testAllThemesHaveNames() {
        for theme in SyntaxTheme.allThemes {
            XCTAssertFalse(theme.name.isEmpty, "Theme \(theme.id) should have a name")
        }
    }

    func testDarkThemesAreDark() {
        XCTAssertTrue(SyntaxTheme.oneDark.isDark)
        XCTAssertTrue(SyntaxTheme.githubDark.isDark)
        XCTAssertTrue(SyntaxTheme.monokai.isDark)
        XCTAssertTrue(SyntaxTheme.dracula.isDark)
        XCTAssertTrue(SyntaxTheme.nord.isDark)
        XCTAssertTrue(SyntaxTheme.solarizedDark.isDark)
    }

    func testLightThemesAreLight() {
        XCTAssertFalse(SyntaxTheme.oneLight.isDark)
        XCTAssertFalse(SyntaxTheme.github.isDark)
        XCTAssertFalse(SyntaxTheme.solarizedLight.isDark)
    }

    func testThemeColorRetrieval() {
        let theme = SyntaxTheme.oneDark

        // Default color (nil type)
        let defaultColor = theme.color(for: nil)
        XCTAssertNotNil(defaultColor)

        // Keyword color
        let keywordColor = theme.color(for: .keyword)
        XCTAssertNotNil(keywordColor)

        // String color
        let stringColor = theme.color(for: .string)
        XCTAssertNotNil(stringColor)
    }

    func testThemeBackgroundColor() {
        for theme in SyntaxTheme.allThemes {
            XCTAssertNotNil(theme.background, "Theme \(theme.id) should have a background color")
        }
    }
}
