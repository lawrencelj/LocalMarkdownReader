import MarkdownCore
import XCTest

@MainActor
final class TableSecurityTests: XCTestCase {
    func testUnsafeTableCellsAreRejectedBeforeRendering() async throws {
        let service = DocumentService()
        for cell in ["<script>bad</script>", "[link](JavaScript:bad)", "<iframe></iframe>"] {
            do {
                _ = try await service.parseMarkdown("| Name |\n| --- |\n| \(cell) |")
                XCTFail("Expected the unsafe cell to be rejected")
            } catch ValidationError.dangerousContent {
                continue
            }
        }
    }

    func testOversizedMultibyteCellIsRejectedByByteCount() async throws {
        let oversized = String(repeating: "文", count: 700_000)
        do {
            _ = try await DocumentService().parseMarkdown("| A |\n|---|\n| \(oversized) |")
            XCTFail("Expected byte limit")
        } catch DocumentError.fileTooLarge(let maximum) {
            XCTAssertEqual(maximum, 2 * 1024 * 1024)
        }
    }

    func testSafeLinksAndUnicodeArePreserved() async throws {
        let source = "| Name |\n| --- |\n| [文](https://example.org) |"
        let document = try await DocumentService().parseMarkdown(source)
        let table = try XCTUnwrap(MarkdownBlockParser.parse(document.content).first)
        let link = try XCTUnwrap(table.tableRows.last?.first?.first)
        XCTAssertEqual(link.text, "文")
        XCTAssertEqual(link.link, "https://example.org")
    }
}
