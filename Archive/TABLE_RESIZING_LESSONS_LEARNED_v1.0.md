# Resizable tables and scroll navigation

**Document Version:** v1.0
**Date:** 2026-12-30

A nested horizontal scroll view took ownership of the table row IDs. Find
could return the right count and highlight while the matching row stayed
outside the vertical document viewport. Width arithmetic alone also missed
a drag that never updated the layout.

Keep vertical targets in the document reader's coordinate space. Mirror
measured row heights there after reflow, and give the table's horizontal
reader only the cell targets. Keep pointer handling local to the grip and
width state local to the rendered table.

Regression checks: host the actual macOS viewer, drag the divider and verify
alignment, text height, untouched sibling table and source, then double-click
to reset. In 42-row narrow and wide tables, select an offscreen source line
and search down, across and back to the header. Assert that the cell frame
is inside the document viewport, not just that Find counted a match.

Run `swift test --filter TableIntegrationTests` for these cases, then the
four-suite runner described in the README for release evidence.
