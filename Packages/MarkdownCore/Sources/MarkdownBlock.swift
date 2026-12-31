// MarkdownBlock - Structured, source-located block model built from swift-markdown
//
// This is the single source of truth for the reader's block/inline structure.
// It replaces the hand-rolled tokenizers that previously lived in the SwiftUI
// viewer, so the viewer and MarkdownCore agree on how markdown is parsed.
//
// The model is deliberately UI-agnostic (no SwiftUI import): inline styling is
// expressed as semantic flags on `InlineRun`, and the view layer maps those to
// fonts/colors. Every block carries its 1-based source line so the viewer can
// keep line numbers, scroll anchors, and per-block translation working.

import Foundation
import Markdown

// MARK: - Inline Run

/// A contiguous run of inline text sharing the same styling.
///
/// `text` is the rendered (marker-free) text; concatenating every run's `text`
/// yields the block's plain text, which the find machinery matches against.
public struct InlineRun: Sendable, Equatable {
    public var text: String
    public var isBold: Bool
    public var isItalic: Bool
    public var isCode: Bool
    public var isStrikethrough: Bool
    public var link: String?
    public var imageSource: String?

    public init(
        text: String,
        isBold: Bool = false,
        isItalic: Bool = false,
        isCode: Bool = false,
        isStrikethrough: Bool = false,
        link: String? = nil,
        imageSource: String? = nil
    ) {
        self.text = text
        self.isBold = isBold
        self.isItalic = isItalic
        self.isCode = isCode
        self.isStrikethrough = isStrikethrough
        self.link = link
        self.imageSource = imageSource
    }
}

public extension Array where Element == InlineRun {
    /// Marker-free plain text of a run sequence (what find/translation operate on).
    var plainText: String {
        map(\.text).joined()
    }
}

// MARK: - Markdown Block

/// Layout is separate from text so translating or highlighting cannot renumber items.
public struct ListMarker: Sendable, Equatable {
    public let line: Int
    public let depth: Int
    public let number: Int?
    public let checked: Bool?

    /// Only match the leading list marker, never a later "[x]" in prose.
    public static func taskIndex(in line: Substring) -> String.Index? {
        let pattern = #"^[ \t>]*(?:[-+*]|[0-9]{1,9}[.)])[ \t]+\[[ xX\t]\](?=[ \t]|$)"#
        guard let match = line.range(of: pattern, options: .regularExpression) else { return nil }
        return line.index(match.upperBound, offsetBy: -2)
    }
}

public enum MarkdownAlignment: Sendable, Equatable {
    case left, center, right
}

/// A renderable block with its source location.
public struct MarkdownBlock: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case heading(level: Int)
        case paragraph
        case codeBlock(language: String?)
        case blockquote
        case unorderedList
        case orderedList
        case table
        case thematicBreak
    }

    /// Index of this block within the parsed document (also its render id).
    public let id: Int
    public let kind: Kind
    /// 1-based line in the (LF-normalized) source where the block begins.
    public let sourceLine: Int

    /// Inline content for heading / paragraph / blockquote blocks.
    public let runs: [InlineRun]
    /// Raw code text for `codeBlock` (fences stripped, no trailing newline).
    public let code: String
    /// One run-sequence per list item (`unorderedList` / `orderedList`).
    public let listItems: [[InlineRun]]
    /// Rows → cells → runs for `table` (row 0 is the header row).
    public let tableRows: [[[InlineRun]]]
    public fileprivate(set) var markers: [ListMarker] = []
    public fileprivate(set) var alignments: [MarkdownAlignment?] = []
    public fileprivate(set) var tableIndex = 0
    public fileprivate(set) var quoteDepth = 0
    public fileprivate(set) var alert: String?
    public fileprivate(set) var indentation = 0

    public init(
        id: Int,
        kind: Kind,
        sourceLine: Int,
        runs: [InlineRun] = [],
        code: String = "",
        listItems: [[InlineRun]] = [],
        tableRows: [[[InlineRun]]] = []
    ) {
        self.id = id
        self.kind = kind
        self.sourceLine = sourceLine
        self.runs = runs
        self.code = code
        self.listItems = listItems
        self.tableRows = tableRows
    }

    public func itemLine(_ index: Int) -> Int {
        markers.indices.contains(index) ? markers[index].line : sourceLine + index
    }

    public func replacingText(runs: [InlineRun]? = nil, items: [[InlineRun]]? = nil,
                              rows: [[[InlineRun]]]? = nil) -> Self {
        var block = Self(id: id, kind: kind, sourceLine: sourceLine, runs: runs ?? self.runs,
                         code: code, listItems: items ?? listItems, tableRows: rows ?? tableRows)
        block.markers = markers
        block.alignments = alignments
        block.tableIndex = tableIndex
        block.indentation = indentation
        block.quoteDepth = quoteDepth
        block.alert = alert
        return block
    }

    /// Marker-free plain text of the block's primary inline content.
    public var plainText: String {
        runs.plainText
    }

    /// Stable SwiftUI/scroll anchor. Headings use their title (matching the
    /// document outline's `"heading-<title>"` scheme) so outline navigation
    /// resolves; every other block anchors to its source line.
    public var anchorID: String {
        switch kind {
        case .heading:
            return "heading-\(plainText)"
        default:
            return "line-\(sourceLine)"
        }
    }

    /// Whether this block's text should be offered to the translator.
    public var isTranslatable: Bool {
        switch kind {
        case .codeBlock, .thematicBreak:
            return false
        case .table:
            return tableRows
                .contains { row in row.contains { !$0.plainText.trimmingCharacters(in: .whitespaces).isEmpty } }
        case .unorderedList, .orderedList:
            return listItems.contains { !$0.plainText.trimmingCharacters(in: .whitespaces).isEmpty }
        default:
            return !plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

// MARK: - Parser

/// Parses markdown into `[MarkdownBlock]` using swift-markdown's AST.
public struct MarkdownBlockParser {
    private let softBreak: String

    /// Parse `content` into top-level blocks.
    ///
    /// Input: LF-normalized markdown/plain text (any length).
    /// Output: blocks in document order, each with a 1-based `sourceLine`.
    public static func parse(_ content: String, format: DocumentFormat = .markdown) -> [MarkdownBlock] {
        MarkdownBlockParser(softBreak: format == .plainText ? "\n" : " ").parseBlocks(content)
    }

    private func parseBlocks(_ content: String) -> [MarkdownBlock] {
        guard !content.isEmpty else { return [] }
        let document = Document(parsing: content, options: [.disableSmartOpts])
        let lines = content.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" })
        var blocks: [MarkdownBlock] = []
        for child in document.children {
            append(child, depth: 0, quotes: 0, lines: lines, into: &blocks)
        }
        // Source-line and block offsets move when prose above a table is edited.
        var tableIndex = 0
        for i in blocks.indices where blocks[i].kind == .table {
            blocks[i].tableIndex = tableIndex
            tableIndex += 1
        }
        return blocks
    }

    // Preserve source order, including nested containers and continuation paragraphs.
    private func append(_ node: Markup, depth: Int, quotes: Int, lines: [Substring],
                               into blocks: inout [MarkdownBlock]) {
        if node is BlockQuote {
            for (index, child) in node.children.enumerated() {
                if index == 0, let paragraph = child as? Paragraph,
                   let label = (paragraph.child(at: 0) as? Markdown.Text)?.string.uppercased(),
                   ["[!NOTE]", "[!TIP]", "[!IMPORTANT]", "[!WARNING]", "[!CAUTION]"].contains(label),
                   paragraph.childCount == 1 || paragraph.child(at: 1) is SoftBreak || paragraph.child(at: 1) is LineBreak {
                    let content = inlineRuns(of: paragraph, skipping: 2)
                    var alert = MarkdownBlock(id: blocks.count, kind: .paragraph,
                                              sourceLine: sourceLine(of: child), runs: content)
                    alert.alert = String(label.dropFirst(2).dropLast()).capitalized
                    alert.quoteDepth = quotes + 1
                    alert.indentation = depth
                    blocks.append(alert)
                    continue
                }
                append(child, depth: depth, quotes: quotes + 1, lines: lines, into: &blocks)
            }
        } else if node is OrderedList || node is UnorderedList {
            let start = (node as? OrderedList).map { Int($0.startIndex) }
            var items: [[InlineRun]] = []
            var markers: [ListMarker] = []
            func flush() {
                guard let first = markers.first else { return }
                var block = MarkdownBlock(id: blocks.count, kind: start == nil ? .unorderedList : .orderedList,
                                          sourceLine: first.line, listItems: items)
                block.markers = markers
                block.quoteDepth = quotes
                block.indentation = depth
                blocks.append(block)
                markers.removeAll()
                items.removeAll()
            }
            for (index, child) in node.children.enumerated() {
                guard let item = child as? ListItem else { continue }
                let line = sourceLine(of: item)
                let first = item.child(at: 0) as? Paragraph
                var content = first.map { inlineRuns(of: $0) } ?? []
                var checked = item.checkbox.map { $0 == .checked }
                // cmark can leave the literal task prefix inside a quoted list.
                if checked == nil, lines.indices.contains(line - 1),
                   let index = ListMarker.taskIndex(in: lines[line - 1]),
                   let text = content.first?.text, !content[0].isCode, content[0].link == nil,
                   let prefix = text.range(of: #"^\[[ xX\t]\](?:[ \t]+|$)"#, options: .regularExpression) {
                    checked = lines[line - 1][index].lowercased() == "x"
                    content[0].text.removeSubrange(prefix)
                    if content[0].text.isEmpty { content.removeFirst() }
                }
                markers.append(ListMarker(line: line, depth: depth, number: start.map { $0 + index }, checked: checked))
                items.append(content)
                for body in item.children.dropFirst(first == nil ? 0 : 1) {
                    flush()
                    append(body, depth: depth + 1, quotes: quotes, lines: lines, into: &blocks)
                }
            }
            flush()
        } else if var block = makeBlock(from: node, id: blocks.count) {
            block.quoteDepth = quotes
            block.indentation = depth
            blocks.append(block)
        }
    }

    private func sourceLine(of markup: Markup) -> Int {
        markup.range?.lowerBound.line ?? 1
    }

    private func makeBlock(from markup: Markup, id: Int) -> MarkdownBlock? {
        let line = sourceLine(of: markup)

        switch markup {
        case let heading as Heading:
            return MarkdownBlock(
                id: id,
                kind: .heading(level: min(heading.level, 6)),
                sourceLine: line,
                runs: inlineRuns(of: heading)
            )

        case let paragraph as Paragraph:
            return MarkdownBlock(
                id: id,
                kind: .paragraph,
                sourceLine: line,
                runs: inlineRuns(of: paragraph)
            )

        case let codeBlock as CodeBlock:
            let language = codeBlock.language?.trimmingCharacters(in: .whitespaces)
            var code = codeBlock.code
            if code.hasSuffix("\n") {
                code.removeLast()
            }
            return MarkdownBlock(
                id: id,
                kind: .codeBlock(language: (language?.isEmpty ?? true) ? nil : language),
                sourceLine: line,
                code: code
            )

        case let table as Table:
            var block = MarkdownBlock(id: id, kind: .table, sourceLine: line, tableRows: tableCellRuns(of: table))
            block.alignments = table.columnAlignments.map { alignment in
                switch alignment {
                case .left: return .left
                case .center: return .center
                case .right: return .right
                case nil: return nil
                }
            }
            return block

        case is ThematicBreak:
            return MarkdownBlock(id: id, kind: .thematicBreak, sourceLine: line)

        case let html as HTMLBlock:
            // Render raw HTML blocks as plain paragraph text (the reader does not
            // execute HTML). Keeps otherwise-invisible content visible.
            let text = html.rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.hasPrefix("<!--"), text.hasSuffix("-->") { return nil }
            guard !text.isEmpty else { return nil }
            return MarkdownBlock(id: id, kind: .paragraph, sourceLine: line, runs: [InlineRun(text: text)])

        default:
            // Fallback: treat any other block as a paragraph of its plain text.
            let text = (markup as? BlockMarkup).map { plainText(of: $0) } ?? ""
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return MarkdownBlock(id: id, kind: .paragraph, sourceLine: line, runs: [InlineRun(text: text)])
        }
    }

    // MARK: Inline extraction

    /// Runs for a single inline-containing block (heading / paragraph).
    private func inlineRuns(of markup: Markup, skipping: Int = 0) -> [InlineRun] {
        var runs: [InlineRun] = []
        for child in markup.children.dropFirst(skipping) {
            appendRuns(
                from: child,
                into: &runs,
                bold: false,
                italic: false,
                code: false,
                strike: false,
                link: nil
            )
        }
        return coalesce(runs).flatMap { detectLinks(in: $0) }
    }

    // swift-markdown parses explicit links but doesn't enable GFM bare autolinks.
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    private func detectLinks(in run: InlineRun) -> [InlineRun] {
        guard !run.isCode, run.link == nil, run.imageSource == nil,
              run.text.contains(".") || run.text.contains("@"), let detector = Self.detector else { return [run] }
        var parts: [InlineRun] = []
        var cursor = run.text.startIndex
        let text = run.text
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text), let url = match.url,
                  let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) else { continue }
            let label = String(text[range])
            guard scheme == "mailto" || label.lowercased().hasPrefix("www.") || label.contains("://") else { continue }
            if cursor < range.lowerBound {
                var prefix = run
                prefix.text = String(text[cursor..<range.lowerBound])
                parts.append(prefix)
            }
            var link = run
            link.text = label
            link.link = url.absoluteString
            parts.append(link)
            cursor = range.upperBound
        }
        guard !parts.isEmpty else { return [run] }
        if cursor < text.endIndex {
            var suffix = run
            suffix.text = String(text[cursor...])
            parts.append(suffix)
        }
        return parts
    }

    private func tableCellRuns(of table: Table) -> [[[InlineRun]]] {
        var rows: [[[InlineRun]]] = []
        rows.append(table.head.cells.map { inlineRuns(of: $0) })
        for row in table.body.rows {
            rows.append(row.cells.map { inlineRuns(of: $0) })
        }
        return rows
    }

    /// Depth-first inline walk, accumulating styling from wrapping markup.
    private func appendRuns(
        from markup: Markup,
        into runs: inout [InlineRun],
        bold: Bool,
        italic: Bool,
        code: Bool,
        strike: Bool,
        link: String?
    ) {
        switch markup {
        case let text as Markdown.Text:
            runs.append(InlineRun(
                text: text.string,
                isBold: bold,
                isItalic: italic,
                isCode: code,
                isStrikethrough: strike,
                link: link
            ))
        case let inlineCode as InlineCode:
            runs.append(InlineRun(
                text: inlineCode.code,
                isBold: bold,
                isItalic: italic,
                isCode: true,
                isStrikethrough: strike,
                link: link
            ))
        case let inlineHTML as InlineHTML:
            let html = inlineHTML.rawHTML
            if html.lowercased().range(of: #"^<br\s*/?>$"#, options: .regularExpression) != nil {
                runs.append(InlineRun(text: "\n"))
            } else if !html.hasPrefix("<!--") {
                runs.append(InlineRun(text: html, isBold: bold, isItalic: italic, link: link))
            }
        case is SoftBreak:
            runs.append(InlineRun(text: softBreak, isBold: bold, isItalic: italic, isStrikethrough: strike, link: link))
        case is LineBreak:
            runs.append(InlineRun(text: "\n"))
        case let emphasis as Emphasis:
            for child in emphasis.children {
                appendRuns(
                    from: child,
                    into: &runs,
                    bold: bold,
                    italic: true,
                    code: code,
                    strike: strike,
                    link: link
                )
            }
        case let strong as Strong:
            for child in strong.children {
                appendRuns(
                    from: child,
                    into: &runs,
                    bold: true,
                    italic: italic,
                    code: code,
                    strike: strike,
                    link: link
                )
            }
        case let strikethrough as Strikethrough:
            for child in strikethrough.children {
                appendRuns(
                    from: child,
                    into: &runs,
                    bold: bold,
                    italic: italic,
                    code: code,
                    strike: true,
                    link: link
                )
            }
        case let anchor as Link:
            let destination = anchor.destination ?? link
            for child in anchor.children {
                appendRuns(
                    from: child,
                    into: &runs,
                    bold: bold,
                    italic: italic,
                    code: code,
                    strike: strike,
                    link: destination
                )
            }
        case let image as Image:
            let alt = image.plainText
            runs.append(InlineRun(text: alt.isEmpty ? "Image" : alt, isBold: bold,
                                  isItalic: italic, isStrikethrough: strike, link: link, imageSource: image.source))
        default:
            for child in markup.children {
                appendRuns(
                    from: child,
                    into: &runs,
                    bold: bold,
                    italic: italic,
                    code: code,
                    strike: strike,
                    link: link
                )
            }
        }
    }

    /// Merges adjacent runs that share identical styling (keeps output compact
    /// and deterministic for tests).
    private func coalesce(_ runs: [InlineRun]) -> [InlineRun] {
        var result: [InlineRun] = []
        for run in runs where !run.text.isEmpty {
            if var last = result.last,
               last.isBold == run.isBold, last.isItalic == run.isItalic,
               last.isCode == run.isCode, last.isStrikethrough == run.isStrikethrough,
               last.link == run.link, last.imageSource == nil, run.imageSource == nil {
                last.text += run.text
                result[result.count - 1] = last
            } else {
                result.append(run)
            }
        }
        return result
    }

    private func plainText(of markup: Markup) -> String {
        if let text = markup as? Markdown.Text {
            return text.string
        }
        return markup.children.map { plainText(of: $0) }.joined()
    }
}
