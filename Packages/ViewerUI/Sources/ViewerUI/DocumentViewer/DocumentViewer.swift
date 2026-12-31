// DocumentViewer - Main markdown content display component
//
// Renders parsed markdown with proper formatting: headings, bold, italic,
// code blocks, lists, blockquotes, and links. Supports line numbers,
// alternating line shading, and scroll-to-heading navigation.
//
// Parsing is delegated to `MarkdownCore.MarkdownBlockParser` (swift-markdown),
// so this viewer and the core engine share one parser rather than each carrying
// their own. The view converts the resulting `MarkdownBlock`/`InlineRun` model
// into SwiftUI text, and layers per-pane find highlighting, line numbers,
// scroll anchors, and whole-document translation on top of it.

import MarkdownCore
import Settings
import SwiftUI

#if os(macOS)
    import CryptoKit
    import _Translation_SwiftUI
    import Translation
#endif

/// Main document viewer component
public struct DocumentViewer: View {
    @Environment(AppStateCoordinator.self) private var coordinator
    @Environment(\.themeManager) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.markdownImageDocument) private var imageDocument

    #if os(macOS)
        @State private var translationConfiguration: TranslationSession.Configuration?
        @State private var translationState = DocumentTranslationState()
        @State private var translationCache = TranslationCache()
        @State private var activeTranslationSession: TranslationSession?
        @State private var translationRequestID = UUID()
    #endif

    // MARK: - Content Find State

    /// A rendered leaf (block, list item, or table cell) that contains find matches.
    private struct FindSegment {
        let id: String // stable segment ID, matching the leaf's `segID`
        let anchorID: String // scroll target (the block's anchor)
        let start: Int // global index of this segment's first match
        let count: Int // number of matches in this segment
    }

    /// Segments (with matches) in document order, for count + navigation + scroll.
    @State private var findSegments: [FindSegment] = []
    /// Segment ID of the current match's leaf, so that leaf can emphasize it.
    @State private var findCurrentSegID: String?
    /// Index of the current match within its segment.
    @State private var findCurrentLocal = 0
    /// Anchor to scroll to for the current match.
    @State private var findScrollAnchor: String?

    public init() {}

    public var body: some View {
        Group {
            if coordinator.documentState.isLoading {
                loadingView
            } else if let error = coordinator.documentState.parseError {
                errorView(error)
            } else if coordinator.documentState.isCompareMode {
                compareView
            } else if coordinator.documentState.currentDocument != nil {
                documentContentView
            } else {
                emptyView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(macOS)
        .onChange(of: coordinator.documentState.currentDocument?.id) { _, _ in
            resetTranslation()
        }
        #endif
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.5)
            Text("Loading document...").font(.headline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Error

    private func errorView(_ error: Error) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle").font(.system(size: 48)).foregroundStyle(.red)
            Text("Failed to Load Document").font(.title2).fontWeight(.semibold)
            Text(error.localizedDescription)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button("Try Again") { Task { await coordinator.refreshDocument() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Document Content

    @ViewBuilder private var documentContentView: some View {
        if let document = coordinator.documentState.currentDocument {
            switch document.format {
            case .html:
                #if os(macOS)
                    HTMLPreviewView(
                        html: document.content,
                        baseURL: document.reference.url.deletingLastPathComponent()
                    )
                #else
                    structuredTextContentView(document.content)
                #endif
            case .json, .xml:
                structuredTextContentView(document.content)
            case .latex:
                LaTeXPreviewView(content: document.content)
            case .sourceCode:
                CodeViewerView()
            case .markdown, .plainText:
                // TranslationSession is lifecycle-bound to this subtree. A document
                // identity prevents SwiftUI from reusing the completed first session
                // when a second document is opened.
                markdownDocumentContent
                    .environment(\.markdownImageDocument, document.reference.url)
                    .environment(\.tableDocumentID, document.id)
                    .id("translation-document-\(document.id.uuidString)")
            }
        }
    }

    private var markdownDocumentContent: some View {
        withContentFindBar {
            VStack(spacing: 0) {
                #if os(macOS)
                    translationToolbar
                    Divider()
                #endif

                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        formattedContent
                            .padding(.horizontal, 32)
                            .padding(.vertical, 24)
                    }
                    .background(themeManager.color(for: .background))
                    .environment(\.openURL, OpenURLAction { url in
                        if url.scheme == nil, let fragment = url.fragment {
                            let slug = fragment.removingPercentEncoding ?? fragment
                            let headings = parseBlocks(coordinator.readerSource)
                            if let target = headings.first(where: {
                                guard case .heading = $0.kind else { return false }
                                return $0.plainText.lowercased().replacingOccurrences(of: " ", with: "-") == slug.lowercased()
                            }) {
                                proxy.scrollTo(target.anchorID, anchor: .top)
                            }
                            return .handled
                        }
                        return .systemAction
                    })
                    .onChange(of: coordinator.documentState.scrollToHeadingID) { _, headingID in
                        if let headingID {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                proxy.scrollTo(headingID, anchor: .top)
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                coordinator.documentState.scrollToHeadingID = nil
                            }
                        }
                    }
                    .onChange(of: coordinator.documentState.focusedLine) { _, line in
                        guard let line,
                              let anchor = contentLineAnchor(for: line) else { return }
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(anchor, anchor: .center)
                        }
                    }
                    .onChange(of: findScrollAnchor) { _, anchor in
                        if let anchor {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                proxy.scrollTo(anchor, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        #if os(macOS)
        .onChange(of: coordinator.readerSource) { _, _ in
            if translationState.isShowingChinese || translationState.isTranslating { resetTranslation() }
        }
        .onChange(of: translationState.isShowingChinese) { _, _ in recomputeContentFind() }
        .onChange(of: translationState.isTranslating) { _, _ in recomputeContentFind() }
        .translationTask(translationConfiguration) { session in
            await translateDocument(using: session)
        }
        #endif
    }

    private func structuredTextContentView(_ content: String) -> some View {
        withContentFindBar {
            ScrollView([.horizontal, .vertical]) {
                Text(findHighlightedPlain(content, segID: "structured"))
                    .font(.system(
                        size: 13 * themeManager.fontSizeMultiplier,
                        design: .monospaced
                    ))
                    .foregroundStyle(themeManager.color(for: .primary))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(24)
            }
            .background(themeManager.color(for: .background))
        }
    }

    #if os(macOS)
        private var translationToolbar: some View {
            HStack(spacing: 10) {
                Label(
                    translationState.isShowingChinese ? "Chinese Translation" : "English",
                    systemImage: translationState.isShowingChinese ? "character.bubble.fill" : "doc.text"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if translationState.isTranslating {
                    ProgressView()
                        .controlSize(.small)
                    Text(translationState.progressText ?? "Preparing translation…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let translationError = translationState.errorMessage {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(translationError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(translationError)
                }

                Spacer()

                Button {
                    if translationState.isTranslating {
                        cancelTranslation()
                    } else {
                        toggleTranslation()
                    }
                } label: {
                    Label(
                        translationState.isTranslating
                            ? "Cancel"
                            : (translationState.isShowingChinese ? "Show English" : "Translate to Chinese"),
                        systemImage: translationState.isTranslating
                            ? "xmark"
                            : (translationState.isShowingChinese ? "arrow.uturn.backward" : "character.bubble")
                    )
                }
                .buttonStyle(.bordered)
                .help(translationState.isShowingChinese
                    ? "Turn off translation and show the English document"
                    : "Translate the whole document to Simplified Chinese")
                .accessibilityLabel(translationState.isShowingChinese
                    ? "Turn off translation and show English"
                    : "Translate whole document to Chinese")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }

        private func toggleTranslation() {
            guard translationState.toggle() == .startTranslation else { return }
            let content = coordinator.readerSource
            guard coordinator.documentState.currentDocument != nil else {
                translationState.fail(with: "No document is available to translate.")
                return
            }

            let cacheKey = translationCacheKey(for: content)
            if let cached = translationCache.load(for: cacheKey) {
                translationState.showCachedTranslation(cached)
                return
            }

            let requestID = UUID()
            translationRequestID = requestID
            Task { @MainActor in
                let availability = LanguageAvailability()
                let source = Locale.Language(identifier: "en")
                let target = Locale.Language(identifier: "zh-Hans")
                let status = await availability.status(from: source, to: target)

                guard requestID == translationRequestID else { return }

                guard status != .unsupported else {
                    translationState.fail(with: "English to Simplified Chinese is not available on this Mac.")
                    return
                }

                if #available(macOS 26.4, *) {
                    translationConfiguration = TranslationSession.Configuration(
                        source: source,
                        target: target,
                        preferredStrategy: .lowLatency
                    )
                } else {
                    translationConfiguration = TranslationSession.Configuration(
                        source: source,
                        target: target
                    )
                }
            }
        }

        private func cancelTranslation() {
            translationRequestID = UUID()
            if #available(macOS 26.0, *) {
                activeTranslationSession?.cancel()
            }
            translationConfiguration?.invalidate()
            translationConfiguration = nil
            activeTranslationSession = nil
            translationState.cancel()
        }

        @MainActor
        private func translateDocument(using session: TranslationSession) async {
            let requestID = translationRequestID
            let content = coordinator.readerSource
            guard coordinator.documentState.currentDocument != nil else {
                translationState.fail(with: "No document is available to translate.")
                return
            }

            let requests = parseBlocks(content).flatMap { block in
                translationUnits(in: block).map { unit in
                    TranslationSession.Request(sourceText: unit.text, clientIdentifier: unit.key)
                }
            }

            guard !requests.isEmpty else {
                translationState.fail(with: "There is no translatable text in this document.")
                return
            }

            translationState.beginTranslation(totalBlockCount: requests.count)
            activeTranslationSession = session
            defer {
                if requestID == translationRequestID {
                    activeTranslationSession = nil
                }
            }

            do {
                var translatedBlocks: [String: String] = [:]
                for try await response in session.translate(batch: requests) {
                    guard requestID == translationRequestID else { return }
                    guard let key = response.clientIdentifier, !key.isEmpty else { continue }
                    translatedBlocks[key] = response.targetText
                    translationState.translatedBlockArrived(key: key, text: response.targetText)
                }

                guard requestID == translationRequestID else { return }

                guard !translatedBlocks.isEmpty else {
                    translationState.fail(with: "The translation returned no results.")
                    return
                }

                translationCache.save(translatedBlocks, for: translationCacheKey(for: content))
                translationState.complete(with: translatedBlocks)
            } catch is CancellationError {
                if requestID == translationRequestID {
                    translationState.cancel()
                }
            } catch {
                if requestID == translationRequestID {
                    translationState.fail(with: error.localizedDescription)
                }
            }
        }

        private func resetTranslation() {
            translationRequestID = UUID()
            if #available(macOS 26.0, *) {
                activeTranslationSession?.cancel()
            }
            translationConfiguration = nil
            activeTranslationSession = nil
            translationState.reset()
        }

        private func translationCacheKey(for content: String) -> String {
            let input = "en\u{1F}zh-Hans\u{1F}\(content)"
            return SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
        }

        /// The keyed pieces of text a block offers to the translator.
        ///
        /// Most blocks contribute a single unit. Tables contribute one unit per
        /// cell so the translated text can be put back into the same grid
        /// position; a whole-table request would come back as prose and lose the
        /// row/column structure. Code blocks and thematic breaks contribute none.
        private func translationUnits(in block: MarkdownBlock) -> [(key: String, text: String)] {
            switch block.kind {
            case .codeBlock, .thematicBreak:
                return []

            case .table:
                var units: [(key: String, text: String)] = []
                for (rowIndex, row) in block.tableRows.enumerated() {
                    for (columnIndex, cell) in row.enumerated() {
                        let text = cell.plainText
                        // Skip cells with no letters (numbers, dates, currency,
                        // "—"): translating them is a no-op at best and can
                        // reformat the value at worst.
                        guard text.rangeOfCharacter(from: .letters) != nil else { continue }
                        units.append((
                            key: TranslationKey.tableCell(
                                id: block.id,
                                row: rowIndex,
                                column: columnIndex
                            ),
                            text: text
                        ))
                    }
                }
                return units

            case .unorderedList, .orderedList:
                return block.listItems.enumerated().compactMap { index, item in
                    guard !item.plainText.isEmpty else { return nil }
                    return ("b\(block.id)-item-\(index)", item.plainText)
                }

            default:
                let text = block.plainText
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
                return [(key: TranslationKey.block(id: block.id), text: text)]
            }
        }
    #endif

    /// Applies an active Chinese translation to a block by substituting its text.
    ///
    /// Mirrors `translationUnits(in:)`: prose is translated by block, lists by
    /// item, and tables cell by cell (each cell keeps
    /// its English text until its own translation arrives), and code blocks and
    /// thematic breaks are always left in the source language.
    private func displayedBlock(_ block: MarkdownBlock) -> MarkdownBlock {
        #if os(macOS)
            guard translationState.isShowingChinese else { return block }

            switch block.kind {
            case .codeBlock, .thematicBreak:
                return block

            case .table:
                var didTranslateAnyCell = false
                var rows: [[[InlineRun]]] = []
                rows.reserveCapacity(block.tableRows.count)
                for (rowIndex, row) in block.tableRows.enumerated() {
                    var cells: [[InlineRun]] = []
                    cells.reserveCapacity(row.count)
                    for (columnIndex, cell) in row.enumerated() {
                        let key = TranslationKey.tableCell(
                            id: block.id,
                            row: rowIndex,
                            column: columnIndex
                        )
                        if let translated = translationState.translatedBlocks[key] {
                            cells.append([InlineRun(text: translated)])
                            didTranslateAnyCell = true
                        } else {
                            cells.append(cell)
                        }
                    }
                    rows.append(cells)
                }
                guard didTranslateAnyCell else { return block }
                return block.replacingText(rows: rows)

            case .unorderedList, .orderedList:
                let items = block.listItems.enumerated().map { index, item in
                    guard let text = translationState.translatedBlocks["b\(block.id)-item-\(index)"] else { return item }
                    return [InlineRun(text: text)]
                }
                return block.replacingText(items: items)

            default:
                guard let translated = translationState
                    .translatedBlocks[TranslationKey.block(id: block.id)] else { return block }
                return block.replacingText(runs: [InlineRun(text: translated)])
            }
        #else
            return block
        #endif
    }

    /// Renders the markdown content with proper formatting
    private var formattedContent: some View {
        let rawContent = coordinator.readerSource
        let blocks = parseBlocks(rawContent)
        let showNumbers = coordinator.uiState.showLineNumbers

        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                let nextSourceLine = index + 1 < blocks.count ? blocks[index + 1].sourceLine : nil
                blockView(
                    displayedBlock(block),
                    showNumbers: showNumbers,
                    nextBlockSourceLine: nextSourceLine
                )
            }
        }
    }

    #if os(macOS)
    /// Builds NSAttributedString for the entire document (for NSTextView)
    private func buildFullDocumentNSAttributedString(blocks: [MarkdownBlock]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let defaultFont = NSFont.systemFont(ofSize: 15 * themeManager.fontSizeMultiplier)
        let primaryColor = NSColor(themeManager.color(for: .primary))

        for (index, block) in blocks.enumerated() {
            let displayBlock = displayedBlock(block)
            let segID = "seg-\(block.id)"

            switch displayBlock.kind {
            case let .heading(level):
                result.append(buildHeadingNSAttributed(displayBlock.runs, level: level, segID: segID))
            case .paragraph:
                result.append(buildParagraphNSAttributed(displayBlock.runs, segID: segID))
            case let .codeBlock(language):
                result.append(buildCodeBlockNSAttributed(displayBlock.code, language: language, segID: segID))
            case .blockquote:
                result.append(buildBlockquoteNSAttributed(displayBlock.runs, segID: segID))
            case .unorderedList:
                result.append(buildListNSAttributed(displayBlock.listItems, ordered: false, blockID: block.id))
            case .orderedList:
                result.append(buildListNSAttributed(displayBlock.listItems, ordered: true, blockID: block.id))
            case .table:
                result.append(buildTableNSAttributed(displayBlock.tableRows, blockID: block.id))
            case .thematicBreak:
                let hr = NSMutableAttributedString(string: "───────────────────────────────────────\n\n")
                hr.addAttribute(.foregroundColor, value: NSColor.separatorColor, range: NSRange(location: 0, length: hr.length))
                result.append(hr)
            }
        }

        return result
    }

    private func buildHeadingNSAttributed(_ runs: [InlineRun], level: Int, segID: String) -> NSAttributedString {
        let fontSize: CGFloat = switch level {
        case 1: 28
        case 2: 24
        case 3: 20
        case 4: 17
        case 5: 15
        default: 14
        }
        let weight: NSFont.Weight = level <= 2 ? .bold : .semibold
        let font = NSFont.systemFont(ofSize: fontSize * themeManager.fontSizeMultiplier, weight: weight)

        let result = buildRunsNSAttributed(runs, baseFont: font, segID: segID)
        result.append(NSAttributedString(string: "\n\n"))
        return result
    }

    private func buildParagraphNSAttributed(_ runs: [InlineRun], segID: String) -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: 15 * themeManager.fontSizeMultiplier)
        let result = buildRunsNSAttributed(runs, baseFont: font, segID: segID)
        result.append(NSAttributedString(string: "\n\n"))
        return result
    }

    private func buildCodeBlockNSAttributed(_ code: String, language: String?, segID: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let codeFont = NSFont.monospacedSystemFont(ofSize: 13 * themeManager.fontSizeMultiplier, weight: .regular)
        let primaryColor = NSColor(themeManager.color(for: .primary))

        if let lang = language, !lang.isEmpty {
            let langAttr = NSMutableAttributedString(string: "[\(lang)]\n")
            langAttr.addAttributes([
                .font: NSFont.monospacedSystemFont(ofSize: 11 * themeManager.fontSizeMultiplier, weight: .medium),
                .foregroundColor: NSColor.secondaryLabelColor
            ], range: NSRange(location: 0, length: langAttr.length))
            result.append(langAttr)
        }

        let codeAttr = NSMutableAttributedString(string: code)
        codeAttr.addAttributes([
            .font: codeFont,
            .foregroundColor: primaryColor,
            .backgroundColor: NSColor.gray.withAlphaComponent(0.08)
        ], range: NSRange(location: 0, length: codeAttr.length))
        result.append(codeAttr)
        result.append(NSAttributedString(string: "\n\n"))

        return result
    }

    private func buildBlockquoteNSAttributed(_ runs: [InlineRun], segID: String) -> NSAttributedString {
        let result = NSMutableAttributedString(string: "│ ")
        result.addAttributes([
            .foregroundColor: NSColor.controlAccentColor.withAlphaComponent(0.6),
            .font: NSFont.systemFont(ofSize: 15 * themeManager.fontSizeMultiplier)
        ], range: NSRange(location: 0, length: result.length))

        let font = NSFont.systemFont(ofSize: 15 * themeManager.fontSizeMultiplier)
        let italicFont = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
        let contentAttr = buildRunsNSAttributed(runs, baseFont: italicFont, segID: segID)
        contentAttr.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: NSRange(location: 0, length: contentAttr.length))
        result.append(contentAttr)
        result.append(NSAttributedString(string: "\n\n"))

        return result
    }

    private func buildListNSAttributed(_ items: [[InlineRun]], ordered: Bool, blockID: Int) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let font = NSFont.systemFont(ofSize: 15 * themeManager.fontSizeMultiplier)
        let primaryColor = NSColor(themeManager.color(for: .primary))

        for (index, item) in items.enumerated() {
            let segID = "seg-\(blockID)-\(index)"
            let bullet = ordered ? "\(index + 1). " : "• "

            let bulletAttr = NSMutableAttributedString(string: bullet)
            bulletAttr.addAttributes([
                .font: font,
                .foregroundColor: NSColor.secondaryLabelColor
            ], range: NSRange(location: 0, length: bulletAttr.length))
            result.append(bulletAttr)

            let itemAttr = buildRunsNSAttributed(item, baseFont: font, segID: segID)
            itemAttr.addAttribute(.foregroundColor, value: primaryColor, range: NSRange(location: 0, length: itemAttr.length))
            result.append(itemAttr)
            result.append(NSAttributedString(string: "\n"))
        }

        result.append(NSAttributedString(string: "\n"))
        return result
    }

    private func buildTableNSAttributed(_ rows: [[[InlineRun]]], blockID: Int) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let font = NSFont.systemFont(ofSize: 14 * themeManager.fontSizeMultiplier)
        let boldFont = NSFont.systemFont(ofSize: 14 * themeManager.fontSizeMultiplier, weight: .semibold)
        let primaryColor = NSColor(themeManager.color(for: .primary))

        for (rowIndex, row) in rows.enumerated() {
            let isHeader = rowIndex == 0

            for (colIndex, cell) in row.enumerated() {
                let segID = "seg-\(blockID)-r\(rowIndex)-c\(colIndex)"

                if colIndex > 0 {
                    result.append(NSAttributedString(string: " │ "))
                }

                let cellAttr = buildRunsNSAttributed(cell, baseFont: isHeader ? boldFont : font, segID: segID)
                cellAttr.addAttribute(.foregroundColor, value: primaryColor, range: NSRange(location: 0, length: cellAttr.length))
                result.append(cellAttr)
            }

            result.append(NSAttributedString(string: "\n"))

            if isHeader && rows.count > 1 {
                let separator = String(repeating: "─", count: 40)
                result.append(NSAttributedString(string: "\(separator)\n"))
            }
        }

        result.append(NSAttributedString(string: "\n"))
        return result
    }

    private func buildRunsNSAttributed(_ runs: [InlineRun], baseFont: NSFont, segID: String) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        let primaryColor = NSColor(themeManager.color(for: .primary))

        for run in runs {
            var font = baseFont

            if run.isBold && run.isItalic {
                font = NSFontManager.shared.convert(font, toHaveTrait: [.boldFontMask, .italicFontMask])
            } else if run.isBold {
                font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
            } else if run.isItalic {
                font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            }

            if run.isCode {
                font = NSFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular)
            }

            var attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: primaryColor
            ]

            if run.isCode {
                attributes[.backgroundColor] = NSColor.gray.withAlphaComponent(0.12)
            }

            if run.isStrikethrough {
                attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }

            if let link = run.link, let url = URL(string: link) {
                attributes[.foregroundColor] = NSColor.linkColor
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attributes[.link] = url
            }

            result.append(NSAttributedString(string: run.text, attributes: attributes))
        }

        return result
    }
    #endif

    /// Finds the rendered row anchor corresponding to a source-editor line.
    private func contentLineAnchor(for line: Int) -> String? {
        let blocks = parseBlocks(coordinator.readerSource)
        guard let sourceLine = ContentLineSynchronizer.renderedAnchorLine(for: line, in: blocks) else {
            return nil
        }
        return "content-line-\(sourceLine)"
    }

    // MARK: - Block Rendering

    @ViewBuilder
    private func blockView(
        _ block: MarkdownBlock,
        showNumbers: Bool,
        nextBlockSourceLine: Int? = nil
    ) -> some View {
        let tint: Color = switch block.alert {
        case "Tip": .green
        case "Important": .purple
        case "Warning": .orange
        case "Caution": .red
        default: .accentColor
        }
        HStack(alignment: .top, spacing: 10) {
            ForEach(0..<min(block.quoteDepth, 12), id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2)
                    .fill(tint.opacity(0.7))
                    .frame(width: 3)
            }
            switch block.kind {
            case .unorderedList, .orderedList:
                listBlockView(block, showNumbers: showNumbers)
            case .table:
                tableBlockView(block, showNumbers: showNumbers)
            default:
                VStack(alignment: .leading, spacing: 2) {
                    if let alert = block.alert {
                        Label(alert, systemImage: alert == "Warning" || alert == "Caution"
                              ? "exclamationmark.triangle" : "info.circle")
                            .font(.headline).foregroundStyle(tint).padding(.leading, 8)
                    }
                    singleBlockRow(block, showNumbers: showNumbers, nextBlockSourceLine: nextBlockSourceLine)
                }
            }
        }
        .padding(.leading, CGFloat(min(block.indentation, 12)) * 24)
    }

    private func singleBlockRow(
        _ block: MarkdownBlock,
        showNumbers: Bool,
        nextBlockSourceLine: Int?
    ) -> some View {
        let isFocused = ContentLineSynchronizer.contains(
            focusedLine: coordinator.documentState.focusedLine,
            blockSourceLine: block.sourceLine,
            nextBlockSourceLine: nextBlockSourceLine
        )

        return HStack(alignment: .top, spacing: 0) {
            if showNumbers {
                Text("\(block.sourceLine)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(isFocused
                        ? Color.accentColor
                        : Color.gray.opacity(0.4))
                    .frame(width: 36, alignment: .trailing)
                    .padding(.trailing, 8)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        coordinator.documentState.focusedLine = block.sourceLine
                    }
            }

            blockContent(block)
                .id(block.anchorID)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(
            isFocused
                ? Color.accentColor.opacity(0.12)
                : (block.id % 2 == 0 ? Color.clear : Color.gray.opacity(0.04))
        )
        .id("content-line-\(block.sourceLine)")
    }

    /// Renders each list item as its own row with individual line shading
    private func listBlockView(_ block: MarkdownBlock, showNumbers: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(block.listItems.enumerated()), id: \.offset) { itemIdx, item in
                let lineNum = block.itemLine(itemIdx)
                let marker = block.markers[itemIdx]
                let rowIndex = block.id + itemIdx
                HStack(alignment: .top, spacing: 0) {
                    if showNumbers {
                        Text("\(lineNum)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(coordinator.documentState.focusedLine == lineNum
                                ? Color.accentColor
                                : Color.gray.opacity(0.4))
                            .frame(width: 36, alignment: .trailing)
                            .padding(.trailing, 8)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                coordinator.documentState.focusedLine = lineNum
                            }
                    }

                    HStack(alignment: .top, spacing: 8) {
                        if let number = marker.number {
                            Text("\(number).")
                                .font(.system(size: 15 * themeManager.fontSizeMultiplier))
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 24, alignment: .trailing)
                        }
                        if let checked = marker.checked, let document = coordinator.documentState.currentDocument {
                            Toggle(item.plainText, isOn: Binding(
                                get: { checked },
                                set: { coordinator.setTask($0, at: marker, in: document.id) }
                            ))
                            #if os(macOS)
                            .toggleStyle(.checkbox)
                            #endif
                            .labelsHidden()
                            .accessibilityLabel("Task: \(item.plainText)")
                            .disabled(coordinator.documentState.isCompareMode || document.format != .markdown)
                        } else if marker.number == nil {
                            Text("•").foregroundStyle(.secondary).frame(width: 16)
                        }
                        Text(attributed(item, segID: "seg-\(block.id)-\(itemIdx)"))
                            .font(.system(size: 15 * themeManager.fontSizeMultiplier))
                            .foregroundStyle(themeManager.color(for: .primary))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.leading, 8)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    coordinator.documentState.focusedLine == lineNum
                        ? Color.accentColor.opacity(0.12)
                        : (rowIndex % 2 == 0 ? Color.clear : Color.gray.opacity(0.04))
                )
                .id("content-line-\(lineNum)")
            }
        }
    }

    @ViewBuilder
    private func blockContent(_ block: MarkdownBlock) -> some View {
        let segID = "seg-\(block.id)"
        switch block.kind {
        case let .heading(level):
            headingView(block.runs, level: level, segID: segID)
        case let .codeBlock(language):
            codeBlockView(block.code, language: language, segID: segID)
        case .blockquote:
            blockquoteView(block.runs, segID: segID)
        case .thematicBreak:
            Divider().padding(.vertical, 12)
        case .paragraph:
            paragraphView(block.runs, segID: segID)
        default:
            // Lists and tables are routed to their own multi-row renderers in
            // `blockView`; this branch is unreachable for them.
            EmptyView()
        }
    }

    // MARK: - Heading

    private func headingView(_ runs: [InlineRun], level: Int, segID: String? = nil) -> some View {
        let fontSize: CGFloat = switch level {
        case 1: 28
        case 2: 24
        case 3: 20
        case 4: 17
        case 5: 15
        default: 14
        }
        let weight: Font.Weight = level <= 2 ? .bold : .semibold
        let topPad: CGFloat = level == 1 ? 20 : (level == 2 ? 16 : 12)

        return Text(attributed(runs, segID: segID))
            .font(.system(size: fontSize * themeManager.fontSizeMultiplier, weight: weight))
            .accessibilityAddTraits(.isHeader)
            .foregroundStyle(themeManager.color(for: .primary))
            .padding(.top, topPad)
            .padding(.bottom, 6)
            .textSelection(.enabled)
    }

    // MARK: - Paragraph

    @ViewBuilder
    private func paragraphView(_ runs: [InlineRun], segID: String? = nil) -> some View {
        #if os(macOS)
        if runs.count == 1, let run = runs.first, let source = run.imageSource,
           !coordinator.contentFind.isVisible {
            let picture = MarkdownImage(source: source, alt: run.text, document: imageDocument)
                .padding(.vertical, 6)
            if let link = run.link, let url = URL(string: link),
               ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
                Link(destination: url) { picture }
            } else {
                picture
            }
        } else {
            paragraphText(runs, segID: segID)
        }
        #else
        paragraphText(runs, segID: segID)
        #endif
    }

    private func paragraphText(_ runs: [InlineRun], segID: String?) -> some View {
        // Rendered as a single Text (newlines preserved) so the whole paragraph is one
        // find segment; per-line splitting would fragment match indexing.
        Text(attributed(runs, segID: segID))
            .font(.system(size: 15 * themeManager.fontSizeMultiplier))
            .lineSpacing(4 * themeManager.lineSpacingMultiplier)
            .foregroundStyle(themeManager.color(for: .primary))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
    }

    // MARK: - Code Block

    private func highlightedCode(_ text: String, language: String?, segID: String?) -> AttributedString {
        var result = AttributedString(text)
        #if os(macOS)
        if text.utf8.count <= 64_000, let name = language?.split(whereSeparator: \.isWhitespace).first?.lowercased(),
           let syntax = ProgrammingLanguage.allCases.first(where: {
               $0.rawValue.lowercased() == name || $0.fileExtensions.contains(name)
           }) {
            result = SyntaxHighlighter.shared.highlightToAttributedString(
                code: text, language: syntax, theme: colorScheme == .dark ? .githubDark : .github,
                fontSize: 13 * themeManager.fontSizeMultiplier)
        }
        #endif
        if let segID { applyContentFindHighlight(&result, segID: segID) }
        return result
    }

    private func codeBlockView(_ text: String, language: String?, segID: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let lang = language, !lang.isEmpty {
                Text(lang)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }

            Text(highlightedCode(text, language: language, segID: segID))
                .font(.system(size: 13 * themeManager.fontSizeMultiplier, design: .monospaced))
                .foregroundStyle(themeManager.color(for: .primary))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .background(Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.15), lineWidth: 1))
        .padding(.vertical, 6)
    }

    // MARK: - Blockquote

    private func blockquoteView(_ runs: [InlineRun], segID: String? = nil) -> some View {
        HStack(alignment: .top, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.accentColor.opacity(0.6))
                .frame(width: 4)

            Text(attributed(runs, segID: segID))
                .font(.system(size: 15 * themeManager.fontSizeMultiplier))
                .italic()
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .padding(.vertical, 4)
                .textSelection(.enabled)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Table

    private func tableBlockView(_ block: MarkdownBlock, showNumbers: Bool) -> some View {
        let rows = block.tableRows.enumerated().map { row, cells in
            cells.enumerated().map { column, runs in
                attributed(runs, segID: "seg-\(block.id)-r\(row)-c\(column)")
            }
        }
        return ResizableMarkdownTable(
            rows: rows,
            alignments: block.alignments,
            sourceLine: block.sourceLine,
            blockID: block.id,
            tableIndex: block.tableIndex,
            showNumbers: showNumbers,
            focusedLine: Binding(
                get: { coordinator.documentState.focusedLine },
                set: { coordinator.documentState.focusedLine = $0 }
            ),
            currentMatch: coordinator.documentState.isCompareMode ? nil : findCurrentSegID
        )
    }

    // MARK: - Inline Rendering

    /// Builds an `AttributedString` from styled inline runs, matching the styling
    /// the previous hand-rolled renderer produced (bold/italic/code/link) and
    /// adding strikethrough. When `segID` is provided and the content find bar is
    /// active, find matches are highlighted (the current match emphasized).
    private func attributed(_ runs: [InlineRun], segID: String? = nil) -> AttributedString {
        var result = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            if run.isCode {
                piece.font = .system(size: 13, design: .monospaced)
                piece.backgroundColor = Color.gray.opacity(0.12)
            } else if run.isBold, run.isItalic {
                piece.font = .body.bold().italic()
            } else if run.isBold {
                piece.font = .body.bold()
            } else if run.isItalic {
                piece.font = .body.italic()
            }
            if run.isStrikethrough {
                piece.strikethroughStyle = .single
            }
            if let link = run.link, let url = URL(string: link),
               ["https", "http", "mailto"].contains(url.scheme?.lowercased() ?? "") || link.hasPrefix("#") {
                piece.foregroundColor = .blue
                piece.underlineStyle = .single
                piece.link = url
            }
            result.append(piece)
        }

        if let segID {
            applyContentFindHighlight(&result, segID: segID)
        }
        return result
    }

    // MARK: - Content Find Support

    /// The content find bar bound to `coordinator.contentFind`.
    private var contentFindBar: some View {
        FindBarView(
            state: coordinator.contentFind,
            placeholder: "Find in document",
            onNext: { coordinator.contentFind.goToNextMatch() },
            onPrevious: { coordinator.contentFind.goToPreviousMatch() },
            onClose: { coordinator.contentFind.close() }
        )
    }

    /// Stacks the content find bar above/below `content` at the configured edge and
    /// wires recompute triggers. Used by the markdown and structured-text branches.
    private func withContentFindBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            if coordinator.contentFind.isVisible, coordinator.uiState.findBarPosition == .top {
                contentFindBar
                Divider()
            }
            content()
            if coordinator.contentFind.isVisible, coordinator.uiState.findBarPosition == .bottom {
                Divider()
                contentFindBar
            }
        }
        .onChange(of: coordinator.contentFind.isVisible) { _, visible in
            if visible {
                recomputeContentFind()
            } else {
                clearContentFind()
            }
        }
        .onChange(of: coordinator.contentFind.query) { _, _ in recomputeContentFind() }
        .onChange(of: coordinator.contentFind.options) { _, _ in recomputeContentFind() }
        .onChange(of: coordinator.contentFind.currentIndex) { _, _ in updateContentFindCurrent() }
        .onChange(of: coordinator.readerSource) { _, _ in
            if coordinator.contentFind.isVisible {
                recomputeContentFind()
            }
        }
    }

    /// Highlights find matches within a rendered leaf's `AttributedString`.
    /// All matches get a faint background; the current match (when in this leaf) is emphasized.
    private func applyContentFindHighlight(_ attr: inout AttributedString, segID: String) {
        let find = coordinator.contentFind
        guard find.isVisible, !find.query.isEmpty, !find.regexInvalid else { return }

        let currentOccurrence = (segID == findCurrentSegID) ? findCurrentLocal : nil
        attr = ContentFindHighlighter.highlight(
            attr,
            query: find.query,
            options: find.options,
            currentOccurrence: currentOccurrence
        )
    }

    /// Convenience for plain (non-inline-markdown) leaves — code blocks and structured text.
    private func findHighlightedPlain(_ text: String, segID: String) -> AttributedString {
        var attr = AttributedString(text)
        applyContentFindHighlight(&attr, segID: segID)
        return attr
    }

    /// Recomputes the content-pane match set (count, per-segment offsets, current match)
    /// from the current document and query. Called when the query/options/content change.
    private func recomputeContentFind() {
        let find = coordinator.contentFind
        guard find.isVisible, !find.query.isEmpty else {
            find.matchCount = 0
            find.regexInvalid = false
            findSegments = []
            findCurrentSegID = nil
            findScrollAnchor = nil
            return
        }

        let options = find.options
        if options.useRegex, !FindMatching.isValidRegex(find.query, options: options) {
            find.regexInvalid = true
            find.matchCount = 0
            findSegments = []
            findCurrentSegID = nil
            findScrollAnchor = nil
            return
        }
        find.regexInvalid = false

        let content = coordinator.readerSource
        var segments: [FindSegment] = []
        var running = 0
        for segment in contentFindSegments(content) {
            let count = FindMatching.matchRanges(in: segment.plain, query: find.query, options: options).count
            guard count > 0 else { continue }
            segments.append(FindSegment(id: segment.id, anchorID: segment.anchorID, start: running, count: count))
            running += count
        }

        findSegments = segments
        find.matchCount = running
        find.clampCurrentIndex()
        updateContentFindCurrent()
    }

    /// Maps the current global match index to its owning segment (for emphasis + scroll).
    private func updateContentFindCurrent() {
        let current = coordinator.contentFind.currentIndex
        for segment in findSegments where current >= segment.start && current < segment.start + segment.count {
            findCurrentSegID = segment.id
            findCurrentLocal = current - segment.start
            findScrollAnchor = segment.anchorID
            return
        }
        findCurrentSegID = nil
        findCurrentLocal = 0
        findScrollAnchor = nil
    }

    /// Clears all content-find bookkeeping (on close).
    private func clearContentFind() {
        coordinator.contentFind.matchCount = 0
        coordinator.contentFind.regexInvalid = false
        findSegments = []
        findCurrentSegID = nil
        findCurrentLocal = 0
        findScrollAnchor = nil
    }

    /// Enumerates rendered leaves (in render order) as `(segID, anchorID, plainText)`,
    /// mirroring the renderer so match counts and highlight offsets align.
    private func contentFindSegments(_ content: String) -> [(id: String, anchorID: String, plain: String)] {
        let format = coordinator.documentState.currentDocument?.format
        if format == .json || format == .xml {
            return [(id: "structured", anchorID: "structured", plain: content)]
        }

        var segments: [(id: String, anchorID: String, plain: String)] = []
        for original in parseBlocks(content) {
            let block = displayedBlock(original)
            switch block.kind {
            case .heading, .paragraph, .blockquote:
                segments.append((id: "seg-\(block.id)", anchorID: block.anchorID, plain: block.plainText))
            case .codeBlock:
                segments.append((id: "seg-\(block.id)", anchorID: block.anchorID, plain: block.code))
            case .unorderedList, .orderedList:
                for (itemIdx, item) in block.listItems.enumerated() {
                    segments.append((id: "seg-\(block.id)-\(itemIdx)",
                                     anchorID: "content-line-\(block.itemLine(itemIdx))", plain: item.plainText))
                }
            case .table:
                for (rowIdx, row) in block.tableRows.enumerated() {
                    for (colIdx, cell) in row.enumerated() {
                        segments.append((
                            id: "seg-\(block.id)-r\(rowIdx)-c\(colIdx)",
                            anchorID: "content-line-\(block.sourceLine + (rowIdx == 0 ? 0 : rowIdx + 1))",
                            plain: cell.plainText
                        ))
                    }
                }
            case .thematicBreak:
                break
            }
        }
        return segments
    }

    // MARK: - Compare View

    private var compareView: some View {
        HSplitView {
            VStack(spacing: 0) {
                compareHeader(title: coordinator.documentState.currentDocument?.title ?? "Document 1")
                ScrollView {
                    compareRendered(coordinator.readerSource, format: coordinator.documentState.currentDocument?.format)
                        .environment(\.markdownImageDocument, coordinator.documentState.currentDocument?.reference.url)
                        .environment(\.tableDocumentID, coordinator.documentState.currentDocument?.id)
                        .id(coordinator.documentState.currentDocument?.id)
                }
            }
            VStack(spacing: 0) {
                compareHeader(title: coordinator.documentState.compareDocument?.title ?? "Document 2")
                ScrollView {
                    compareRendered(coordinator.documentState.compareDocument?.content ?? "",
                                    format: coordinator.documentState.compareDocument?.format)
                        .environment(\.markdownImageDocument, coordinator.documentState.compareDocument?.reference.url)
                        .environment(\.tableDocumentID, coordinator.documentState.compareDocument?.id)
                        .id(coordinator.documentState.compareDocument?.id)
                }
            }
        }
    }

    private func compareHeader(title: String) -> some View {
        HStack {
            Text(title).font(.headline).lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Color.gray.opacity(0.1))
    }

    private func parseBlocks(_ content: String) -> [MarkdownBlock] {
        MarkdownBlockParser.parse(content, format: coordinator.documentState.currentDocument?.format ?? .markdown)
    }

    private func compareRendered(_ content: String, format: DocumentFormat?) -> some View {
        let blocks = MarkdownBlockParser.parse(content, format: format ?? .markdown)
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(blocks) { block in
                blockView(block, showNumbers: false)
            }
        }
        .padding(12)
    }

    // MARK: - Empty

    private var emptyView: some View {
        EmptyStateView(
            title: "No Document Selected",
            message: "Choose a supported document to begin reading",
            systemImage: "doc.text"
        )
    }
}

// MARK: - SelectableMarkdownView (macOS NSTextView wrapper)

#if os(macOS)
/// A SwiftUI view that wraps NSTextView for proper multi-line text selection
struct SelectableMarkdownView: NSViewRepresentable {
    let attributedString: NSAttributedString
    let backgroundColor: Color

    func makeNSView(context: Context) -> NSScrollView {
        // Create scroll view
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor(backgroundColor)
        
        // Create text storage, layout manager, and text container manually
        // for more control over the layout
        let textStorage = NSTextStorage(attributedString: attributedString)
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        
        // Text container with a reasonable initial width that will be updated
        let textContainer = NSTextContainer(size: NSSize(width: 800, height: CGFloat.greatestFiniteMagnitude))
        textContainer.widthTracksTextView = true
        textContainer.heightTracksTextView = false
        layoutManager.addTextContainer(textContainer)
        
        // Create text view with the text container
        let textView = NSTextView(frame: .zero, textContainer: textContainer)
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.drawsBackground = true
        textView.backgroundColor = NSColor(backgroundColor)
        textView.textContainerInset = NSSize(width: 24, height: 24)
        
        // Configure resizing behavior
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        
        // Allow clicking on links
        textView.isAutomaticLinkDetectionEnabled = false
        
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }

        // Update text container width to match scroll view's content width
        let contentWidth = scrollView.contentSize.width
        if contentWidth > 0 {
            textView.textContainer?.containerSize = NSSize(width: contentWidth, height: CGFloat.greatestFiniteMagnitude)
            textView.frame.size.width = contentWidth
        }

        // Update content if changed
        let currentString = textView.textStorage?.string ?? ""
        let newString = attributedString.string
        
        if currentString != newString {
            // Preserve selection if possible
            let selectedRanges = textView.selectedRanges
            textView.textStorage?.setAttributedString(attributedString)

            // Restore selection if still valid
            if let ranges = selectedRanges as? [NSRange] {
                let validRanges = ranges.filter { $0.location + $0.length <= attributedString.length }
                if !validRanges.isEmpty {
                    textView.selectedRanges = validRanges as [NSValue]
                }
            }
        }

        // Update background color
        textView.backgroundColor = NSColor(backgroundColor)
        scrollView.backgroundColor = NSColor(backgroundColor)
    }
}
#endif
