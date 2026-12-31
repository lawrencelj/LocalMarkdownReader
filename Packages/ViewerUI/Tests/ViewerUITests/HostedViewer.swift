#if os(macOS)
import AppKit
import SwiftUI
import MarkdownCore
@testable import ViewerUI
import XCTest

/// Host the real SwiftUI hierarchy in-process. No global input or AX permissions.
@MainActor
final class HostedViewer {
    let window: NSWindow
    let host: NSHostingView<AnyView>

    init<V: View>(_ view: V, width: CGFloat = 640, height: CGFloat = 480) {
        _ = NSApplication.shared
        // Ask AppKit to materialize the test process's lazily-created accessibility tree.
        NSApp.accessibilitySetValue(true, forAttribute: .init(rawValue: "AXEnhancedUserInterface"))
        let frame = NSRect(x: 0, y: 0, width: width, height: height)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: AnyView(view))
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        window.center()
        window.display()
        window.orderBack(nil)
        _ = NSApp.accessibilityChildren()
        _ = window.accessibilityHitTest(NSPoint(x: window.frame.midX, y: window.frame.midY))
        layout()
    }

    func layout() {
        host.layoutSubtreeIfNeeded()
        _ = window.accessibilityChildren()
        _ = host.accessibilityChildren()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.12))
        host.layoutSubtreeIfNeeded()
    }

    var elements: [AnyObject] {
        func visit(_ node: NSObject) -> [NSObject] {
            let children = (node as AnyObject).accessibilityChildren?() as? [NSObject] ?? []
            return [node] + children.flatMap(visit)
        }
        return visit(host)
    }

    func element(_ label: String) throws -> AnyObject {
        try XCTUnwrap(elements.first {
            $0.accessibilityLabel?() == label ||
                ($0.accessibilityRole?() == .staticText && ($0.accessibilityValue?() as String?) == label)
        }, label)
    }
}

@MainActor
final class TableIntegrationTests: XCTestCase {
    func testOffscreenRowNavigationAfterResize() async throws {
        try await checkNavigation(columns: 2)
    }

    func testOffscreenRowAndColumnNavigation() async throws {
        try await checkNavigation(columns: 10)
    }

    private func checkNavigation(columns: Int) async throws {
        let coordinator = AppStateCoordinator()
        let header = (1...columns).map { "H\($0)" }
        let rows = (1...42).map { row in (1...columns).map { "R\(row)C\($0)" } }
        let source = ([header, Array(repeating: "---", count: columns)] + rows)
            .map { "| " + $0.joined(separator: " | ") + " |" }.joined(separator: "\n")
        coordinator.documentState.currentDocument = try await DocumentService().parseMarkdown(source)
        coordinator.uiState.showLineNumbers = true
        let theme = ThemeManager()
        theme.fontSizeMultiplier = 1
        let viewer = HostedViewer(DocumentViewer().environment(coordinator)
            .environment(\.themeManager, theme), width: 440, height: 360)
        defer { viewer.window.close() }
        try viewer.dragGrip(by: 32)
        func visible(_ label: String) throws -> Bool {
            let viewport = try XCTUnwrap(viewer.elements.first { $0.accessibilityRole?() == .scrollArea })
            return try XCTUnwrap(viewport.accessibilityFrame?()).contains(viewer.frame(label))
        }
        XCTAssertFalse(try visible("R30C1"))
        coordinator.documentState.focusedLine = 32
        for _ in 0..<4 { viewer.layout() }
        XCTAssertTrue(try visible("R30C1"))
        let target = "R40C\(columns)"
        coordinator.contentFind.show()
        coordinator.contentFind.query = target
        for _ in 0..<4 { viewer.layout() }
        XCTAssertEqual(coordinator.contentFind.matchCount, 1)
        XCTAssertTrue(try visible(target))
        coordinator.contentFind.query = "H1"
        for _ in 0..<4 { viewer.layout() }
        XCTAssertTrue(try visible("H1"))
    }

    func testTaskControlsAndNestedRows() async throws {
        let coordinator = AppStateCoordinator()
        let source = "- [ ] Plan\n  - [X] Review\n  - [ ] Ship\n- Ordinary bullet"
        coordinator.documentState.currentDocument = try await DocumentService().parseMarkdown(source)
        coordinator.uiState.editorContent = source
        let viewer = HostedViewer(DocumentViewer().environment(coordinator))
        defer { viewer.window.close() }
        let tasks = viewer.elements.filter { $0.accessibilityRole?() == .checkBox }
        XCTAssertEqual(tasks.count, 3)
        XCTAssertGreaterThan(try viewer.frame("Review").minX, try viewer.frame("Plan").minX)
        let task = try XCTUnwrap(tasks.first)
        XCTAssertTrue(task.accessibilityPerformPress?() == true)
        viewer.layout()
        XCTAssertEqual(coordinator.uiState.editorContent, "- [x] Plan\n  - [X] Review\n  - [ ] Ship\n- Ordinary bullet")
        XCTAssertTrue(coordinator.uiState.hasUnsavedChanges)
        XCTAssertEqual(coordinator.documentState.currentDocument?.content, source)
    }

    func testDragFromBodyAndResizeWindow() async throws {
        let viewer = try await HostedViewer.document(AppStateCoordinator())
        defer { viewer.window.close() }
        let initial = try viewer.frame("Task").minX
        try viewer.dragGrip(by: 80, row: "Li")
        XCTAssertEqual(try viewer.frame("Task").minX, initial + 80, accuracy: 1)
        viewer.window.setContentSize(NSSize(width: 750, height: 480))
        viewer.layout()
        let first = try viewer.frame("Column 1 width")
        let second = try viewer.frame("Column 2 width")
        XCTAssertGreaterThan(first.midX, try viewer.frame("Review").minX + 30)
        XCTAssertLessThanOrEqual(second.maxX, viewer.window.frame.maxX - 38)
    }

    func testMarkdownAlignmentInBothHeaderAndBody() async throws {
        let coordinator = AppStateCoordinator()
        let source = "| Start | Middle | End |\n|:---|:---:|---:|\n| a | b | c |"
        coordinator.documentState.currentDocument = try await DocumentService().parseMarkdown(source)
        let viewer = HostedViewer(DocumentViewer().environment(coordinator))
        defer { viewer.window.close() }
        for offset: CGFloat in [0, 40] {
            if offset > 0 { try viewer.dragGrip(by: offset, row: "a") }
            XCTAssertEqual(try viewer.frame("Start").minX, try viewer.frame("a").minX, accuracy: 1)
            XCTAssertEqual(try viewer.frame("Middle").midX, try viewer.frame("b").midX, accuracy: 1)
            XCTAssertEqual(try viewer.frame("End").maxX, try viewer.frame("c").maxX, accuracy: 1)
        }
    }

    func testLocalImageBoundary() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let docs = folder.appendingPathComponent("docs")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let document = docs.appendingPathComponent("file.md")
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4,
            pixelsHigh: 4, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: docs.appendingPathComponent("my image.png"))
        let other = folder.appendingPathComponent("outside.png")
        try png.write(to: other)
        try FileManager.default.createSymbolicLink(at: docs.appendingPathComponent("alias.png"),
                                                  withDestinationURL: other)
        XCTAssertNotNil(MarkdownImage.load("my%20image.png", relativeTo: document))
        for path in ["https://example.org/image.png", "alias.png", "../outside.png",
                     "%2E%2E/outside.png", other.absoluteString, other.path] {
            XCTAssertNil(MarkdownImage.load(path, relativeTo: document))
        }
    }

    func testWidthsSurviveScrollTabSwitchAndSaveUntilClose() async throws {
        let coordinator = AppStateCoordinator()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).md")
        defer { try? FileManager.default.removeItem(at: url) }
        let source = HostedViewer.sample + "\n\n" + (1...120).map { "Paragraph \($0)" }.joined(separator: "\n\n")
        try source.write(to: url, atomically: true, encoding: .utf8)
        await coordinator.loadDocument(DocumentReference(url: url))
        coordinator.uiState.showLineNumbers = false
        let viewer = HostedViewer(DocumentViewer().environment(coordinator), width: 530)
        defer { viewer.window.close() }
        let initial = try viewer.frame("Task").minX
        try viewer.dragGrip(by: 75, row: "Li")
        let moved = try viewer.frame("Task").minX
        XCTAssertEqual(moved, initial + 75, accuracy: 1)
        func settle() { for _ in 0..<5 { viewer.layout() } }
        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView, scroll.documentView?.bounds.height ?? 0 > 1000 {
                return scroll
            }
            return view.subviews.lazy.compactMap(scrollView).first
        }
        let scroll = try XCTUnwrap(scrollView(in: viewer.host))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 2000))
        scroll.reflectScrolledClipView(scroll.contentView)
        settle()
        XCTAssertGreaterThan(scroll.documentVisibleRect.minY, 1000)
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
        settle()
        XCTAssertEqual(try viewer.frame("Task").minX, moved, accuracy: 1)
        await coordinator.createNewDocument()
        coordinator.editSource(HostedViewer.sample)
        settle()
        XCTAssertEqual(try viewer.frame("Task").minX, initial, accuracy: 1)
        await coordinator.switchToDocument(at: 0)
        settle()
        XCTAssertEqual(try viewer.frame("Task").minX, moved, accuracy: 1)
        coordinator.editSource("Intro\n\n" + source)
        await coordinator.saveEditedContent(coordinator.readerSource)
        settle()
        XCTAssertNil(coordinator.saveError)
        XCTAssertEqual(try viewer.frame("Task").minX, moved, accuracy: 1)
        coordinator.closeDocument()
        XCTAssertTrue(coordinator.tableWidths.isEmpty)
        await coordinator.loadDocument(DocumentReference(url: url))
        settle()
        XCTAssertEqual(try viewer.frame("Task").minX, initial, accuracy: 1)
    }

    func testRenderedWidths() async throws {
        let coordinator = AppStateCoordinator()
        let viewer = try await HostedViewer.document(coordinator)
        defer { viewer.window.close() }
        let task = "Verify keyboard shortcuts and text wrapping"
        let height = try viewer.frame(task).height
        let initial = try viewer.frame("Column 1 width").midX
        let other = try viewer.frame("Review").minX
        XCTAssertEqual(height, try viewer.frame("Li").height, accuracy: 1)
        try viewer.dragGrip(by: 130)
        XCTAssertEqual(try viewer.frame("Column 1 width").midX, initial + 130, accuracy: 1)
        XCTAssertGreaterThan(try viewer.frame(task).height, height)
        XCTAssertEqual(try viewer.frame(task).minX, try viewer.frame("Task").minX, accuracy: 1)
        XCTAssertEqual(try viewer.frame("Review").minX, other, accuracy: 1)
        try viewer.dragGrip(by: 0, clicks: 2)
        XCTAssertEqual(try viewer.frame("Column 1 width").midX, initial, accuracy: 1)
        XCTAssertEqual(try viewer.frame(task).height, height)
        XCTAssertEqual(coordinator.documentState.currentDocument?.content, HostedViewer.sample)
    }
}

extension HostedViewer {
    static let sample = """
    # Checklist

    [Guide](https://example.org)

    | Owner | Task |
    | --- | --- |
    | Li | Verify keyboard shortcuts and text wrapping |

    | Day | Review |
    | --- | --- |
    | Wed | Done |
    """

    static func document(_ coordinator: AppStateCoordinator, scale: CGFloat = 1,
                         direction: LayoutDirection = .leftToRight) async throws -> HostedViewer {
        let theme = ThemeManager()
        theme.fontSizeMultiplier = scale
        coordinator.documentState.currentDocument = try await DocumentService().parseMarkdown(sample)
        coordinator.uiState.showLineNumbers = false
        return HostedViewer(DocumentViewer().environment(coordinator)
            .environment(\.themeManager, theme).environment(\.layoutDirection, direction), width: 530)
    }

    func frame(_ label: String) throws -> CGRect {
        try XCTUnwrap(element(label).accessibilityFrame?())
    }

    func dragGrip(by distance: CGFloat, clicks: Int = 1, row: String? = nil) throws {
        let grip = try frame("Column 1 width")
        let y = try row.map { try frame($0).midY } ?? grip.midY
        var point = window.convertPoint(fromScreen: CGPoint(x: grip.midX, y: y))
        func send(_ type: NSEvent.EventType, count: Int) throws {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point,
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                clickCount: count, pressure: 1))
            window.sendEvent(event)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.015))
        }
        for count in 1...clicks {
            try send(.leftMouseDown, count: count)
            if distance != 0 {
                point.x += distance / 2
                try send(.leftMouseDragged, count: count)
                point.x += distance / 2
                try send(.leftMouseDragged, count: count)
            }
            try send(.leftMouseUp, count: count)
        }
        layout()
    }
}
#endif
