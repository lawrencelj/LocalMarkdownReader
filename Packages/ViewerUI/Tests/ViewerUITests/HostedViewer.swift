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

    func testRenderedWidths() async throws {
        let coordinator = AppStateCoordinator()
        let viewer = try await HostedViewer.document(coordinator)
        defer { viewer.window.close() }
        let task = "Verify keyboard shortcuts and text wrapping"
        let height = try viewer.frame(task).height
        let initial = try viewer.frame("Column 1 width").midX
        try viewer.dragGrip(by: -130)
        XCTAssertEqual(try viewer.frame("Column 1 width").midX, initial - 130, accuracy: 1)
        XCTAssertLessThan(try viewer.frame(task).height, height)
        XCTAssertEqual(try viewer.frame(task).minX, try viewer.frame("Task").minX, accuracy: 1)
        XCTAssertEqual(try viewer.frame("Review").minX, initial + 10, accuracy: 1)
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

    func dragGrip(by distance: CGFloat, clicks: Int = 1) throws {
        let grip = try frame("Column 1 width")
        var point = window.convertPoint(fromScreen: CGPoint(x: grip.midX, y: grip.midY))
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
