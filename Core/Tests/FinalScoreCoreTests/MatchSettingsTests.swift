import Foundation
import Testing
@testable import FinalScoreCore

@Suite("Mid-match settings")
struct MatchSettingsTests {
    private let players = ["Ada", "Grace", "Linus", "Marie"].map { Player(name: $0) }

    @Test func editingRoundPlayPreservesHistoryAndResumesAReturningPlayer() throws {
        let teams = players.prefix(3).map { Team(players: [$0]) }
        var pad = Scorepad(match: Match(game: .skyjo, teams: teams,
                                        seating: Seating(order: players.prefix(3).map(\.id), rotation: .clockwise)))
        pad.type(7)
        pad.next()
        pad.type(9)
        pad.startNewRound()
        let old = pad.match
        var lineup = MatchLineup(old)
        lineup.remove(players[0].id)
        lineup.add(players[3])
        lineup.rotation = .counterclockwise
        var rules = GameDraft(game: old.game)
        rules.direction = .highWins
        rules.endCondition = .roundCount(1)
        rules.pointsStep = 5
        rules.allowsNegative = false
        rules.addQuickScore(10)
        pad.updateSettings(lineup: lineup, rules: rules)

        let match = pad.match
        let joining = try #require(match.teams.last)
        #expect(match.id == old.id && match.startedAt == old.startedAt)
        #expect(match.game.name == old.game.name && match.game.isBuiltIn)
        #expect(match.game.adjustmentStep == 5 && match.game.quickScores == [10])
        #expect(!match.game.allowsNegative && match.game.direction == .highWins)
        #expect(match.rounds.map(\.scores) == old.rounds.map(\.scores))
        #expect(match.rounds.map(\.dealer) == old.rounds.map(\.dealer))
        #expect(!match.rounds[0].includes(joining.id))
        #expect(match.rounds[1].includes(joining.id))
        #expect(match.endConditionIsReached && !match.totalsArePartial)
        #expect(match.leaders == [teams[1]])
        #expect(match.total(for: teams[0].id) == 7)
        #expect(match.departedTeams == [teams[0]])
        #expect(pad.selection?.team == teams[1].id)
        #expect(match.accent(of: teams[2].id) == old.accent(of: teams[2].id))
        #expect(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match)) == match)
        pad.startNewRound()
        #expect(pad.match.rounds.last?.dealer == players[3].id)
        var returning = MatchLineup(pad.match)
        returning.add(players[0])
        pad.updateSettings(lineup: returning, rules: rules)
        #expect(pad.match.teams.last == teams[0])
        #expect(pad.match.total(for: teams[0].id) == 7)
        #expect(pad.match.departedTeams.isEmpty)
        #expect(!pad.match.rounds[1].includes(teams[0].id))
    }

    @Test func joiningAfterTheLastScoreLeavesThatRoundComplete() {
        let teams = players.prefix(2).map { Team(players: [$0]) }
        var pad = Scorepad(match: Match(game: .skyjo, teams: teams))
        pad.type(8)
        pad.next()
        pad.type(2)
        var rules = GameDraft(game: .skyjo)
        rules.endCondition = .roundCount(1)
        var lineup = MatchLineup(pad.match)
        lineup.add(players[2])
        pad.updateSettings(lineup: lineup, rules: rules)
        #expect(pad.match.endConditionIsReached)
        #expect(!pad.match.totalsArePartial)
        #expect(pad.nextStep == .newRound)
        pad.next()
        #expect(pad.match.rounds[1].includes(pad.match.teams[2].id))
    }

    @Test func backfillingAnAbsentTeamOnlyChangesTheEditedRound() throws {
        let teams = players.prefix(2).map { Team(players: [$0]) }
        var pad = Scorepad(match: Match(game: .skyjo, teams: teams))
        pad.type(7)
        pad.startNewRound()
        pad.startNewRound()
        var lineup = MatchLineup(pad.match)
        lineup.add(players[2])
        pad.updateSettings(lineup: lineup, rules: GameDraft(game: .skyjo))

        let saved = try JSONEncoder().encode(pad.match)
        pad = Scorepad(match: try JSONDecoder().decode(Match.self, from: saved))
        let joining = try #require(pad.match.teams.last?.id)
        let first = pad.match.rounds[0].id
        let position = Scorepad.Position(round: first, team: joining)
        let before = pad.match
        pad.select(position)
        #expect(pad.selection == position)
        pad.next()
        #expect(pad.match == before)

        pad.select(position)
        pad.type(0)
        #expect(pad.match.rounds[0].includes(joining))
        #expect(pad.match.rounds[0].points(for: joining) == 0)
        pad.type(6)
        #expect(pad.match.total(for: joining) == 6)
        #expect(pad.match.rounds[0].points(for: teams[0].id) == 7)
        #expect(pad.match.rounds.dropFirst() == before.rounds.dropFirst())
        #expect(!pad.match.totalsArePartial)
    }

    @Test func aSubstituteTakesTheVacatedSeatAndTheTeamKeepsItsScore() {
        let teams = [Team(players: [players[0], players[2]]), Team(players: [players[1], players[3]])]
        var pad = Scorepad(match: Match(game: .belote, teams: teams,
                                        seating: Seating(order: players.map(\.id), rotation: .clockwise)))
        pad.type(8)
        let old = pad.match
        var lineup = MatchLineup(old)
        lineup.remove(players[0].id)
        let rules = GameDraft(game: old.game)
        pad.updateSettings(lineup: lineup, rules: rules)
        #expect(pad.match == old)
        let substitute = Player(name: "Sam")
        lineup.add(substitute, to: teams[0].id)
        pad.updateSettings(lineup: lineup, rules: rules)
        #expect(pad.match.teams[0] == Team(id: teams[0].id, players: [substitute, players[2]]))
        #expect(pad.match.players == [substitute, players[1], players[2], players[3]])
        #expect(pad.match.teams[1] == teams[1])
        #expect(pad.match.rounds == old.rounds)
        #expect(pad.match.departedPlayers == [players[0]])
        pad.type(2)
        #expect(pad.match.total(for: teams[0].id) == 82)
        pad.startNewRound()
        #expect(pad.match.rounds.last?.dealer == substitute.id)
    }

    @Test func tallyHistoryKeepsItsOwnerAndFinishedMatchesRejectEdits() {
        let teams = players.prefix(3).map { Team(players: [$0]) }
        var pad = TallyPad(match: Match(game: .points, teams: teams))
        pad.select(.newScore(team: teams[0].id))
        pad.type(4)
        var lineup = MatchLineup(pad.match)
        lineup.remove(players[0].id)
        let rules = GameDraft(game: .points)
        pad.updateSettings(lineup: lineup, rules: rules)
        #expect(pad.selection == nil && pad.match.leaders.isEmpty)
        #expect(pad.match.tallyScores == [Score(team: teams[0].id, points: 4)])
        #expect(pad.match.team(id: teams[0].id) == teams[0])
        pad.endMatch()
        let finished = pad.match
        var changed = MatchLineup(finished)
        changed.add(players[3])
        pad.updateSettings(lineup: changed, rules: rules)
        #expect(pad.match == finished)
    }
}
