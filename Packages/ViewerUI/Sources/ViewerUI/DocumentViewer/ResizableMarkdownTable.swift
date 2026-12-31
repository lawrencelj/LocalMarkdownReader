import MarkdownCore
import SwiftUI

extension EnvironmentValues {
    @Entry var tableDocumentID: UUID?
}

/// Widths are shared by all rows. Each drag is relative to its starting layout.
struct TableColumnWidths: Equatable {
    static let minimum: CGFloat = 40
    static let inset: CGFloat = 5
    private(set) var values: [CGFloat]
    private let originalAvailable: CGFloat

    init(count: Int, available: CGFloat) {
        let width = max(Self.minimum, (available.isFinite ? available : 0) / CGFloat(max(1, count)))
        values = Array(repeating: width, count: count)
        originalAvailable = width * CGFloat(count)
    }

    /// Measure the widest line of every cell, including the semibold header.
    init(rows: [[AttributedString]], fontSize: CGFloat, available: CGFloat) {
        let count = rows.map(\.count).max() ?? 0
        self.init(count: count, available: available)
        guard count > 0, originalAvailable > CGFloat(count) * Self.minimum else { return }
        var ideal = Array(repeating: Self.minimum, count: count)
        var demand = Array(repeating: CGFloat.zero, count: count)
        for (r, row) in rows.enumerated() {
            #if os(macOS)
            let font = NSFont.systemFont(ofSize: fontSize, weight: r == 0 ? .semibold : .regular)
            #else
            let font = UIFont.systemFont(ofSize: fontSize, weight: r == 0 ? .semibold : .regular)
            #endif
            for (c, cell) in row.enumerated() {
                let cellWidth = String(cell.characters).split(separator: "\n").map {
                    (String($0) as NSString).size(withAttributes: [.font: font]).width
                }.max() ?? 0
                let padding = 2 * Self.inset + (c == count - 1 ? 5 : 0)
                ideal[c] = max(ideal[c], ceil(cellWidth) + padding + 2)
                demand[c] += cellWidth
            }
        }
        values = ideal
        guard ideal.reduce(0, +) > originalAvailable else { return }
        // Cap short columns at their ideal width. Square-root weights approximate
        // minimizing total wrapped lines (sum of text length / column width).
        let weights = demand.map { max(1, $0.squareRoot()) }
        var lo: CGFloat = 0
        var hi = originalAvailable
        for _ in 0..<24 {
            let scale = (lo + hi) / 2
            let total = ideal.indices.reduce(CGFloat.zero) {
                $0 + min(ideal[$1], max(Self.minimum, weights[$1] * scale))
            }
            if total > originalAvailable { hi = scale } else { lo = scale }
        }
        values = ideal.indices.map { min(ideal[$0], max(Self.minimum, weights[$0] * lo)) }
    }

    /// Reflow an adjusted table when the pane changes size. Preserve the user's
    /// proportions and any intentional overflow, without accumulating rounding.
    func fitted(to available: CGFloat) -> Self {
        guard originalAvailable > 0, available.isFinite else { return self }
        var result = Self(count: values.count, available: available)
        let target = result.originalAvailable
        guard target != originalAvailable else { return self }
        let minimumTotal = Self.minimum * CGFloat(values.count)
        let extra = values.reduce(0, +) - minimumTotal
        let scaled = max(0, values.reduce(0, +) * target / originalAvailable - minimumTotal)
        if extra > 0 {
            result.values = values.map { Self.minimum + ($0 - Self.minimum) * scaled / extra }
        }
        return result
    }

    func resized(at column: Int, by distance: CGFloat) -> Self {
        guard values.indices.contains(column), distance.isFinite else { return self }
        var result = self
        let width = max(Self.minimum, values[column] + distance)
        guard width.isFinite else { return self }
        result.values[column] = width
        // Trade space with the next column before extending the scrollable table.
        if values.indices.contains(column + 1) {
            result.values[column + 1] = max(Self.minimum, values[column + 1] - (width - values[column]))
        }
        return result
    }
}

struct ResizableMarkdownTable: View {
    let rows: [[AttributedString]]
    let alignments: [MarkdownAlignment?]
    let sourceLine: Int
    let blockID: Int
    let tableIndex: Int
    let showNumbers: Bool
    @Binding var focusedLine: Int?
    let currentMatch: String?
    @Environment(\.themeManager) private var themeManager
    @Environment(\.layoutDirection) private var direction
    @State private var paneWidth: CGFloat = 0
    @Environment(AppStateCoordinator.self) private var coordinator
    @Environment(\.tableDocumentID) private var documentID
    @State private var automatic: TableColumnWidths?

    private var customWidths: TableColumnWidths? {
        get { documentID.flatMap { coordinator.tableWidths[$0]?[tableIndex] } }
        nonmutating set {
            guard let documentID else { return }
            coordinator.tableWidths[documentID, default: [:]][tableIndex] = newValue
        }
    }

    private struct LayoutInput: Equatable {
        let rows: [[AttributedString]]
        let fontSize: CGFloat
        let available: CGFloat
    }
    #if os(macOS)
    @State private var drag: Resize?
    #else
    @GestureState private var drag: Resize?
    #endif

    // A nested scroll view owns its descendants' scroll IDs. Publish row
    // geometry so the vertical reader can target a sibling of the horizontal scroller.
    private struct RowBounds: PreferenceKey {
        static let defaultValue: [Int: Anchor<CGRect>] = [:]
        static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
            value.merge(nextValue(), uniquingKeysWith: { _, new in new })
        }
    }

    private struct Resize {
        let column: Int
        let distance: CGFloat
    }

    var body: some View {
        let count = rows.map(\.count).max() ?? 0
        let available = paneWidth - (showNumbers ? 44 : 0) - 16
        let input = LayoutInput(rows: rows, fontSize: 14 * themeManager.fontSizeMultiplier, available: available)
        let defaults = automatic ?? TableColumnWidths(count: count, available: available)
        let widths = customWidths.flatMap { $0.values.count == count ? $0.fitted(to: available) : nil } ?? defaults
        let visible = drag.map { widths.resized(at: $0.column, by: $0.distance) } ?? widths

        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows.indices, id: \.self) { index in
                        tableRow(index, widths: visible.values)
                        if index == 0 { Divider() }
                    }
                }
                .overlay(alignment: .leading) {
                    HStack(spacing: 0) {
                        if showNumbers { Color.clear.frame(width: 44).allowsHitTesting(false) }
                        ForEach(visible.values.indices, id: \.self) { column in
                            Color.clear.frame(width: visible.values[column])
                                .allowsHitTesting(false)
                                .overlay(alignment: .trailing) {
                                    resizeHandle(column, committed: widths)
                                        .offset(x: column == count - 1 ? 0 : (direction == .rightToLeft ? -8 : 8))
                                }
                        }
                    }
                }
                .padding(.horizontal, 8)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { paneWidth = $0 }
            .onChange(of: currentMatch, initial: true) { _, match in
                if let match, match.hasPrefix("seg-\(blockID)-r") {
                    proxy.scrollTo(match)
                }
            }
        }
        .onChange(of: input, initial: true) { _, value in
            automatic = TableColumnWidths(rows: value.rows, fontSize: value.fontSize, available: value.available)
        }
        .overlayPreferenceValue(RowBounds.self) { bounds in
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    ForEach(bounds.keys.sorted(), id: \.self) { line in
                        if let anchor = bounds[line] {
                            Color.clear.frame(height: geometry[anchor].height)
                                .id("content-line-\(line)")
                            if line == sourceLine { Divider().hidden() }
                        }
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func alignment(_ column: Int) -> TextAlignment {
        guard alignments.indices.contains(column) else { return .leading }
        switch alignments[column] {
        case .center: return .center
        case .left: return direction == .leftToRight ? .leading : .trailing
        case .right: return direction == .leftToRight ? .trailing : .leading
        case nil: return .leading
        }
    }

    private func tableRow(_ row: Int, widths: [CGFloat]) -> some View {
        let line = sourceLine + (row == 0 ? 0 : row + 1)
        let focused = focusedLine == line
        return HStack(alignment: .top, spacing: 0) {
            if showNumbers {
                Text("\(line)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(focused ? Color.accentColor : Color.gray.opacity(0.4))
                    .frame(width: 36, alignment: .trailing)
                    .padding(.trailing, 8)
                    .contentShape(Rectangle())
                    .onTapGesture { focusedLine = line }
            }
            HStack(spacing: 0) {
                ForEach(widths.indices, id: \.self) { column in
                    let cell = rows[row].indices.contains(column) ? rows[row][column] : AttributedString()
                    let align = alignment(column)
                    Text(cell)
                        .multilineTextAlignment(align)
                        .font(.system(size: 14 * themeManager.fontSizeMultiplier,
                                      weight: row == 0 ? .semibold : .regular))
                        .foregroundStyle(themeManager.color(for: .primary))
                        .textSelection(.enabled)
                        .padding(.leading, TableColumnWidths.inset)
                        .padding(.trailing, TableColumnWidths.inset + (column == widths.count - 1 ? 5 : 0))
                        .padding(.vertical, 2)
                        .frame(width: widths[column], alignment: align == .center ? .center :
                                (align == .trailing ? .trailing : .leading))
                        .fixedSize(horizontal: false, vertical: true)
                        .id("seg-\(blockID)-r\(row)-c\(column)")
                    if column + 1 < widths.count {
                        Color.clear.frame(width: 0)
                            .overlay { Rectangle().fill(Color.gray.opacity(0.25)).frame(width: 1) }
                    }
                }
            }
            .background(row == 0 ? Color.gray.opacity(0.08) : Color.clear)
        }
        .padding(.vertical, 2)
        .background(focused ? Color.accentColor.opacity(0.12)
            : ((blockID + row).isMultiple(of: 2) ? Color.clear : Color.gray.opacity(0.04)))
        .anchorPreference(key: RowBounds.self, value: .bounds) { [line: $0] }
    }

    private func resizeHandle(_ column: Int, committed: TableColumnWidths) -> some View {
        #if os(macOS)
        MacColumnGrip(column: column, width: committed.values[column], rtl: direction == .rightToLeft,
                      preview: { drag = $0.map { Resize(column: column, distance: $0) } },
                      adjust: {
                          drag = nil
                          customWidths = committed.resized(at: column, by: $0)
                      },
                      reset: { drag = nil; customWidths = nil })
            .frame(width: 16)
        #else
        TableResizeGrip(column: column, width: committed.values[column],
                        active: drag?.column == column,
                        adjust: { customWidths = committed.resized(at: column, by: $0) },
                        reset: { customWidths = nil })
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in
                        state = Resize(column: column, distance: value.translation.width)
                    }
                    .onEnded { value in
                        customWidths = committed.resized(at: column, by: value.translation.width)
                    }
            )
        #endif
    }
}

#if os(macOS)
private struct MacColumnGrip: NSViewRepresentable {
    let column: Int
    let width: CGFloat
    let rtl: Bool
    let preview: (CGFloat?) -> Void
    let adjust: (CGFloat) -> Void
    let reset: () -> Void

    func makeNSView(context: Context) -> Grip { Grip() }

    func updateNSView(_ view: Grip, context: Context) {
        view.control = self
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.splitter)
        view.setAccessibilityLabel("Column \(column + 1) width")
        view.setAccessibilityValueDescription(String(format: "%.0f points", width))
        view.toolTip = "Drag to resize column. Double-click to reset table widths."
    }

    final class Grip: NSView {
        var control: MacColumnGrip?
        private var origin: CGFloat?
        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }

        override func draw(_ dirtyRect: NSRect) {
            let focused = window?.firstResponder === self
            (focused || origin != nil ? NSColor.controlAccentColor : .secondaryLabelColor).setFill()
            NSRect(x: bounds.midX - 0.5, y: 0, width: 1, height: bounds.height).fill()
            for x in [bounds.midX - 3, bounds.midX + 1] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 7, width: 2, height: 14),
                             xRadius: 1, yRadius: 1).fill()
            }
        }

        override func becomeFirstResponder() -> Bool { needsDisplay = true; return true }
        override func resignFirstResponder() -> Bool { needsDisplay = true; return true }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            if event.clickCount == 2 {
                origin = nil
                control?.reset()
            } else {
                origin = event.locationInWindow.x
            }
        }

        override func mouseDragged(with event: NSEvent) {
            guard let origin else { return }
            control?.preview((event.locationInWindow.x - origin) * (control?.rtl == true ? -1 : 1))
        }

        override func mouseUp(with event: NSEvent) {
            guard let origin else { return }
            self.origin = nil
            let distance = (event.locationInWindow.x - origin) * (control?.rtl == true ? -1 : 1)
            if distance == 0 { control?.preview(nil) } else { control?.adjust(distance) }
        }

        override func keyDown(with event: NSEvent) {
            switch event.specialKey {
            case .leftArrow: control?.adjust(control?.rtl == true ? 16 : -16)
            case .rightArrow: control?.adjust(control?.rtl == true ? -16 : 16)
            default: super.keyDown(with: event)
            }
        }

        @objc private func narrow() { control?.adjust(-16) }
        @objc private func widen() { control?.adjust(16) }
        @objc private func reset() { control?.reset() }
        override func accessibilityPerformIncrement() -> Bool { widen(); return true }
        override func accessibilityPerformDecrement() -> Bool { narrow(); return true }

        override func menu(for event: NSEvent) -> NSMenu? {
            let menu = NSMenu()
            menu.addItem(withTitle: "Narrow Column", action: #selector(narrow), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Widen Column", action: #selector(widen), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "Reset Table Widths", action: #selector(reset), keyEquivalent: "").target = self
            return menu
        }
    }
}
#else
private struct TableResizeGrip: View {
    let column: Int
    let width: CGFloat
    let active: Bool
    let adjust: (CGFloat) -> Void
    let reset: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 2) {
            Capsule().frame(width: 2, height: 14)
            Capsule().frame(width: 2, height: 14)
        }
        .foregroundStyle(active || focused ? Color.accentColor : Color.secondary)
        .frame(width: 16)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .focusable()
        .focused($focused)
        .onKeyPress(.leftArrow) { adjust(-16); return .handled }
        .onKeyPress(.rightArrow) { adjust(16); return .handled }
        .onTapGesture(count: 2, perform: reset)
        .contextMenu {
            Button("Narrow Column") { adjust(-16) }
            Button("Widen Column") { adjust(16) }
            Divider()
            Button("Reset Table Widths", action: reset)
        }
        .help("Drag to resize column. Double-click to reset table widths.")
        .accessibilityElement()
        .accessibilityLabel("Column \(column + 1) width")
        .accessibilityValue(String(format: "%.0f points", width))
        .accessibilityAdjustableAction { direction in
            adjust(direction == .increment ? 16 : -16)
        }
        .accessibilityAction(named: "Reset Table Widths", reset)
    }
}
#endif
