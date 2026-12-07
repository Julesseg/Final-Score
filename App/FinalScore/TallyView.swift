import SwiftUI
import FinalScoreCore

/// A Tally Match: one large Total per Team with − / + for thumbs, the Total
/// itself opening the keypad for larger changes, and every Score recorded
/// behind a History disclosure. No Rounds and no Dealer. What each tap records
/// is `TallyPad`'s business, in Core. Each Team's card wears its own colour.
struct TallyView: View {
    @Binding var match: Match
    let roster: PlayerLibrary
    /// Sets up a Rematch of the Match, once it is ended.
    let onRematch: () -> Void
    @State private var pad: TallyPad
    @State private var isConfirmingEnd = false
    @State private var isShowingLeaderboard = false
    @State private var showsQuickScores = false
    @State private var isShowingHistory = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    init(match: Binding<Match>, roster: PlayerLibrary, onRematch: @escaping () -> Void) {
        self.roster = roster
        _match = match
        self.onRematch = onRematch
        _pad = State(initialValue: TallyPad(match: match.wrappedValue))
    }

    var body: some View {
        KeypadDock(isShowingKeypad: pad.selection != nil) {
            VStack(spacing: 0) {
                MatchBanner(match: pad.match, onEnd: { isConfirmingEnd = true }, onRematch: onRematch)
                board
            }
        } keypad: { isCompact, layout, availableHeight in
            keypad(isCompact: isCompact, layout: layout, availableHeight: availableHeight)
        }
        .tint(pad.match.game.accent.color)
        .celebrating(pad.match)
        .navigationTitle(pad.match.game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GameTitle(match: pad.match, roster: roster) { lineup, rules in
                pad.updateSettings(lineup: lineup, rules: rules)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Leaderboard", systemImage: "list.number") { isShowingLeaderboard = true }
                    .accessibilityIdentifier("leaderboardButton")
            }
            if !pad.match.isEnded {
                ToolbarItem(placement: .primaryAction) {
                    Button("End Match", systemImage: "flag.checkered") { isConfirmingEnd = true }
                        .accessibilityIdentifier("endMatchButton")
                }
            }
        }
        .sheet(isPresented: $isShowingLeaderboard) {
            LeaderboardView(match: pad.match)
        }
        .alert("End this Match?", isPresented: $isConfirmingEnd) {
            Button("Cancel", role: .cancel) {}
            Button("End Match") { pad.endMatch() }
        } message: {
            Text("Scores can still be corrected afterwards.")
        }
        .onChange(of: pad.match) { _, updated in
            match = updated
        }
    }

    private var teams: [Team] { pad.match.teams }
    private var isCompact: Bool { verticalSizeClass == .compact }

    // MARK: Board

    private var board: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(spacing: isCompact ? 12 : 16) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: isCompact ? 220 : 300), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
                            card(for: team, index: index)
                                .id(team.id)
                        }
                    }
                    history
                }
                .padding(isCompact ? 12 : 16)
            }
            // The keypad takes half the screen as it opens: keep the Team it
            // is typing for in view.
            .onChange(of: pad.selection) { _, selection in
                if case .newScore(let team) = selection {
                    withAnimation { scroller.scrollTo(team) }
                }
            }
        }
    }

    private func card(for team: Team, index: Int) -> some View {
        let total = pad.match.total(for: team.id)
        let isLeader = pad.match.leaders.contains { $0.id == team.id }
        let isSelected = pad.selectedTeam == team.id
        return VStack(spacing: isCompact ? 2 : 8) {
            HStack(spacing: 6) {
                Image(systemName: "crown.fill")
                    .font(.caption)
                    .foregroundStyle(pad.match.style(of: team.id))
                    .opacity(isLeader ? 1 : 0)
                    .accessibilityHidden(!isLeader)
                    .accessibilityLabel("Leading")
                    .accessibilityIdentifier("leader.\(index)")
                Text(team.name)
                    .font(.headline)
                    .foregroundStyle(pad.match.style(of: team.id))
                    .lineLimit(1)
                    .accessibilityIdentifier("teamName.\(index)")
                Spacer(minLength: 4)
            }
            HStack(spacing: 8) {
                if !pad.match.isEnded {
                    adjustButton(for: team, index: index, by: -1)
                }
                totalView(for: team, index: index, total: total)
                if !pad.match.isEnded {
                    adjustButton(for: team, index: index, by: 1)
                }
            }
        }
        .padding(isCompact ? 10 : 14)
        .background {
            RoundedRectangle(cornerRadius: 16).fill(.fill.quaternary)
            if isSelected {
                RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2)
            }
        }
        // − / + and the selected outline wear the Team's colour, like its Total.
        .tint(pad.match.style(of: team.id))
    }

    /// Tapping the Total opens the keypad on a new Score for its Team, while
    /// the Match is in play. Once ended it is only a number.
    @ViewBuilder
    private func totalView(for team: Team, index: Int, total: Int) -> some View {
        let number = Text("\(total)")
            .font(.system(size: isCompact ? 44 : 60, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(pad.match.style(of: team.id))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .scoreBump(on: total)
            .frame(maxWidth: .infinity)
        if pad.match.isEnded {
            number
                .accessibilityIdentifier("total.\(index)")
        } else {
            Button {
                pad.select(.newScore(team: team.id))
            } label: {
                number.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Enter a Score for \(team.name)")
            .accessibilityValue("\(total)")
            .accessibilityIdentifier("total.\(index)")
        }
    }

    /// Sized for thumbs: each tap records a Score of ±1.
    private func adjustButton(for team: Team, index: Int, by delta: Int) -> some View {
        let size: CGFloat = isCompact ? 52 : 64
        return Button {
            pad.adjustTotal(of: team.id, by: delta)
        } label: {
            Image(systemName: delta > 0 ? "plus" : "minus")
                .font(.title.bold())
                .frame(width: size, height: size)
                .background(.tint.opacity(0.15), in: Circle())
        }
        .buttonStyle(.borderless)
        .disabled(!pad.canAdjustTotal(of: team.id, by: delta))
        .accessibilityLabel(delta > 0 ? "Add 1 to \(team.name)" : "Subtract 1 from \(team.name)")
        .accessibilityIdentifier(delta > 0 ? "plus.\(index)" : "minus.\(index)")
    }

    // MARK: History

    /// Every Score recorded, newest first. Tapping one opens the keypad on it
    /// to correct it.
    private var history: some View {
        let scores = pad.match.tallyScores
        return DisclosureGroup(isExpanded: $isShowingHistory) {
            if scores.isEmpty {
                Text("No Scores yet")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(scores.indices.reversed(), id: \.self) { index in
                        historyRow(at: index)
                        Divider()
                    }
                }
            }
        } label: {
            HStack {
                Text("History")
                    .font(.headline)
                Text("\(scores.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("history")
    }

    private func historyRow(at index: Int) -> some View {
        let score = pad.match.tallyScores[index]
        let name = pad.match.team(id: score.team)?.name ?? ""
        let points = score.points.formatted(.number.sign(strategy: .always()))
        let isSelected = pad.selection == .recorded(index)
        return Button {
            pad.select(.recorded(index))
        } label: {
            HStack {
                Text(name)
                    .lineLimit(1)
                Spacer()
                Text(points)
                    .font(.body.bold().monospacedDigit())
                if let total = pad.match.totalAfterTallyScore(at: index) {
                    Text("→ \(total)")
                        .font(.body.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 48, alignment: .trailing)
                }
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8).fill(.tint.opacity(0.15))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(points)
        .accessibilityIdentifier("history.\(index)")
    }

    // MARK: Keypad

    private func keypad(isCompact: Bool, layout: KeypadLayout, availableHeight: CGFloat?) -> some View {
        KeypadView(
            target: $pad,
            showsQuickScores: $showsQuickScores,
            title: keypadTitle,
            nextTitle: "Done",
            isCompact: isCompact,
            layout: layout,
            availableHeight: availableHeight
        ) { pad.deselect() }
    }

    /// "Add to Grace" on a new Score, and the Team alone on one being corrected.
    private var keypadTitle: String {
        let name = pad.selectedTeam.flatMap { pad.match.team(id: $0) }?.name ?? ""
        return pad.isAddingScore ? "Add to \(name)" : name
    }
}
