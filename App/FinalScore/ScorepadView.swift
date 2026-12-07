import SwiftUI
import FinalScoreCore

/// The paper scorepad: one column per Team, one row per Round, Totals along
/// the bottom. Tapping a Score opens the keypad on it, however old the Round;
/// a Round's menu deletes it; the + row under the last Round
/// starts the next one while the Match is in play. What each gesture and key
/// does is `Scorepad`'s business, in Core. In a Game that tracks the Dealer, a
/// badge marks who deals each Round, and tapping it hands the deal to someone
/// else. Each Team's column wears its own colour, so its Total reads from
/// across the table.
struct ScorepadView: View {
    @Binding var match: Match
    let roster: PlayerLibrary
    /// Sets up a Rematch of the Match, once it is ended.
    let onRematch: () -> Void
    @State private var scorepad: Scorepad
    @State private var isConfirmingEnd = false
    @State private var isShowingLeaderboard = false
    @State private var showsQuickScores = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ScaledMetric(relativeTo: .headline) private var teamColumnWidth: CGFloat = 88
    @ScaledMetric(relativeTo: .title3) private var roundAndAddRowHeight: CGFloat = 104
    @State private var roundsLayout = RoundsLayout()
    @State private var horizontalOffset: CGFloat = 0
    @State private var columnDrag: ColumnDrag?

    private struct ColumnDrag {
        let team: Team.ID
        let translation: CGSize
    }

    init(match: Binding<Match>, roster: PlayerLibrary, onRematch: @escaping () -> Void) {
        self.roster = roster
        _match = match
        self.onRematch = onRematch
        _scorepad = State(initialValue: Scorepad(match: match.wrappedValue))
    }

    var body: some View {
        KeypadDock(isShowingKeypad: scorepad.selection != nil) {
            VStack(spacing: 0) {
                MatchBanner(match: scorepad.match, onEnd: { isConfirmingEnd = true }, onRematch: onRematch)
                grid
            }
        } keypad: { isCompact, layout, availableHeight in
            keypad(isCompact: isCompact, layout: layout, availableHeight: availableHeight)
        }
        .tint(game.accent.color)
        .celebrating(scorepad.match)
        .navigationTitle(game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GameTitle(match: scorepad.match, roster: roster) { lineup, rules in
                scorepad.updateSettings(lineup: lineup, rules: rules)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Leaderboard", systemImage: "list.number") { isShowingLeaderboard = true }
                    .accessibilityIdentifier("leaderboardButton")
            }
            if !scorepad.match.isEnded {
                ToolbarItem(placement: .primaryAction) {
                    Button("End Match", systemImage: "flag.checkered") { isConfirmingEnd = true }
                        .accessibilityIdentifier("endMatchButton")
                }
            }
        }
        .sheet(isPresented: $isShowingLeaderboard) {
            LeaderboardView(match: scorepad.match)
        }
        .alert("End this Match?", isPresented: $isConfirmingEnd) {
            Button("Cancel", role: .cancel) {}
            Button("End Match") { scorepad.endMatch() }
        } message: {
            Text(endMessage)
        }
        .onChange(of: scorepad.match) { _, updated in
            match = updated
        }
    }

    private var game: Game { scorepad.match.game }
    private var teams: [Team] { scorepad.match.teams }

    /// Warns when ending will give a Team still unscored in the last Round a 0.
    private var endMessage: String {
        let match = scorepad.match
        let unscored = match.rounds.last.map { match.unscoredTeams(in: $0) } ?? []
        let zeroes = unscored.isEmpty || unscored.count == teams.count
            ? ""
            : "\(unscored.map(\.name).formatted(.list(type: .and))) will score 0 this Round. "
        return zeroes + "Scores can still be corrected afterwards."
    }

    // MARK: Keypad

    private func keypad(isCompact: Bool, layout: KeypadLayout, availableHeight: CGFloat?) -> some View {
        KeypadView(target: $scorepad, showsQuickScores: $showsQuickScores, title: keypadTitle, nextTitle: nextTitle, isCompact: isCompact, layout: layout, availableHeight: availableHeight) { scorepad.next() }
    }

    /// "Grace · Round 2"
    private var keypadTitle: String {
        guard let selection = scorepad.selection,
              let team = teams.first(where: { $0.id == selection.team }),
              let round = scorepad.match.number(of: selection.round)
        else { return "" }
        return "\(team.name) · Round \(round)"
    }

    private var nextTitle: String {
        switch scorepad.nextStep {
        case .nextTeam: "Next"
        case .newRound: "New Round"
        case .done: "Done"
        }
    }

    // MARK: Grid

    private static let roundColumnWidth: CGFloat = 44
    private var abbreviatedNames: [Team.ID: String] { TeamLabels.abbreviations(for: teams) }

    private struct RoundsLayout: Equatable {
        var viewportHeight: CGFloat = 0
        var contentHeight: CGFloat = 0
    }

    private struct ScrollTarget: Hashable {
        let selection: Scorepad.Position?
        let width: CGFloat
        let height: CGFloat
        var contentHeight: CGFloat = 0
    }

    private var grid: some View {
        GeometryReader { proxy in
            let columnWidth = max(
                max(teamColumnWidth, CGFloat(abbreviatedNames.values.map(\.count).max() ?? 1) * teamColumnWidth / 6 + 16),
                (proxy.size.width - Self.roundColumnWidth) / CGFloat(max(teams.count, 1))
            )
            let contentWidth = Self.roundColumnWidth + columnWidth * CGFloat(teams.count)
            ScrollViewReader { horizontalScroller in
                ScrollView(.horizontal) {
                    VStack(spacing: 0) {
                        header(columnWidth: columnWidth)
                        Divider()
                        ScrollViewReader { scroller in
                            List {
                                ForEach(Array(scorepad.match.rounds.enumerated()), id: \.element.id) { index, round in
                                    row(round, number: index + 1, columnWidth: columnWidth)
                                        .id(round.id)
                                }
                                if !scorepad.match.isEnded {
                                    newRoundRow(visibleWidth: proxy.size.width)
                                        .id(Self.newRoundRowID)
                                }
                            }
                            .listStyle(.plain)
                            .accessibilityIdentifier("roundsViewport")
                            .onScrollGeometryChange(for: RoundsLayout.self) {
                                RoundsLayout(viewportHeight: $0.containerSize.height, contentHeight: $0.contentSize.height)
                            } action: { _, layout in
                                roundsLayout = layout
                            }
                            .task(id: ScrollTarget(selection: scorepad.selection, width: columnWidth, height: roundsLayout.viewportHeight, contentHeight: roundsLayout.contentHeight)) {
                                await Task.yield()
                                guard !Task.isCancelled, let selection = scorepad.selection else { return }
                                if selection.round == scorepad.match.rounds.last?.id,
                                   !scorepad.match.isEnded,
                                   roundsLayout.viewportHeight >= roundAndAddRowHeight {
                                    scroller.scrollTo(Self.newRoundRowID, anchor: .bottom)
                                } else {
                                    scroller.scrollTo(selection.round, anchor: .center)
                                }
                            }
                        }
                        Divider()
                        totals(columnWidth: columnWidth)
                    }
                    .frame(width: max(contentWidth, proxy.size.width), height: proxy.size.height)
                }
                .accessibilityIdentifier("scorepadViewport")
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, offset in
                    horizontalOffset = offset
                }
                .task(id: ScrollTarget(selection: scorepad.selection, width: proxy.size.width, height: proxy.size.height)) {
                    await Task.yield()
                    guard !Task.isCancelled, let selection = scorepad.selection else { return }
                    horizontalScroller.scrollTo(selection.team, anchor: .center)
                }
            }
        }
    }

    private func header(columnWidth: CGFloat) -> some View {
        let preview = previewTeams(columnWidth: columnWidth)
        return HStack(spacing: 0) {
            Text("#")
                .foregroundStyle(.secondary)
                .frame(width: Self.roundColumnWidth)
            ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
                let previewIndex = preview.firstIndex(where: { $0.id == team.id }) ?? index
                let isDragging = columnDrag?.team == team.id
                if scorepad.match.isEnded {
                    teamName(team, index: index, columnWidth: columnWidth)
                } else {
                    teamName(team, index: index, columnWidth: columnWidth)
                        .background {
                            if isDragging {
                                RoundedRectangle(cornerRadius: 8).fill(.regularMaterial)
                            }
                        }
                        .offset(
                            x: isDragging ? columnDrag?.translation.width ?? 0 : CGFloat(previewIndex - index) * columnWidth,
                            y: isDragging ? columnDrag?.translation.height ?? 0 : 0
                        )
                        .animation(isDragging ? nil : .snappy(duration: 0.16), value: preview.map(\.id))
                        .zIndex(isDragging ? 1 : 0)
                        .overlay {
                            ColumnReorderGesture { translation in
                                columnDrag = translation.map { ColumnDrag(team: team.id, translation: $0) }
                            } onEnded: { translation in
                                withAnimation {
                                    if let destination = insertionIndex(for: ColumnDrag(team: team.id, translation: translation), columnWidth: columnWidth) {
                                        scorepad.moveTeam(team.id, to: destination)
                                    }
                                    columnDrag = nil
                                }
                            }
                        }
                        .accessibilityHint("Hold and drag to move this column")
                        .accessibilityActions {
                            if index > 0 {
                                Button("Move left") {
                                    withAnimation { scorepad.moveTeam(team.id, to: index - 1) }
                                }
                            }
                            if index + 1 < teams.count {
                                Button("Move right") {
                                    withAnimation { scorepad.moveTeam(team.id, to: index + 1) }
                                }
                            }
                        }
                }
            }
        }
    }

    private func previewTeams(columnWidth: CGFloat) -> [Team] {
        guard let columnDrag, let destination = insertionIndex(for: columnDrag, columnWidth: columnWidth) else { return teams }
        return scorepad.match.teams(moving: columnDrag.team, to: destination)
    }

    private func insertionIndex(for columnDrag: ColumnDrag, columnWidth: CGFloat) -> Int? {
        guard abs(columnDrag.translation.height) < 44,
              let source = teams.firstIndex(where: { $0.id == columnDrag.team })
        else { return nil }
        return min(teams.count - 1, max(0, source + Int((columnDrag.translation.width / columnWidth).rounded())))
    }

    private func teamName(_ team: Team, index: Int, columnWidth: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            Text(team.name)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(team.name)
                .accessibilityIdentifier("teamName.\(index)")
            Text(abbreviatedNames[team.id] ?? team.name)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(team.name)
                .accessibilityIdentifier("teamName.\(index)")
        }
        .font(.headline)
        .foregroundStyle(scorepad.match.style(of: team.id))
        .padding(.horizontal, 4)
        .frame(width: columnWidth)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .id(team.id)
    }

    private func row(_ round: Round, number: Int, columnWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text("\(number)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(scorepad.match.isPartlyFilled(round) ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                if let dealer = scorepad.match.departedPlayers.first(where: { $0.id == round.dealer }) {
                    dealerBadge(dealer, in: round, roundNumber: number)
                }
            }
            .frame(width: Self.roundColumnWidth)
            ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
                score(of: team, in: round, roundNumber: number, teamIndex: index)
                    .frame(width: columnWidth)
            }
        }
        .padding(.vertical, 2)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .contextMenu {
            deleteButton(for: round)
        }
    }

    private static let newRoundRowID = "newRoundRow"

    /// Where the next Round's row will go: a faint, dashed cell across the
    /// whole width, shaped like a Score's, whose + starts it, giving 0 to every
    /// Team still unscored in the Round before. The + centres on the screen,
    /// not on a grid of Teams wider than it.
    private func newRoundRow(visibleWidth: CGFloat) -> some View {
        Button {
            scorepad.startNewRound()
        } label: {
            Image(systemName: "plus")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: max(visibleWidth - 6, 0), height: 44)
                .offset(x: horizontalOffset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 8).fill(.tint.opacity(0.05))
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(.tint.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                }
                .contentShape(RoundedRectangle(cornerRadius: 8))
                .padding(.horizontal, 3)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 2)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .accessibilityLabel("New Round")
        .accessibilityIdentifier("newRoundButton")
    }

    private func deleteButton(for round: Round) -> some View {
        Button("Delete Round", systemImage: "trash", role: .destructive) {
            withAnimation { scorepad.deleteRound(round.id) }
        }
    }

    private func score(of team: Team, in round: Round, roundNumber: Int, teamIndex: Int) -> some View {
        let position = Scorepad.Position(round: round.id, team: team.id)
        let points = round.points(for: team.id)
        let isSelected = scorepad.selection == position
        return Button {
            scorepad.select(position)
        } label: {
            Group {
                if let points {
                    Text("\(points)")
                } else if !round.includes(team.id) {
                    Text("–").foregroundStyle(.tertiary)
                } else if isSelected {
                    Text("0").foregroundStyle(.tertiary)
                } else {
                    Text("·").foregroundStyle(.quaternary)
                }
            }
            .font(.title3.monospacedDigit())
            // Never truncated: a rolling number caught by the columns widening,
            // as the keypad goes away, could otherwise stick as "…".
            .fixedSize(horizontal: true, vertical: false)
            // On the cell rather than its number, so a first Score bumps too.
            .scoreBump(on: points)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8).fill(.tint.opacity(0.15))
                    RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
            .padding(.horizontal, 3)
        }
        .buttonStyle(.plain)
        .contextMenu {
            deleteButton(for: round)
        }
        .accessibilityIdentifier("score.\(roundNumber).\(teamIndex)")
        .accessibilityLabel("\(team.name), Round \(roundNumber)")
        .disabled(!round.includes(team.id))
        .accessibilityValue(points.map(String.init) ?? (round.includes(team.id) ? "Not scored" : "Did not play"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .overlay(alignment: .topLeading) {
            if let dealer = team.players.first(where: { $0.id == round.dealer }) {
                dealerBadge(dealer, in: round, roundNumber: roundNumber)
            }
        }
    }

    /// Marks the Round's Dealer. Tapping it picks someone else to deal — a
    /// misdeal, or "the loser deals" — and later Rounds pass the deal on from them.
    private func dealerBadge(_ dealer: Player, in round: Round, roundNumber: Int) -> some View {
        let choice = Binding<Player.ID>(
            get: { dealer.id },
            set: { scorepad.setDealer($0, inRound: round.id) }
        )
        return Menu {
            Picker("Who deals Round \(roundNumber)?", selection: choice) {
                ForEach(scorepad.match.players + scorepad.match.departedPlayers.filter { $0.id == dealer.id }) { player in
                    Text(player.name).tag(player.id)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Text("D")
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(.tint, in: Circle())
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .disabled(scorepad.match.seating == nil)
        .accessibilityIdentifier("dealer.\(roundNumber)")
        .accessibilityLabel("Dealer, Round \(roundNumber)")
        .accessibilityValue(dealer.name)
    }

    private func totals(columnWidth: CGFloat) -> some View {
        let match = scorepad.match
        let leaders = Set(match.leaders.map(\.id))
        // Partial Totals make a partial leader: both are muted until the Round
        // is in, though never so far that a Total stops reading across the table.
        let isPartial = match.totalsArePartial
        let isCompact = verticalSizeClass == .compact
        return VStack(spacing: isCompact ? 0 : 4) {
            HStack(spacing: 0) {
                Text("Σ")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: Self.roundColumnWidth)
                    .accessibilityLabel("Totals")
                ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
                    VStack(spacing: 0) {
                        Image(systemName: isPartial ? "crown" : "crown.fill")
                            .font(.caption)
                            .foregroundStyle(isPartial ? AnyShapeStyle(.secondary) : AnyShapeStyle(match.style(of: team.id)))
                            .opacity(leaders.contains(team.id) ? 1 : 0)
                            .accessibilityHidden(!leaders.contains(team.id))
                            .accessibilityLabel("Leading")
                            .accessibilityIdentifier("leader.\(index)")
                        let total = match.total(for: team.id)
                        // Large enough to read from across the table, and
                        // shrunk only when a long Total meets a narrow column.
                        Text("\(total)")
                            .font(.system(size: isCompact ? 34 : 44, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(match.style(of: team.id).opacity(isPartial ? 0.7 : 1))
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .padding(.horizontal, 4)
                            .scoreBump(on: total)
                            .accessibilityIdentifier("total.\(index)")
                    }
                    .frame(width: columnWidth)
                }
            }
            if let partial = match.rounds.first(where: match.isPartlyFilled),
               let number = match.number(of: partial.id) {
                Label("Partial Totals — Round \(number) isn't fully scored", systemImage: "hourglass")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("partialTotalsNotice")
            }
        }
        .padding(.vertical, isCompact ? 4 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
