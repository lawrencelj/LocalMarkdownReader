# MarkdownReader Change Log

All application and controlled design-document changes are recorded here. Entries are append-only.

## 2026-11-16 — Version 1.1.0 (Build 14)

### Category

- Feature: Source Code Viewer with Syntax Highlighting

### Changes

- Added IDE-like source code viewing and editing with syntax highlighting for programming files.
- Supported languages: C, C++, Python, JavaScript, TypeScript, JSX, TSX, HTML, CSS, SCSS, JSON, XML, Swift, Java, Ruby, Go, Rust, PHP, Shell, SQL, YAML, TOML, and INI config files.
- Automatic language detection from file extension with fallback to content analysis (shebang, patterns).
- Manual language selection override allows users to choose any syntax highlighting regardless of file type.
- Nine built-in color themes: One Dark, One Light, GitHub, GitHub Dark, Monokai, Dracula, Nord, Solarized Light, and Solarized Dark.
- Regex-based syntax highlighting engine with token types for keywords, strings, comments, numbers, types, functions, variables, constants, operators, preprocessors, attributes, annotations, decorators, tags, selectors, properties, built-ins, macros, lifetimes, symbols, anchors, sections, dates, and colors.
- Line number gutter in code viewer with current line highlighting.
- Extended supported file extensions in FileAccess to include programming language files.
- Added new `DocumentFormat.sourceCode` case for programming files.
- CodeViewerView component integrates with existing document tabs and navigation.

### Affected files

- `Packages/FileAccess/Sources/FileService.swift` (extended supportedExtensions)
- `Packages/MarkdownCore/Sources/DocumentModel.swift` (added sourceCode format)
- `Packages/MarkdownCore/Sources/ProgrammingLanguage.swift` (new file - language detection)
- `Packages/MarkdownCore/Sources/SyntaxHighlighter.swift` (new file - highlighting engine)
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/CodeViewerView.swift` (new file - UI component)
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift` (route to CodeViewerView)
- `Packages/MarkdownCore/Tests/ProgrammingLanguageTests.swift` (new file - unit tests)
- `Packages/FileAccess/Tests/FileAccessTests.swift` (extended tests)
- `Packaging/Info.plist` (version bump)

### Validation

- Pending four-suite gate execution
- Build: success
- New unit tests: 59 tests added (ProgrammingLanguageTests: 49, SyntaxHighlighterTests: 4, SyntaxThemeTests: 6)

## 2026-09-02 — Version 1.0.12 (Build 13)

### Category

- Fix: Restore rendered content display and line numbers

### Changes

- Fixed critical display issue where rendered content pane showed nothing after multi-line selection implementation.
- Restored original SwiftUI block-based rendering with LazyVStack and ForEach over parsed blocks.
- Restored ScrollView wrapper for proper scrolling behavior on macOS.
- Line numbers now display correctly again when enabled.
- Reverted from NSTextView-backed SelectableMarkdownView approach which broke display.

### Affected files

- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift`

### Validation

- Pending four-suite gate execution
- Build: success

## 2026-09-02 — Version 1.0.11 (Build 12)

### Category

- Fix: Multi-line text selection

### Changes

- Enabled multi-line text selection across the entire rendered document. Previously selection was limited to single lines due to each block being rendered as a separate SwiftUI Text view.
- Replaced per-block SwiftUI Text rendering with NSTextView-backed SelectableMarkdownView for proper native macOS text selection support.
- Full document content is now rendered as a single NSAttributedString, allowing users to select, copy, and highlight text spanning multiple paragraphs, headings, lists, and code blocks.

### Affected files

- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift`

### Validation

- Four-suite gate:
  - Unit tests: 143 tests (7 skipped), 0 failures, exit 0
  - Functional tests: 77 tests, 0 failures, exit 0
  - Integration tests: 30 tests (4 skipped), 0 failures, exit 0
  - Security tests: 20 tests, 0 failures, exit 0
- Full test suite: 276 tests, 11 skipped, 0 failures, exit 0
- Candidate SHA: 8f3e03a087dbfb5281ca7419e8f56121cfe4ee4b
- Independent verification: ACCEPT (verifier confirmed all acceptance criteria met)

## 2026-09-02 — Version 1.0.10 (Build 11)

### Category

- Feature: Document export and text selection

### Changes

- Fixed rendered content in the right pane not being selectable. Removed overlay gesture that was blocking text selection from `singleBlockRow`, `listBlockView`, and `tableBlockView`.
- Added document export functionality supporting Word (.docx), RTF, HTML, and PDF formats.
- Added Export menu under File menu with keyboard shortcut Cmd+Shift+E for Word export.
- Fixed Xcode 27 beta compatibility issue with Text view conformance.

### Affected files

- `Apps/MarkdownReader-macOS/MarkdownReaderApp.swift` (added Export menu integration)
- `Apps/MarkdownReader-macOS/ContentView.swift` (Xcode 27 beta Text fix)
- `Apps/MarkdownReader-macOS/DocumentExporter.swift` (new file)
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift` (text selection fix)
- `Packages/MarkdownCore/Sources/MarkdownParser.swift` (removed SwiftUI-only underlineStyle for test compatibility)

### Validation

- Four-suite gate:
  - Unit tests: 143 tests (7 skipped), 0 failures, exit 0
  - Functional tests: 77 tests, 0 failures, exit 0
  - Integration tests: 30 tests (4 skipped), 0 failures, exit 0
  - Security tests: 20 tests, 0 failures, exit 0
- Full test suite: 276 tests, 11 skipped, 0 failures, exit 0
- Candidate SHA: abc11c33541004b57dc368a6409be9d009236d49
- Independent verification: ACCEPT (verifier confirmed all acceptance criteria met)

## 2026-09-02 — Version 1.0.9 (Build 10)

### Category

- UI improvement: document tab display and context menu

### Changes

- Changed tab title to display the filename instead of the document's first heading.
- Added right-click context menu on tabs showing the full file path, with options to Copy Path, Show in Finder, and Close the document.

### Affected files

- `Apps/MarkdownReader-macOS/ContentView.swift`

### Validation

- Four-suite gate passed:
  - Unit tests: 143 tests, 0 failures, exit 0
  - Functional tests: 77 tests, 0 failures, exit 0
  - Integration tests: 30 tests (11 skipped), 0 failures, exit 0
  - Security tests: 20 tests, 0 failures, exit 0
- Full test suite: 276 tests, 11 skipped, 0 failures, exit 0
- Candidate SHA: c8bb3ccdec0d97123b8def80a6859c646928b343
- macOS release build: arm64, codesign verified
- Installation: /Applications/Markdown Reader.app, version 1.0.9 (Build 10) confirmed
- Launch test: application running (PID verified)
- Independent verification: ACCEPT (verifier confirmed all acceptance criteria met)

## 2026-08-07 — Version 1.0.8 (Build 9)

### Category

- Defect fix: translations could be written to the wrong block

### Changes

- Keyed translations by `MarkdownBlock.id` instead of `sourceLine`. `MarkdownBlockParser` does not guarantee distinct source lines: `MarkdownBlock.swift` derives the line from `markup.range?.lowerBound.line ?? 1`, and swift-markdown reports a relative range when a paragraph is immediately followed by a table, so two different blocks can both claim line 1. Block keys became `"b<id>"` and table-cell keys `"b<id>#<row>#<column>"`.
- Fixed the resulting content corruption: because `translatedBlocks` is last-write-wins, colliding blocks overwrote each other, so a heading could render a different block's translated text.
- Fixed progress accounting stalling short of completion (for example 9/10), caused by `translatedBlockArrived` only incrementing on a new key while `beginTranslation` counted every request.
- Bumped the translation cache filename suffix to `.v3.json`. The v2 payload is shape-compatible with v3 (both `[String: String]`), so the suffix is the only guard against decoding line-keyed entries into id-keyed state.

### Affected files

- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentTranslationState.swift`
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift`
- `Packages/ViewerUI/Tests/ViewerUITests/DocumentTranslationStateTests.swift`

### Validation

- Full available test suite: 276 tests, 11 skipped, 0 failures, exit 0.
- Added `testParsedBlockIDsAreUniqueEvenWhenSourceLinesCollide`, which runs the real parser, asserts it genuinely reuses a source line, then asserts the derived keys stay unique. Confirmed to be a genuine detector: reverting the key derivation to `sourceLine` makes it fail.
- Independent verification: REJECT on the first round (collision found by a 4000-document fuzz: 47 block-key collisions), then ACCEPT after this fix (0 block-key, 0 cell-key, 0 cross-namespace collisions, with 1136/4000 documents still exhibiting duplicate source lines). Progress reaches N/N on the documents that previously stalled.
- Known gap, not addressed here: the suite does not protect the call sites. Reverting all four `block.id` call sites in `DocumentViewer.swift` reintroduces the defect with the suite still passing, because `translationUnits(in:)` and `displayedBlock(_:)` are private members of a SwiftUI `View`. Lifting them into a testable type would close it.
- Pending: four-suite evidence, macOS release rebuild, and installation verification.

## 2026-08-07 — Version 1.0.7 (Build 8)

### Category

- Defect fix: table text was never translated

### Changes

- Translated table cells. `translationUnits(in:)` now emits one translation request per non-empty table cell, replacing `translatableText(_:)`, which returned `nil` for `.table` and so silently skipped every table in the document.
- Keyed translations by `TranslationKey` (`"<line>"` for whole blocks, `"<line>#<row>#<column>"` for table cells) instead of by source line alone, since a table's cells all share one source line and could not be addressed individually.
- Changed `DocumentTranslationState.translatedBlocks` and `TranslationCache` from `[Int: String]` to `[String: String]`, and bumped the cache filename suffix to `.v2.json` so v1 entries are re-translated rather than decoded into the wrong shape.
- Rebuilt translated tables cell by cell in `displayedBlock(_:)`; a cell keeps its English text until its own translation arrives, so partial results never distort the grid.
- Skipped table cells containing no letters (numbers, dates, currency) to avoid reformatting numeric values and to reduce request count on data-heavy tables.

### Affected files

- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentTranslationState.swift`
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift`
- `Packages/ViewerUI/Tests/ViewerUITests/DocumentTranslationStateTests.swift`

### Validation

- Added unit coverage for table-cell key distinctness, per-cell progress accounting, duplicate-response handling, and a cache round trip containing table-cell keys.
- Pending: four-suite verification and a macOS rebuild on the release toolchain.

## 2026-07-31 — Version 1.0.6 (Build 7)

### Category

- Governance: strengthen independent verification evidence

### Changes

- Require separate, candidate-SHA-bound evidence for Unit, Functional, Integration, and Security suites.
- Block aggregate-only test claims and require independent re-acceptance after final documentation or version changes.
- Archived the superseded project rules as `Archive/AGENTS_v1.2.md` and advanced the active rules to v1.3.

### Validation

- Independent verifier previously REJECTED the v1.2 rule for missing SHA rebinding and separate suite evidence.
- Corrective rule changes reviewed locally; four-suite verification must be rerun before closure.

## 2026-07-31 — Version 1.0.5 (Build 6)

### Category

- Governance: independent verification and lessons-learned gate

### Changes

- Added a mandatory post-four-suite independent verifier gate.
- Required rejection handling, evidence-bound acceptance, lessons-learned recording, controlled-document updates, versioning, and push ordering.
- Archived the superseded project rules as `Archive/AGENTS_v1.1.md` and advanced the active rules to v1.2.

### Validation

- Project rules consistency review completed.
- Full available test suite: 269 tests, 0 failures.
- macOS release rebuild completed.

## 2026-07-31 — Version 1.0.4 (Build 5)

### Category

- Documentation and verification: translation lifecycle

### Changes

- Added the translation-session lessons-learned record covering document identity, cancellation, stale-response isolation, and required switching scenarios.
- Recorded independent verification acceptance for translating a second document.

### Validation

- Independent verifier: ACCEPT.
- Focused translation tests: 7/7 passed.
- Full test suite previously passed with 0 failures on the implementation revision.

## 2026-07-31 — Version 1.0.3 (Build 4)

### Category

- Fix: Translation session lifecycle

### Changes

- Force the markdown/plain-text translation subtree to use the current document identity.
- Ensure SwiftUI creates a fresh `TranslationSession` when translating a second document instead of reusing the completed first-document session.

### Validation

- Translation state tests: 7/7 passed.
- macOS app build: passed.

## 2026-07-31 — Version 1.0.2 (Build 3)

### Category

- Fix: Translation lifecycle

### Changes

- Fixed translation freezing when starting translation for a second document.
- Translation tasks now use a generation guard so cancellation from an older document cannot reset or overwrite the active document's translation state.
- Moved document-change translation reset to the top-level document viewer lifecycle.

### Validation

- Translation state tests: 7/7 passed.
- macOS app build: passed.

## Historical baseline — Version 1.0.0 (Build 1)

This baseline entry records known application and design changes completed before the changelog rule was established:

- Added independent per-pane find bars with case-insensitive-by-default matching, whole-word and regex options, highlighting, navigation, and persisted position settings.
- Replaced the broken line-number ruler implementation with a shared scrolling line-number text view.
- Restored the macOS app icon and release packaging metadata.
- Fixed the CSV/CRLF/HTML-block parser crash by removing the unsafe block-directive parsing path and normalizing line endings.
- Added the find-bars design specification at `Docs/specs/find-bars-v1.0.md`.

## 2026-07-31 — Version 1.0.1 (Build 2)

### Categories

- Feature: Translation
- Fix: macOS sidebar toolbar
- Fix: Translation workflow
- Governance: Project versioning and change tracking

### Changes

- Removed the duplicate macOS sidebar toggle icon.
- Improved translation with incremental batch responses, low-latency strategy when available, language availability checks, cancellation, progress reporting, cancellation-race protection, and disk-backed translation caching.
- Added translation state and cache regression tests.
- Added project rules requiring application version increments and changelog entries for application and controlled design-document changes.

### Affected components

- `Apps/MarkdownReader-macOS/ContentView.swift`
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentViewer.swift`
- `Packages/ViewerUI/Sources/ViewerUI/DocumentViewer/DocumentTranslationState.swift`
- `Packages/ViewerUI/Tests/ViewerUITests/DocumentTranslationStateTests.swift`
- `Packaging/Info.plist`
- `AGENTS.md`
- `CHANGELOG.md`

### Validation

- Translation state and cache tests: 7/7 passed.
- macOS app build: passed.

## 2026-07-31 — Governance Rule v1.1

### Category

- Governance: Four-suite release and installation gate

### Changes

- Required 100% completion of Unit, Functional, Integration, and Security test suites before release progression.
- Required commit and push of the exact tested revision before application composition.
- Required composition from that pushed revision, verification of the artifact, and force-replacement of `/Applications/Markdown Reader.app` as the final installation step.
- Required launch verification of the installed application.

### Affected components

- `AGENTS.md`
- Release and installation workflow

### Validation

- Rule document version advanced from v1.0 to v1.1.

## 2026-12-29 — Version 1.2.0 (Build 15)

### Category

- Feature: Resizable columns in rendered Markdown tables

### Changes

- Drag a header grip to resize a column and reflow all rows. Use the arrow keys on a focused grip or its context menu for step adjustments. Double-click to reset that table.
- Keep widths local to each rendered table in reading and comparison views. Allow horizontal scrolling at minimum widths without changing Markdown source.
- Target the matching row and cell when navigating table search results.

### Affected components

- ViewerUI: `DocumentViewer.swift`, `ResizableMarkdownTable.swift`, `TableColumnWidthsTests.swift`
- Packaging: `Packaging/Info.plist`

### Validation

- macOS `swift test`: 329 passed, 11 skipped, 0 failed, including five passing table layout tests.
- Local arm64 preview: release configuration compiled. Verified signature, icon, plist and version. Inspected column width and reset actions in the running app. UI automation timed out before confirming drag and double-click on the sample.
- Release pending separate passing Unit, Functional, Integration and Security reports and independent verification.

## 2026-12-30 — Version 1.2.1 (Build 16)

### Fixes and release testing

- Replaced the macOS table grip with a native divider for drag, double-click, keyboard, menu, VoiceOver and right-to-left interaction. Replaced the fixed contrast score with a luminance calculation and darkened high-contrast secondary text.
- Added hosted viewer, load, memory and security tests and a four-suite runner in `Scripts/release-tests.rb`. Replaced 11 skipped macOS cases with executable checks. Automated checks cover selected accessibility behaviors, not full WCAG certification.
- Affected: ViewerUI table and theme code, ViewerUI and MarkdownCore tests, release runner and packaging metadata.
- Validation: Unit 215/215, Functional 77/77, Integration 31/31, Security 25/25. Independent review rejected offscreen vertical navigation. Candidate not released.

## 2026-12-30 — Version 1.2.2 (Build 17)

### Fix: Vertical navigation after resizing tables

- Exposed measured row targets to the vertical document reader while keeping horizontal cell navigation local to each table. Source-line selection and Find now bring distant rows into view.
- Affected: `ResizableMarkdownTable.swift`, `HostedViewer.swift`, `Packaging/Info.plist`, README and `documents/Quality/TABLE_RESIZING_LESSONS_LEARNED.md` v1.0.
- Validation: reproduced failures in two- and ten-column tables, then passed Unit 215/215, Functional 77/77, Integration 33/33 and Security 25/25. Independent verifier accepted the corrected implementation after 17 focused tests and six separate boundary probes.

## 2026-12-31 — Version 1.3.0 (Build 18, unreleased candidate)

### Feature: Structured Markdown rendering

- Preserved nested and quoted tasks, ordered numbering, code, alerts, table alignment, links, local image previews and breaks across rendering, search, source anchors and translation. Added interactive task drafts and full-height column dividers.
- Affected: MarkdownBlock, DocumentViewer, MarkdownImage, ResizableMarkdownTable, DocumentTranslationState, ContentLineSynchronizer, SourceEditorView, ContentView, AppStateCoordinator, plist, parser/viewer tests and release runner.
- Validation: Unit 220/220, Functional 78/78, Integration 37/37, Security 26/26. Independent review rejected save races and external overwrites; not shipped.

## 2026-12-31 — Version 1.3.1 (Build 19, unreleased candidate)

### Fix: Table fitting and session retention

- Sized columns using header and body text with reduced padding. Retained manual settings per open document and table across scroll, tab changes and Save. Preserved CSV line breaks. Added coordinated external-edit detection, save errors and tab-specific completion.
- Affected: MarkdownBlock, MarkdownParser, DocumentViewer, ResizableMarkdownTable, AppStateCoordinator, ContentView, plist, parser, accessibility, sizing, coordinator and hosted viewer tests.
- Validation: Unit 222/222, Functional 80/80, Integration 38/38, Security 26/26. Independent probes confirmed full-height drag and width retention but rejected writing before validation; not shipped.

## 2026-12-31 — Version 1.3.2 (Build 20)

### Fix: Validate before saving

- Validate the exact snapshot before replacing any file and check that the source tab remains open. Failed validation preserves both original file and draft, allowing a corrected retry.
- Affected: AppStateCoordinator, CoordinatorFunctionalTests, Scripts/release-tests.rb, Packaging/Info.plist, README and TABLE_RESIZING_LESSONS_LEARNED v1.1 (v1.0 archived).
- Validation: Unit 222/222, Functional 81/81, Integration 38/38, Security 27/27. Independent review accepted the corrected implementation after 28 coordinator tests and nine boundary probes.
