import SwiftUI
import FinalScoreCore

struct MatchSettingsView: View {
    let match: Match
    let roster: PlayerLibrary
    let onSave: (MatchLineup, GameDraft) -> Void
    @State private var lineup: MatchLineup
    @State private var newPlayers: [Player] = []
    init(match: Match, roster: PlayerLibrary, onSave: @escaping (MatchLineup, GameDraft) -> Void) {
        self.match = match
        self.roster = roster
        self.onSave = onSave
        _lineup = State(initialValue: MatchLineup(match))
    }

    var body: some View {
        GameFormView(draft: GameDraft(game: match.game), title: "Match Settings", lineupIsValid: lineup.isValid) { rules in
            let active = Set(lineup.teams.flatMap(\.players).map(\.id))
            for player in newPlayers where active.contains(player.id) {
                _ = roster.add(named: player.name, id: player.id)
            }
            onSave(lineup, rules)
        } matchSections: { rules in
            lineupSection(rules: rules)
            if rules.tracksDealer {
                Section("Dealer") {
                    Picker("Deal passes", selection: $lineup.rotation) {
                        Text("Clockwise").tag(Seating.Rotation.clockwise)
                        Text("Counter-clockwise").tag(Seating.Rotation.counterclockwise)
                    }
                }
            }
        }
    }

    private var candidates: [Player] {
        let snapshots = match.players + match.departedPlayers
        let ids = Set(snapshots.map(\.id))
        return snapshots + roster.players.filter { !ids.contains($0.id) } + newPlayers
    }

    private func lineupSection(rules: GameDraft) -> some View {
        Section {
            ForEach(Array(lineup.teams.enumerated()), id: \.element.id) { index, team in
                if match.game.teamPlay != .individual {
                    Text("Team \(index + 1)").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(team.players) { player in
                    HStack {
                        Text(player.name)
                        Spacer()
                        Button("Remove \(player.name)", systemImage: "minus.circle") {
                            lineup.remove(player.id)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.red)
                    }
                }
                if team.players.count < match.game.teamPlay.size {
                    addPlayerLink("Add Player to Team \(index + 1)", to: team.id)
                }
            }
            if lineup.canAddTeam {
                addPlayerLink(match.game.teamPlay == .individual ? "Add Player" : "Add Team", to: nil)
            }
        } header: {
            Text("Players")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text(rules.game.summary)
                if !lineup.isValid {
                    Text("Choose the required number of players and fill each team to save.")
                } else if match.game.teamPlay == .individual {
                    Text("Players who leave keep their scores and leave the standings. Adding them back restores their total.")
                } else {
                    Text("A substitute keeps the team’s total. Remove a player to open a seat on their team.")
                }
            }
        }
    }

    private func addPlayerLink(_ title: String, to team: Team.ID?) -> some View {
        let picked = Set(lineup.teams.flatMap(\.players).map(\.id))
        return NavigationLink {
            MatchPlayerPicker(candidates: candidates, playing: picked) { player in
                if !candidates.contains(where: { $0.id == player.id }) { newPlayers.append(player) }
                lineup.add(player, to: team)
            }
        } label: {
            Label(title, systemImage: "plus")
        }
    }
}

private struct MatchPlayerPicker: View {
    let candidates: [Player]
    let playing: Set<Player.ID>
    let onPick: (Player) -> Void
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("New Player") {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addName)
            }
            let available = candidates.filter { !playing.contains($0.id) }
            if !available.isEmpty {
                Section("Roster") {
                    ForEach(available) { player in
                        Button(player.name) { pick(player) }
                    }
                }
            }
        }
        .navigationTitle("Add Player")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: addName)
                    .disabled(trimmedName.isEmpty || existing.map { playing.contains($0.id) } == true)
            }
        }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var existing: Player? {
        candidates.first { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }
    }

    private func addName() {
        guard !trimmedName.isEmpty else { return }
        pick(existing ?? Player(name: trimmedName))
    }

    private func pick(_ player: Player) {
        guard !playing.contains(player.id) else { return }
        onPick(player)
        dismiss()
    }
}
