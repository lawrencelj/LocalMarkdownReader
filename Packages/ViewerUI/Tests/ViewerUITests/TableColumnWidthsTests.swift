import MarkdownCore
@testable import ViewerUI
import XCTest

final class TableColumnWidthsTests: XCTestCase {
    func testDragUsesOriginalWidthsAndKeepsOtherColumnsAligned() {
        let initial = TableColumnWidths(count: 3, available: 600)
        XCTAssertEqual(initial.values, [200, 200, 200])
        XCTAssertEqual(initial.resized(at: 0, by: 45).values, [245, 155, 200])
        XCTAssertEqual(initial.resized(at: 0, by: 60).values, [260, 140, 200])
        XCTAssertEqual(initial.resized(at: 1, by: -40).values, [200, 160, 240])
        XCTAssertEqual(initial.values, [200, 200, 200])
    }

    func testNarrowPaneAllowsOverflowAndIndividualColumnsCannotCollapse() {
        let small = TableColumnWidths(count: 3, available: 100)
        XCTAssertEqual(small.values, [72, 72, 72])
        XCTAssertEqual(small.resized(at: 1, by: 80).values, [72, 152, 72])
        XCTAssertEqual(small.resized(at: 0, by: -500), small)
        let large = TableColumnWidths(count: 2, available: 400)
        XCTAssertEqual(large.resized(at: 0, by: -500).values, [72, 328])
    }

    func testLastAndSingleColumnCanResize() {
        let pair = TableColumnWidths(count: 2, available: 400)
        XCTAssertEqual(pair.resized(at: 1, by: 125).values, [200, 325])
        let single = TableColumnWidths(count: 1, available: 400)
        XCTAssertEqual(single.resized(at: 0, by: -100).values, [300])
        XCTAssertEqual(single.resized(at: 0, by: 125).values, [525])
    }

    func testInvalidInputDoesNotCorruptWidths() {
        let empty = TableColumnWidths(count: 0, available: -16)
        XCTAssertEqual(empty.resized(at: 0, by: 12).values, [])
        let pair = TableColumnWidths(count: 2, available: 300)
        XCTAssertEqual(pair.resized(at: -1, by: 1), pair)
        XCTAssertEqual(pair.resized(at: 2, by: 1), pair)
        XCTAssertEqual(pair.resized(at: 1, by: .nan), pair)
    }

    func testParsedTablesHaveIndependentWidthsAndPreserveSourceAnchors() throws {
        let markdown = "| A | B |\n|---|---|\n| **one** | 二 |\n\n| C | D |\n|---|---|\n| x | y |"
        let tables = MarkdownBlockParser.parse(markdown)
        XCTAssertEqual(tables.count, 2)
        let layouts = tables.map { TableColumnWidths(count: $0.tableRows.first?.count ?? 0, available: 400) }
        let first = try XCTUnwrap(layouts.first).resized(at: 0, by: 64)
        XCTAssertEqual(first.values, [264, 136])
        XCTAssertEqual(layouts.last?.values, [200, 200])
        XCTAssertEqual(ContentLineSynchronizer.renderedAnchorLine(for: 3, in: tables), 3)
        XCTAssertEqual(ContentLineSynchronizer.renderedAnchorLine(for: 7, in: tables), 7)
        XCTAssertEqual(tables, MarkdownBlockParser.parse(markdown))
    }
}
