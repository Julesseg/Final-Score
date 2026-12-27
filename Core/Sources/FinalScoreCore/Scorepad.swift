import Foundation

/// A Match open on the scorepad, with the keypad Override aimed at one Team's
/// Score in one Round.
public struct Scorepad: Sendable {
    /// Where a Score sits on the scorepad.
    public struct Position: Hashable, Sendable {
        public let round: Round.ID
        public let team: Team.ID

        public init(round: Round.ID, team: Team.ID) {
            self.round = round
            self.team = team
        }
    }

    public private(set) var match: Match
    /// The Score the keypad is typing into; nil while the keypad is put away.
    public private(set) var selection: Position?
    private var typed = Override()

    /// Opens ready for the Round in play, on the first Team still unscored in
    /// it — or with the keypad away on an ended Match, which is only reopened
    /// to look at or to correct.
    public init(match: Match) {
        self.match = match
        if !match.isEnded {
            openRoundInPlay()
        }
    }

    public var keypadText: String {
        typed.text
    }

    /// Opens the keypad on a Score, as an Override.
    public mutating func select(_ position: Position) {
        guard let round = match.round(position.round),
              match.teams.contains(where: { $0.id == position.team }) else { return }
        selection = position
        typed = Override(points: round.points(for: position.team))
    }

    // Every key lands the Score as typed: there is no confirm step.

    public mutating func type(_ digit: Int) {
        typed.type(digit)
        land()
    }

    public mutating func deleteBackward() {
        typed.deleteBackward()
        land()
    }

    public mutating func toggleSign() {
        typed.toggleSign()
        land()
    }

    // A Quick score or a ±1 leaves the Score showing as if the Team had been
    // selected on it: the next digit replaces it, delete and sign edit it.

    /// Sets the Score to one of the Game's Quick scores. The keypad is never
    /// limited to them.
    public mutating func enterQuickScore(_ points: Int) {
        typed = Override(points: points)
        land()
    }

    /// The −1 / +1 keys, so 40 then +1 +1 lands 42. Never takes a Score below
    /// 0 in a Game without negatives, just as the keypad offers no sign key there.
    public mutating func adjust(by delta: Int) {
        let points = typed.points + delta
        guard match.game.allowsNegative || points >= 0 else { return }
        typed = Override(points: points)
        land()
    }

    /// What the Next key does from the selected Team.
    public enum NextStep: Sendable {
        /// Moves to the next Team in the same Round.
        case nextTeam
        /// Starts a new Round once the Round in play is complete.
        case newRound
        /// Puts the keypad away, after the last Team of an earlier Round or of
        /// an ended Match.
        case done
    }

    /// What Next does from the selected Team.
    public var nextStep: NextStep {
        if teamAfterSelection != nil { return .nextTeam }
        return isScoringLiveRound ? .newRound : .done
    }

    /// An untouched participating Team gets 0. An absent Team stays absent.
    public mutating func next() {
        guard let current = selection else { return }
        let step = nextStep
        if match.round(current.round)?.includes(current.team) == true { land() }
        switch step {
        case .nextTeam:
            teamAfterSelection.map { select(Position(round: current.round, team: $0)) }
        case .newRound:
            startNewRound()
        case .done:
            deselect()
        }
    }

    /// Puts the keypad away.
    public mutating func deselect() {
        selection = nil
    }

    public mutating func startNewRound() {
        match.startNewRound()
        deselect()
        openRoundInPlay()
    }

    /// Deletes a Round. A keypad on it moves to the Round in play, or goes away
    /// if nothing is left to score there or the Match is ended; anywhere else
    /// it stays put.
    public mutating func deleteRound(_ id: Round.ID) {
        match.deleteRound(id)
        guard selection?.round == id else { return }
        deselect()
        if !match.isEnded {
            openRoundInPlay()
        }
    }

    /// Ends the Match and puts the keypad away. Any Score can still be selected
    /// and corrected afterwards.
    public mutating func endMatch() {
        deselect()
        match.end()
    }

    /// Reassigns who deals a Round. The keypad stays where it is.
    public mutating func setDealer(_ player: Player.ID, inRound round: Round.ID) {
        match.setDealer(player, inRound: round)
    }

    public mutating func updateSettings(lineup: MatchLineup, rules: GameDraft) {
        match.updateSettings(lineup: lineup, rules: rules)
        if let selection, !match.teams.contains(where: { $0.id == selection.team }) {
            deselect()
            openRoundInPlay()
        }
    }

    public mutating func moveTeam(_ team: Team.ID, to destination: Int) {
        match.moveTeam(team, to: destination)
    }

    private var isScoringLiveRound: Bool {
        !match.isEnded && selection?.round == match.rounds.last?.id
    }

    private var teamAfterSelection: Team.ID? {
        guard let selection,
              let round = match.round(selection.round),
              let index = match.teams.firstIndex(where: { $0.id == selection.team })
        else { return nil }
        let following = match.teams.dropFirst(index + 1)
        guard isScoringLiveRound else {
            return following.first { round.includes($0.id) }?.id
        }
        let order = following + match.teams.prefix(through: index)
        return order.first { round.includes($0.id) && round.points(for: $0.id) == nil }?.id
    }

    private mutating func land() {
        guard let selection else { return }
        match.setScore(typed.points, for: selection.team, inRound: selection.round)
    }

    /// Opens the keypad on the first Team still unscored in the last Round.
    private mutating func openRoundInPlay() {
        guard let round = match.rounds.last,
              let team = match.unscoredTeams(in: round).first
        else { return }
        select(Position(round: round.id, team: team.id))
    }
}
