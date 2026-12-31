# Resizable tables and scroll navigation

**Document Version:** v1.1
**Date:** 2026-12-31

A nested horizontal scroll view took ownership of the table row IDs. Find
could return the right count and highlight while the matching row stayed
outside the vertical document viewport. Width arithmetic alone also missed
a drag that never updated the layout.

Keep vertical targets in the document reader's coordinate space. Mirror
measured row heights there after reflow, and give the table's horizontal
reader only the cell targets. Keep pointer handling local to the grip and
only transient drag state local to the rendered table. Lazy rows can be
destroyed when scrolled offscreen. Keep committed overrides in the open
document session, keyed by table order, transfer them when a save or reload
replaces the model, and clear them on close. A document line number or
block offset is not a stable key when prose is inserted above a table.

Regression checks: host the actual macOS viewer, drag the divider and verify
alignment, text height, untouched sibling table and source, then double-click
to reset. In 42-row narrow and wide tables, select an offscreen source line
and search down, across and back to the header. Assert that the cell frame
is inside the document viewport, not just that Find counted a match.

Run `swift test --filter TableIntegrationTests` for these cases, then the
four-suite runner described in the README for release evidence.

Measure text in all rows before allocating width. Check wrapping and alignment
at actual rendered sizes, not an assumed equal split. Test the entire divider
near its top, center and bottom. Scroll the whole table away and back, switch
tabs, save with an extra paragraph, reset, close and reopen. Verify a second
file and sibling table never inherit the adjustment.

## Markdown editing and save safety

Flattening nested blocks dropped task state, numbering and source positions.
Preserve that metadata through translation, Find and rendering. Exercise native
checkboxes against the source draft, including quoted and nested tasks and
read-only comparison. Check plain-text line breaks separately from Markdown.

Save is a snapshot, not permission to discard later edits. Validate before
writing, recheck the original inside coordinated file access, and commit only
to the still-open originating tab. Test edits, undo, tab switching and closing
during parsing, external modifications, validation failure and corrected retry.
A successful parse or green UI test alone cannot prove the file is safe.
