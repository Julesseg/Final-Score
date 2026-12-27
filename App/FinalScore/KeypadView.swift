import SwiftUI
import FinalScoreCore

/// What the keypad types into: the scorepad of a Rounds Match, or the Tally
/// pad of a Tally Match. What each key does is theirs to decide, in Core.
protocol KeypadTarget {
    var match: Match { get }
    var keypadText: String { get }
    mutating func type(_ digit: Int)
    mutating func deleteBackward()
    mutating func toggleSign()
    mutating func enterQuickScore(_ points: Int)
    mutating func adjust(by delta: Int)
    mutating func deselect()
}

extension Scorepad: KeypadTarget {}
extension TallyPad: KeypadTarget {}

enum KeypadLayout {
    case switchable
    case sideBySide
    case stacked
}

/// A running Match with its keypad docked under it, or beside it in landscape.
/// The keypad slides up from the bottom edge, or in from the trailing edge, as
/// it shows, and back out as it is put away, while the Match stretches or
/// shrinks to meet it. A plain fade under Reduce Motion.
struct KeypadDock<Content: View, Keypad: View>: View {
    let isShowingKeypad: Bool
    @ViewBuilder let content: Content
    @ViewBuilder let keypad: (Bool, KeypadLayout, CGFloat?) -> Keypad
    @ScaledMetric(relativeTo: .body) private var minimumContentHeight: CGFloat = 240
    @ScaledMetric(relativeTo: .title2) private var minimumSideBySideWidth: CGFloat = 600
    @State private var keypadHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let usesSidebar = proxy.size.width >= 520 && proxy.size.width > proxy.size.height
            let compactKeys = proxy.size.height < (usesSidebar ? 500 : 720)
            let layout: KeypadLayout = UIDevice.current.userInterfaceIdiom == .pad
                ? (usesSidebar || proxy.size.width < minimumSideBySideWidth ? .stacked : .sideBySide)
                : .switchable
            let maximumDockHeight = max(44, proxy.size.height - min(minimumContentHeight, proxy.size.height * 0.6))
            if usesSidebar {
                HStack(spacing: 0) {
                    content
                    if isShowingKeypad {
                        ScrollView(.vertical) {
                            keypad(compactKeys, layout, layout == .switchable ? nil : proxy.size.height)
                                .background(.bar)
                                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                                .padding(.horizontal, 12)
                                .frame(minHeight: proxy.size.height)
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("keypadContentArea")
                        }
                        .accessibilityIdentifier("keypadViewport")
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(width: compactKeys ? (layout == .switchable ? 320 : 304) : 384)
                        .transition(transition(from: .trailing))
                    }
                }
            } else {
                VStack(spacing: 0) {
                    content
                    if isShowingKeypad {
                        VStack(spacing: 0) {
                            Divider()
                            ScrollView(.vertical) {
                                keypad(compactKeys, layout, layout == .switchable ? nil : maximumDockHeight)
                                    .frame(maxWidth: .infinity)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                        keypadHeight = $0
                                    }
                            }
                            .accessibilityIdentifier("keypadViewport")
                            .scrollBounceBehavior(.basedOnSize)
                            .frame(height: min(
                                keypadHeight > 0 ? keypadHeight : proxy.size.height / 2,
                                maximumDockHeight
                            ))
                        }
                        .background(.bar, ignoresSafeAreaEdges: .bottom)
                        .transition(transition(from: .bottom))
                    }
                }
            }
        }
        // No bounce: overshooting would lift the keypad off the edge it slides from.
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35), value: isShowingKeypad)
    }

    /// Faded as it slides, so no sliver of it lingers over the home indicator.
    private func transition(from edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }
}

/// The keypad Override — digits, sign and delete — with the Game's Quick scores
/// above it and step adjustments beside it, all aimed at the selected Score.
struct KeypadView<Target: KeypadTarget>: View {
    @Binding var target: Target
    @Binding var showsQuickScores: Bool
    let title: String
    let nextTitle: String
    var isCompact = false
    var layout: KeypadLayout = .switchable
    var availableHeight: CGFloat? = nil
    let next: () -> Void
    @ScaledMetric(relativeTo: .title2) private var adjustmentWidth: CGFloat = 72
    @ScaledMetric(relativeTo: .headline) private var quickScoreWidth: CGFloat = 44
    @ScaledMetric(relativeTo: .title2) private var minimumQuickScoreWidth: CGFloat = 64
    @ScaledMetric(relativeTo: .title2) private var minimumPhoneQuickScoreWidth: CGFloat = 44
    @State private var keypadWidth: CGFloat = 0
    @State private var quickGridWidth: CGFloat = 0
    @State private var headerHeight: CGFloat = 44
    @State private var nextHeight: CGFloat = 44

    private var keyHeight: CGFloat {
        isCompact ? 44 : 52
    }

    private var spacing: CGFloat {
        isCompact ? 6 : 8
    }

    private var adjustColumnWidth: CGFloat {
        layout == .switchable && keypadWidth >= 600
            ? max(adjustmentWidth, (keypadWidth - 24 - spacing * 3) / 4) : adjustmentWidth
    }

    private var quickScores: [Int] {
        target.match.game.quickScores
    }

    private var showsBothKeypads: Bool {
        layout != .switchable && !quickScores.isEmpty
    }

    private var gridKeyMinimumWidth: CGFloat {
        max(44, showsBothKeypads ? minimumQuickScoreWidth : minimumPhoneQuickScoreWidth)
    }

    private var quickScoreColumns: Int {
        let fitting = max(1, Int((quickGridWidth + spacing) / (gridKeyMinimumWidth + spacing)))
        return showsBothKeypads ? fitting : min(4, fitting)
    }

    private var quickScoreRows: Int {
        max(1, (quickScores.count + quickScoreColumns - 1) / quickScoreColumns)
    }

    private var inputHeight: CGFloat {
        guard showsBothKeypads else { return digitsHeight }
        let available = max(numericPanelHeight, (availableHeight ?? 0) - headerHeight - spacing - 24)
        if layout == .stacked {
            return max(numericPanelHeight + spacing + keyHeight, available)
        }
        let needed = CGFloat(quickScoreRows) * keyHeight + CGFloat(quickScoreRows - 1) * spacing
        return max(numericPanelHeight, min(needed, available))
    }

    private var numericPanelHeight: CGFloat {
        digitsHeight + spacing + nextHeight
    }

    private var phoneFooterHeight: CGFloat {
        max(keyHeight, quickScoreWidth)
    }

    private var phonePanelHeight: CGFloat {
        digitsHeight + spacing + phoneFooterHeight
    }

    private var quickGridHeight: CGFloat {
        if layout == .switchable { return phonePanelHeight }
        return showsBothKeypads && layout == .stacked ? inputHeight - numericPanelHeight - spacing : inputHeight
    }

    var body: some View {
        VStack(spacing: spacing) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityIdentifier("keypadTitle")
                Spacer()
                Text(target.keypadText)
                    .font(.title2.bold().monospacedDigit())
                    .accessibilityIdentifier("keypadDisplay")
                Button("Hide Keypad", systemImage: "keyboard.chevron.compact.down") { target.deselect() }
                    .labelStyle(.iconOnly)
                    .accessibilityIdentifier("hideKeypadButton")
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            if showsBothKeypads {
                let panels = layout == .stacked
                    ? AnyLayout(VStackLayout(spacing: spacing))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
                panels {
                    quickScoreGrid
                        .frame(height: quickGridHeight)
                    VStack(spacing: spacing) {
                        HStack(spacing: spacing) {
                            digits
                            adjustmentKeys
                        }
                        .frame(height: digitsHeight)
                        nextButton
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { nextHeight = $0 }
                    }
                    .frame(width: layout == .sideBySide ? 4 * max(44, adjustmentWidth) + 3 * spacing : nil)
                }
                .frame(height: inputHeight)
            } else if layout == .switchable {
                HStack(alignment: .top, spacing: spacing) {
                    if showsQuickScores && !quickScores.isEmpty {
                        quickScoreGrid
                    } else {
                        VStack(spacing: spacing) {
                            digits
                                .frame(height: digitsHeight)
                            if !quickScores.isEmpty {
                                quickScoreRow
                                    .frame(height: phoneFooterHeight)
                            }
                        }
                    }
                    VStack(spacing: spacing) {
                        adjustmentKeys
                            .frame(height: digitsHeight)
                        compactNextButton
                    }
                }
                .frame(height: phonePanelHeight)
            } else {
                HStack(spacing: spacing) {
                    if showsQuickScores && !quickScores.isEmpty {
                        quickScoreGrid
                    } else {
                        digits
                    }
                    adjustmentKeys
                }
                .frame(height: digitsHeight)
            }
            if !showsBothKeypads && layout != .switchable {
                nextButton
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { nextHeight = $0 }
            }
        }
        .padding(12)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
            keypadWidth = $0
        }
    }

    private var modeButton: some View {
        Button {
            showsQuickScores.toggle()
        } label: {
            Label(showsQuickScores ? "Show Keypad" : "Show Quick Scores",
                  systemImage: showsQuickScores ? "keyboard" : "square.grid.3x3")
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("key.mode")
    }

    private var adjustmentKeys: some View {
        VStack(spacing: spacing) {
            key(Text("+\(step)"), identifier: "key.plusOne", fillsHeight: true) { target.adjust(by: step) }
                .accessibilityLabel("Add \(step)")
            key(Text("−\(step)"), identifier: "key.minusOne", fillsHeight: true) { target.adjust(by: -step) }
                .accessibilityLabel("Subtract \(step)")
            if !quickScores.isEmpty && !showsBothKeypads {
                modeButton
            }
        }
        .frame(width: adjustColumnWidth)
    }

    private var step: Int { target.match.game.adjustmentStep }

    private var digitsHeight: CGFloat { 4 * keyHeight + 3 * spacing }

    private var digits: some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { digits in
                GridRow {
                    ForEach(digits, id: \.self, content: digitKey)
                }
            }
            GridRow {
                if target.match.game.allowsNegative {
                    key(Text("±"), identifier: "key.sign") { target.toggleSign() }
                        .accessibilityLabel("Change sign")
                } else {
                    Color.clear.frame(height: keyHeight)
                }
                digitKey(0)
                key(Image(systemName: "delete.left"), identifier: "key.delete") { target.deleteBackward() }
                    .accessibilityLabel("Delete")
            }
        }
    }

    private var quickScoreGrid: some View {
        let rows = showsBothKeypads ? quickScoreRows : min(5, quickScoreRows)
        let height = max(keyHeight, (quickGridHeight - CGFloat(rows - 1) * spacing) / CGFloat(rows))
        let columns = showsBothKeypads
            ? [GridItem(.adaptive(minimum: gridKeyMinimumWidth), spacing: spacing)]
            : Array(repeating: GridItem(.flexible(minimum: gridKeyMinimumWidth), spacing: spacing), count: quickScoreColumns)
        return ScrollView(.vertical) {
            LazyVGrid(columns: columns, spacing: spacing) {
                ForEach(Array(quickScores.enumerated()), id: \.offset) { index, points in
                    Button { target.enterQuickScore(points) } label: {
                        Text("\(points)")
                            .font(.title2.bold().monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: height)
                            .background(.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("quickScore.\(index)")
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { quickGridWidth = $0 }
        .accessibilityIdentifier("quickScoreGrid")
    }

    private var nextButton: some View {
        Button(action: next) {
            Text(nextTitle)
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: keyHeight - 8)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("key.next")
    }

    private var compactNextButton: some View {
        Button(action: next) {
            Image(systemName: nextSymbol)
                .font(.headline)
                .frame(width: adjustColumnWidth, height: phoneFooterHeight)
                .foregroundStyle(.white)
                .background(.tint, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nextTitle)
        .accessibilityIdentifier("key.next")
    }

    private var nextSymbol: String {
        switch nextTitle {
        case "Done": "checkmark"
        case "New Round": "plus"
        default: "arrow.right"
        }
    }

    /// The Game's Quick scores in the order it declares them, spread across the
    /// keypad when they fit and scrolling sideways when they don't.
    private var quickScoreRow: some View {
        ViewThatFits(in: .horizontal) {
            quickScoreButtons
            ScrollView(.horizontal) {
                quickScoreButtons
            }
            .scrollIndicators(.hidden)
        }
    }

    private var quickScoreButtons: some View {
        HStack(spacing: spacing) {
            ForEach(Array(quickScores.enumerated()), id: \.offset) { index, points in
                // Drawn by hand rather than `.bordered`, whose padding would
                // push even four short values into scrolling on a landscape keypad.
                Button { target.enterQuickScore(points) } label: {
                    Text("\(points)")
                        .font(.headline.monospacedDigit())
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6)
                        .frame(minWidth: quickScoreWidth, maxWidth: .infinity, minHeight: keyHeight)
                        .background(.tint.opacity(0.15), in: Capsule())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("quickScore.\(index)")
            }
        }
    }

    private func digitKey(_ digit: Int) -> some View {
        key(Text("\(digit)"), identifier: "key.\(digit)") { target.type(digit) }
    }

    private func key(
        _ label: some View,
        identifier: String,
        fillsHeight: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label
                .font(.title2.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: keyHeight, maxHeight: fillsHeight ? .infinity : nil)
                .foregroundStyle(.primary)
                .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
