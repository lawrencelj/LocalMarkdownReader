// CodeViewerView - Source code viewer with syntax highlighting
//
// Provides IDE-like code viewing and editing with:
// - Automatic language detection from file extension
// - Manual language selection override
// - Multiple color themes
// - Line numbers
// - Find and replace functionality

import AppKit
import MarkdownCore
import SwiftUI

/// View for displaying and editing source code with syntax highlighting
public struct CodeViewerView: View {
    @Environment(AppStateCoordinator.self) private var coordinator
    @Environment(\.themeManager) private var themeManager

    @State private var selectedLanguage: ProgrammingLanguage = .plainText
    @State private var selectedTheme: SyntaxTheme = .default
    @State private var detectedLanguage: ProgrammingLanguage = .plainText
    @State private var isLanguageOverridden = false

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            codeViewerToolbar
            Divider()
            codeEditorArea
        }
        .onAppear {
            detectLanguage()
        }
        .onChange(of: coordinator.documentState.currentDocument?.id) { _, _ in
            detectLanguage()
        }
    }

    // MARK: - Toolbar

    private var codeViewerToolbar: some View {
        HStack(spacing: 12) {
            // Language icon and label
            Image(systemName: languageIcon)
                .foregroundStyle(.secondary)
            Text("Code")
                .font(.headline)

            Divider().frame(height: 16)

            // Language selector
            Picker("Language", selection: $selectedLanguage) {
                ForEach(ProgrammingLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 140)
            .onChange(of: selectedLanguage) { _, newValue in
                if newValue != detectedLanguage {
                    isLanguageOverridden = true
                } else {
                    isLanguageOverridden = false
                }
            }

            if isLanguageOverridden {
                Button {
                    selectedLanguage = detectedLanguage
                    isLanguageOverridden = false
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Reset to detected language: \(detectedLanguage.displayName)")
            }

            Divider().frame(height: 16)

            // Theme selector
            Picker("Theme", selection: $selectedTheme) {
                ForEach(SyntaxTheme.allThemes) { theme in
                    Text(theme.name).tag(theme)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 160)

            Spacer()

            // File info
            if let doc = coordinator.documentState.currentDocument {
                HStack(spacing: 8) {
                    Text(doc.reference.url.lastPathComponent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text("\(doc.metadata.lineCount) lines")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.gray.opacity(0.12)))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.gray.opacity(0.06))
    }

    // MARK: - Editor Area

    private var codeEditorArea: some View {
        Group {
            if let document = coordinator.documentState.currentDocument {
                SyntaxHighlightingEditorWrapper(
                    code: document.content,
                    language: selectedLanguage,
                    theme: selectedTheme,
                    fontSize: 13 * themeManager.fontSizeMultiplier,
                    showLineNumbers: coordinator.uiState.showLineNumbers,
                    onTextChange: { newText in
                        coordinator.uiState.editorContent = newText
                    }
                )
            } else {
                emptyState
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 32))
                .foregroundStyle(.tertiary)
            Text("No Source File Open")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Open a programming file to view with syntax highlighting")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private var languageIcon: String {
        switch selectedLanguage {
        case .swift: return "swift"
        case .python: return "chevron.left.forwardslash.chevron.right"
        case .javascript, .typescript, .jsx, .tsx: return "curlybraces"
        case .html, .xml: return "chevron.left.slash.chevron.right"
        case .css, .scss: return "paintbrush"
        case .json: return "curlybraces.square"
        case .shell: return "terminal"
        case .sql: return "cylinder"
        case .c, .cpp: return "c.square"
        case .java: return "cup.and.saucer"
        case .go: return "g.square"
        case .rust: return "gearshape.2"
        case .ruby: return "diamond"
        case .php: return "p.square"
        default: return "doc.text"
        }
    }

    private func detectLanguage() {
        guard let doc = coordinator.documentState.currentDocument else {
            detectedLanguage = .plainText
            if !isLanguageOverridden {
                selectedLanguage = .plainText
            }
            return
        }

        // First try file extension
        let extensionLanguage = ProgrammingLanguage.detect(from: doc.reference.url)

        // If that fails, try content analysis
        if extensionLanguage == .plainText {
            detectedLanguage = ProgrammingLanguage.detect(from: doc.content)
        } else {
            detectedLanguage = extensionLanguage
        }

        if !isLanguageOverridden {
            selectedLanguage = detectedLanguage
        }
    }
}

// MARK: - Syntax Highlighting Editor Wrapper

/// NSViewRepresentable wrapper for the syntax-highlighted code editor
struct SyntaxHighlightingEditorWrapper: NSViewRepresentable {
    let code: String
    let language: ProgrammingLanguage
    let theme: SyntaxTheme
    let fontSize: CGFloat
    let showLineNumbers: Bool
    let onTextChange: (String) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)

        let textContainer = NSTextContainer(containerSize: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        textContainer.widthTracksTextView = true
        layoutManager.addTextContainer(textContainer)

        let textView = SyntaxHighlightingTextView(frame: .zero, textContainer: textContainer)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]

        let scrollView = NSScrollView()
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.drawsBackground = true
        scrollView.documentView = textView

        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindPanel = true
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = context.coordinator
        textView.textContainerInset = NSSize(width: 8, height: 8)

        // Configure line numbers
        textView.showsLineNumbers = showLineNumbers
        textView.lineNumberFont = NSFont.monospacedSystemFont(ofSize: fontSize * 0.85, weight: .regular)
        textView.lineNumberColor = NSColor.gray.withAlphaComponent(0.5)
        textView.currentLineColor = NSColor.controlAccentColor
        textView.separatorColor = NSColor.separatorColor

        context.coordinator.textView = textView
        context.coordinator.lastCode = code

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? SyntaxHighlightingTextView else { return }

        // Update theme background
        textView.backgroundColor = theme.background
        scrollView.backgroundColor = theme.background

        // Update line numbers
        textView.showsLineNumbers = showLineNumbers
        if textView.lineNumberFont.pointSize != fontSize * 0.85 {
            textView.lineNumberFont = NSFont.monospacedSystemFont(ofSize: fontSize * 0.85, weight: .regular)
        }

        // Only update text if it changed externally (not from user editing)
        if !context.coordinator.isEditing && code != context.coordinator.lastCode {
            context.coordinator.lastCode = code
            applySyntaxHighlighting(to: textView, context: context)
        }

        // Update highlighting if language or theme changed
        if context.coordinator.lastLanguage != language || context.coordinator.lastTheme != theme {
            context.coordinator.lastLanguage = language
            context.coordinator.lastTheme = theme
            applySyntaxHighlighting(to: textView, context: context)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    private func applySyntaxHighlighting(to textView: NSTextView, context: Context) {
        let highlightedString = SyntaxHighlighter.shared.highlight(
            code: code,
            language: language,
            theme: theme,
            fontSize: fontSize
        )

        let selectedRange = textView.selectedRange()
        textView.textStorage?.setAttributedString(highlightedString)

        // Restore cursor position
        let newRange = NSRange(
            location: min(selectedRange.location, textView.string.count),
            length: 0
        )
        textView.setSelectedRange(newRange)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SyntaxHighlightingEditorWrapper
        var textView: SyntaxHighlightingTextView?
        var isEditing = false
        var lastCode = ""
        var lastLanguage: ProgrammingLanguage = .plainText
        var lastTheme: SyntaxTheme = .default
        private var debounceWorkItem: DispatchWorkItem?

        init(_ parent: SyntaxHighlightingEditorWrapper) {
            self.parent = parent
            self.lastLanguage = parent.language
            self.lastTheme = parent.theme
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            isEditing = true

            let newText = textView.string
            lastCode = newText
            parent.onTextChange(newText)

            // Debounce syntax highlighting for performance
            debounceWorkItem?.cancel()
            debounceWorkItem = DispatchWorkItem { [weak self] in
                guard let self = self, let tv = self.textView else { return }
                self.reapplySyntaxHighlighting(to: tv)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: debounceWorkItem!)

            isEditing = false
        }

        @MainActor
        private func reapplySyntaxHighlighting(to textView: NSTextView) {
            let code = textView.string
            let highlightedString = SyntaxHighlighter.shared.highlight(
                code: code,
                language: parent.language,
                theme: parent.theme,
                fontSize: parent.fontSize
            )

            let selectedRange = textView.selectedRange()
            textView.textStorage?.setAttributedString(highlightedString)

            // Restore cursor position
            let newRange = NSRange(
                location: min(selectedRange.location, textView.string.count),
                length: 0
            )
            textView.setSelectedRange(newRange)
        }
    }
}

// MARK: - Syntax Highlighting Text View

/// Custom NSTextView with built-in line number gutter
class SyntaxHighlightingTextView: NSTextView {
    var showsLineNumbers = true {
        didSet { needsDisplay = true }
    }

    var lineNumberFont = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular) {
        didSet {
            updateGutterWidth()
            needsDisplay = true
        }
    }

    var lineNumberColor = NSColor.gray.withAlphaComponent(0.5)
    var currentLineColor = NSColor.controlAccentColor
    var separatorColor = NSColor.separatorColor
    var currentLine: Int?

    private var gutterWidth: CGFloat = 40 {
        didSet {
            textContainerInset = NSSize(width: gutterWidth + 8, height: 8)
            needsDisplay = true
        }
    }

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        setupGutter()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGutter()
    }

    private func setupGutter() {
        updateGutterWidth()
    }

    private func updateGutterWidth() {
        let lineCount = string.components(separatedBy: "\n").count
        let digits = max(3, String(lineCount).count)
        let sampleText = String(repeating: "0", count: digits)
        let attributes: [NSAttributedString.Key: Any] = [.font: lineNumberFont]
        let size = (sampleText as NSString).size(withAttributes: attributes)
        gutterWidth = size.width + 20
    }

    override var string: String {
        didSet {
            updateGutterWidth()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard showsLineNumbers, let layoutManager = layoutManager, let textContainer = textContainer else { return }

        // Draw gutter background
        let gutterRect = NSRect(x: 0, y: dirtyRect.origin.y, width: gutterWidth, height: dirtyRect.height)
        backgroundColor.withAlphaComponent(0.5).setFill()
        gutterRect.fill()

        // Draw separator line
        separatorColor.setStroke()
        let separatorPath = NSBezierPath()
        separatorPath.move(to: NSPoint(x: gutterWidth - 1, y: dirtyRect.origin.y))
        separatorPath.line(to: NSPoint(x: gutterWidth - 1, y: dirtyRect.origin.y + dirtyRect.height))
        separatorPath.lineWidth = 0.5
        separatorPath.stroke()

        // Draw line numbers
        let content = string
        let lines = content.components(separatedBy: "\n")
        var lineIndex = 0
        var characterIndex = 0

        for line in lines {
            lineIndex += 1
            let lineRange = NSRange(location: characterIndex, length: line.count)

            if lineRange.location < layoutManager.numberOfGlyphs {
                var glyphRange = NSRange()
                let lineRect = layoutManager.lineFragmentRect(
                    forGlyphAt: layoutManager.glyphIndexForCharacter(at: lineRange.location),
                    effectiveRange: &glyphRange
                )

                let yOffset = lineRect.origin.y + textContainerInset.height - enclosingScrollView!.contentView.bounds.origin.y
                if yOffset > -lineRect.height && yOffset < dirtyRect.height + lineRect.height {
                    let lineNumberString = "\(lineIndex)"
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: lineNumberFont,
                        .foregroundColor: lineIndex == currentLine ? currentLineColor : lineNumberColor
                    ]
                    let attrString = NSAttributedString(string: lineNumberString, attributes: attributes)
                    let size = attrString.size()
                    let x = gutterWidth - size.width - 8
                    let y = lineRect.origin.y + textContainerInset.height + (lineRect.height - size.height) / 2
                    attrString.draw(at: NSPoint(x: x, y: y))
                }
            }

            characterIndex += line.count + 1 // +1 for newline
        }
    }

    override func layout() {
        super.layout()
        needsDisplay = true
    }

    func updateLineNumberFontSize(_ size: CGFloat) {
        lineNumberFont = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }
}
