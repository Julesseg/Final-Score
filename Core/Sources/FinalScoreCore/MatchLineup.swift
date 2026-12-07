import Foundation

public struct MatchLineup: Sendable {
    private struct Seats: Sendable {
        var id: Team.ID
        var players: [Player?]

        var team: Team { Team(id: id, players: players.compactMap { $0 }) }
    }

    private let matchID: Match.ID
    let originalTeams: [Team]
    private let game: Game
    private let knownTeams: [Team]
    private var groups: [Seats]
    public var rotation: Seating.Rotation

    public init(_ match: Match) {
        matchID = match.id
        originalTeams = match.teams
        game = match.game
        knownTeams = match.teams + match.departedTeams
        groups = match.teams.map { Seats(id: $0.id, players: $0.players) }
        rotation = match.seating?.rotation ?? .clockwise
    }

    func belongs(to match: Match) -> Bool {
        matchID == match.id && originalTeams == match.teams
    }

    public var teams: [Team] { groups.map(\.team) }
    private var playerCount: Int { teams.reduce(0) { $0 + $1.players.count } }

    public var canAddTeam: Bool {
        playerCount + game.teamPlay.size <= game.playerCount.upperBound && !teams.contains { $0.players.isEmpty }
    }

    public var isValid: Bool {
        game.playerCount.contains(playerCount) && teams.allSatisfy {
            $0.players.isEmpty || $0.players.count == game.teamPlay.size
        }
    }

    public mutating func remove(_ player: Player.ID) {
        for index in groups.indices {
            guard let seat = groups[index].players.firstIndex(where: { $0?.id == player }) else { continue }
            if game.teamPlay == .individual {
                groups.remove(at: index)
            } else {
                groups[index].players[seat] = nil
            }
            return
        }
    }

    public mutating func add(_ player: Player, to team: Team.ID? = nil) {
        guard playerCount < game.playerCount.upperBound,
              !groups.contains(where: { $0.players.contains { $0?.id == player.id } })
        else { return }
        if let team {
            guard let index = groups.firstIndex(where: { $0.id == team }),
                  let seat = groups[index].players.firstIndex(of: nil) else { return }
            groups[index].players[seat] = player
        } else if canAddTeam {
            var seats = Array<Player?>(repeating: nil, count: game.teamPlay.size)
            seats[0] = player
            let previous = game.teamPlay == .individual ? knownTeams.first { $0.players.first?.id == player.id } : nil
            groups.append(Seats(id: previous?.id ?? UUID(), players: seats))
        }
    }
}
