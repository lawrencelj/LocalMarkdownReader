// Automated accessibility regression checks on the macOS viewer.
// Screen reader speech and a full WCAG audit still require human assessment.

@testable import MarkdownCore
@testable import Search
import SwiftUI
@testable import ViewerUI
import XCTest

@MainActor
final class AccessibilityTests: XCTestCase {
    // MARK: - Test Properties

    private var themeManager: ThemeManager!
    private var coordinator: AppStateCoordinator!

    // MARK: - Setup & Teardown

    override func setUpWithError() throws {
        themeManager = ThemeManager()
        coordinator = AppStateCoordinator()
    }

    override func tearDownWithError() throws {
        themeManager = nil
        coordinator = nil
    }

    #if os(macOS)
    func testVoiceOverLabelsAndTraits() async throws {
        let viewer = try await HostedViewer.document(coordinator)
        defer { viewer.window.close() }
        let grip = try viewer.element("Column 1 width")
        XCTAssertEqual(grip.accessibilityRole?(), .splitter)
        let width = try viewer.frame("Column 1 width").midX - viewer.frame("Owner").minX + 5
        XCTAssertLessThan(width, 100)
        XCTAssertEqual(grip.accessibilityValueDescription?(), String(format: "%.0f points", width))
        XCTAssertEqual(try viewer.element("Translate whole document to Chinese").accessibilityRole?(), .button)
    }
    #endif

    /// Function: VoiceOver rotor over the document outline.
    /// Input: an outline of 3 heading items assigned to the coordinator.
    /// Output: the coordinator exposes exactly those 3 items for rotor navigation.
    func testVoiceOverRotor() {
        let mockOutline = [
            OutlineItem.preview(level: 1),
            OutlineItem.preview(level: 2),
            OutlineItem.preview(level: 3)
        ]
        coordinator.searchState.outline = mockOutline
        XCTAssertEqual(coordinator.searchState.outline.count, 3)
    }

    // MARK: - Dynamic Type Tests

    #if os(macOS)
    func testDynamicTypeLayoutAdaptation() async throws {
        let normal = try await HostedViewer.document(coordinator)
        defer { normal.window.close() }
        let large = try await HostedViewer.document(AppStateCoordinator(), scale: 1.6)
        defer { large.window.close() }
        for label in ["Checklist", "Owner", "Verify keyboard shortcuts and text wrapping"] {
            XCTAssertGreaterThan(try large.frame(label).height, try normal.frame(label).height)
        }
        XCTAssertGreaterThan(try large.frame("Owner").minY, try large.frame("Li").maxY)
    }
    #endif

    // MARK: - High Contrast Tests

    /// Function: ThemeManager.enableHighContrast(_:) / isHighContrastEnabled
    /// Input: enable high contrast. Output: flag is true and primary/background
    /// contrast validates as accessible.
    func testHighContrastSupport() {
        themeManager.enableHighContrast(true)
        XCTAssertTrue(themeManager.isHighContrastEnabled)
        testContrastRatios()
    }

    /// Function: ThemeManager.validateContrastRatio(_:background:)
    /// Input: known contrast pairs (black/white and theme primary/secondary on
    /// background). Output: every pair validates as accessible.
    func testContrastRatios() {
        let testCases: [(foreground: Color, background: Color)] = [
            (.black, .white),
            (.white, .black),
            (themeManager.color(for: .primary), themeManager.color(for: .background)),
            (themeManager.color(for: .secondary), themeManager.color(for: .background))
        ]

        for testCase in testCases {
            let validation = themeManager.validateContrastRatio(
                testCase.foreground,
                background: testCase.background
            )
            XCTAssertTrue(
                validation.isAccessible,
                "Contrast should meet accessibility standards for \(testCase.foreground) on \(testCase.background)"
            )
        }
    }

    /// Function: ThemeManager.isColorBlindnessFriendly(_:)
    /// Input: the theme's semantic color set. Output: reported color-blind friendly.
    func testColorBlindnessSupport() {
        let testColors = [
            themeManager.color(for: .primary),
            themeManager.color(for: .accent),
            themeManager.color(for: .error),
            themeManager.color(for: .warning),
            themeManager.color(for: .success)
        ]
        XCTAssertTrue(
            themeManager.isColorBlindnessFriendly(testColors),
            "Color scheme should be color blindness friendly"
        )
    }

    // MARK: - Reduce Motion Tests

    /// Function: ThemeManager.isReduceMotionEnabled
    /// Input: set the flag. Output: value is retained (drives animation gating).
    func testReduceMotionSupport() {
        themeManager.isReduceMotionEnabled = true
        XCTAssertTrue(themeManager.isReduceMotionEnabled)
    }

    #if os(macOS)
    func testKeyboardFocusAndTargets() async throws {
        let viewer = try await HostedViewer.document(coordinator)
        defer { viewer.window.close() }
        let grip = try XCTUnwrap(viewer.element("Column 1 width") as? NSView)
        XCTAssertGreaterThanOrEqual(grip.bounds.width, 16)
        XCTAssertGreaterThanOrEqual(grip.bounds.height, 20)
        XCTAssertTrue(viewer.window.makeFirstResponder(grip))
        XCTAssertTrue(viewer.window.firstResponder === grip)
        let initial = try viewer.frame("Task").minX
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
            modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: viewer.window.windowNumber, context: nil, characters: "\u{F703}",
            charactersIgnoringModifiers: "\u{F703}", isARepeat: false, keyCode: 124))
        viewer.window.sendEvent(event)
        viewer.layout()
        XCTAssertEqual(try viewer.frame("Task").minX, initial + 16, accuracy: 1)
    }

    func testStateAnnouncements() throws {
        let viewer = HostedViewer(DocumentViewer().environment(coordinator))
        defer { viewer.window.close() }
        XCTAssertNotNil(try viewer.element("No Document Selected"))
        coordinator.documentState.isLoading = true
        viewer.layout()
        XCTAssertNotNil(try viewer.element("Loading document..."))
        coordinator.documentState.isLoading = false
        coordinator.documentState.parseError = DocumentError.fileNotFound
        viewer.layout()
        XCTAssertNotNil(try viewer.element("Failed to Load Document"))
        XCTAssertTrue(viewer.elements.contains { $0.accessibilityRole?() == .button })
    }

    func testMarkdownContentAccessibility() async throws {
        let viewer = try await HostedViewer.document(coordinator)
        defer { viewer.window.close() }
        XCTAssertGreaterThan(try viewer.frame("Checklist").height, try viewer.frame("Guide").height)
        XCTAssertTrue(viewer.elements.contains {
            $0.accessibilityRole?() == .link && $0.accessibilityLabel?() == "Guide"
        })
    }

    func testRightToLeftSupport() async throws {
        let viewer = try await HostedViewer.document(coordinator, direction: .rightToLeft)
        defer { viewer.window.close() }
        XCTAssertGreaterThan(try viewer.frame("Owner").minX, try viewer.frame("Task").maxX)
        XCTAssertGreaterThan(try viewer.frame("Li").minX, try viewer.frame("Task").maxX)
        let initial = try viewer.frame("Column 1 width").midX
        try viewer.dragGrip(by: 12)
        XCTAssertEqual(try viewer.frame("Column 1 width").midX, initial + 12, accuracy: 1)
    }
    #endif

    func testWCAGTextContrastThresholds() {
        XCTAssertEqual(themeManager.validateContrastRatio(.black, background: .white), .aaa)
        XCTAssertEqual(themeManager.validateContrastRatio(.white, background: .white), .fail)
        XCTAssertEqual(themeManager.validateContrastRatio(.black.opacity(0.1), background: .white), .fail)
        XCTAssertEqual(themeManager.validateContrastRatio(Color(white: 0.45), background: .white), .aa)
    }
}
