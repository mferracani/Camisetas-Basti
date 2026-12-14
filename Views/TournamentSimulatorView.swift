import Foundation
import SwiftUI

struct TournamentSimulatorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCountryId = "wc26"
    @State private var bracket = TournamentBracket.empty
    @State private var shortLeague: ShortLeague?
    @State private var pickingLeagueClub = false
    @State private var mode: TournamentPlayMode = .manual
    @State private var activeSimulation: MatchSimulationContext?
    @State private var wcScores: [String: FixtureScore] = [:]
    @State private var wcCover: WCCover?
    @State private var worldCup = WorldCup2026Fixture()
    @State private var selectedRandomTeamIds = WorldCup2026Fixture.defaultRandomTeamIds
    @State private var isWorldCupRandomized = false
    @State private var showingWorldCupTeamEditor = false

    private var tournaments: [Country] {
        CAMI_DATA.countries
    }

    private var isWorldCup: Bool {
        selectedCountryId == "wc26"
    }

    private var selectedCountry: Country {
        CAMI_DATA.country(id: selectedCountryId) ?? tournaments[0]
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "#263645"), Color(hex: "#1C2833")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 18) {
                    header(width: geo.size.width)

                    HStack(spacing: 14) {
                        LeaguePicker(leagues: tournaments, selectedCountryId: $selectedCountryId) {
                            onTournamentChange()
                        }

                        TournamentModePicker(mode: $mode)
                            .textCase(shortLeague == nil ? nil : .uppercase)

                        Button {
                            SoundManager.shared.playTap()
                            if isWorldCup { simulateAllWC() }
                            else if shortLeague != nil { pickingLeagueClub = true }
                            else { generateBracket() }
                        } label: {
                            HStack(spacing: 10) {
                                if let league = shortLeague {
                                    Image(systemName: "heart.fill")
                                    if let id = league.favorite,
                                       let club = CAMI_DATA.team(countryId: selectedCountryId, teamId: id) {
                                        FootballBadge(crest: club.crest, size: 34)
                                        Text(club.short.uppercased())
                                    } else {
                                        Text("MI EQUIPO")
                                    }
                                } else {
                                    Image(systemName: isWorldCup ? "dice.fill" : "shuffle")
                                    Text(isWorldCup ? "SIMULAR TODO" : "ARMAR LLAVES")
                                }
                            }
                            .font(.custom("Nunito-Black", size: 18))
                            .foregroundColor(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 56)
                            .background(Color(hex: "#FF7B3D"))
                            .cornerRadius(18)
                            .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(isWorldCup ? "tournament.simulateAll" :
                            (shortLeague == nil ? "tournament.drawCup" : "league.pickClub"))
                    }
                    .frame(maxWidth: 1120)

                    if isWorldCup {
                        WorldCupTournamentBoard(
                            mode: mode,
                            size: geo.size,
                            tournament: worldCup,
                            scores: wcScores,
                            onPlay: { context in
                                SoundManager.shared.playTap()
                                wcCover = .sim(context)
                            },
                            onManualPick: { matchId, side in
                                manualPickWC(matchId: matchId, side: side)
                            }
                        )
                        .frame(maxWidth: 1220, maxHeight: .infinity)
                    } else if let league = Binding($shortLeague) {
                        ShortLeagueBoard(league: league, pickingClub: $pickingLeagueClub, mode: mode)
                            .id(selectedCountryId)
                            .frame(maxWidth: 1120, maxHeight: .infinity)
                    } else {
                        TournamentBracketBoard(
                            bracket: $bracket,
                            title: selectedCountry.name,
                            size: geo.size,
                            mode: mode
                        ) { context in
                            activeSimulation = context
                        }
                        .frame(maxWidth: 1220, maxHeight: .infinity)
                    }
                }
                .padding(.horizontal, 34)
                .padding(.top, 22)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            if !isWorldCup, bracket.roundOf16.allSatisfy({ $0.home == nil && $0.away == nil }) {
                generateBracket()
            }
        }
        .fullScreenCover(item: $activeSimulation) { context in
            if let home = context.match.home, let away = context.match.away {
                MatchSimulationModal(home: home, away: away) { result in
                    bracket.applySimulation(context: context, result: result)
                    activeSimulation = nil
                }
            }
        }
        .fullScreenCover(item: $wcCover) { cover in
            switch cover {
            case .sim(let context):
                MatchSimulationModal(
                    home: context.homeTeam,
                    away: context.awayTeam,
                    homeFlag: context.homeFlag,
                    awayFlag: context.awayFlag,
                    showsPenaltyShootout: context.isKnockout
                ) { result in
                    finishWCSim(context, result: result)
                }
            case .champion(let team, let flag):
                WCChampionCover(champion: team, flag: flag) { wcCover = nil }
            }
        }
        .sheet(isPresented: $showingWorldCupTeamEditor) {
            WorldCupTeamEditorSheet(
                selectedTeamIds: $selectedRandomTeamIds,
                lockedTeamIds: WorldCup2026Fixture.lockedRandomTeamIds,
                teams: WorldCup2026Fixture.randomTeamPool
            )
        }
        .onChange(of: selectedRandomTeamIds) { _ in
            guard isWorldCup && isWorldCupRandomized else { return }
            worldCup = WorldCup2026Fixture(randomTeamIds: selectedRandomTeamIds)
            wcScores.removeAll()
        }
    }

    private func header(width: CGFloat) -> some View {
        HStack {
            BackButton {
                dismiss()
            }
            Spacer()
            VStack(spacing: 2) {
                Text(shortLeague == nil ? "SIMULAR TORNEO" : "LIGA CORTA")
                    .font(.custom("Nunito-Black", size: min(width * 0.034, 42)))
                    .foregroundColor(.white)
                Text(shortLeague != nil && mode == .manual ? "TOCÁ UN ESCUDO O ELEGÍ EMPATE" : mode.subtitle)
                    .font(.custom("Nunito-Black", size: 14))
                    .foregroundColor(.white.opacity(0.62))
            }
            Spacer()
            if isWorldCup {
                HStack(spacing: 10) {
                    Button {
                        SoundManager.shared.playTap()
                        showingWorldCupTeamEditor = true
                    } label: {
                        Label("EQUIPOS", systemImage: "person.2.badge.gearshape.fill")
                    }
                    .buttonStyle(WorldCupHeaderButtonStyle(isPrimary: false))
                    .accessibilityLabel("Cambiar equipos del sorteo aleatorio")

                    Button {
                        randomizeWorldCupGroups()
                    } label: {
                        Label(isWorldCupRandomized ? "NUEVO SORTEO" : "ALEATORIO", systemImage: "shuffle")
                    }
                    .buttonStyle(WorldCupHeaderButtonStyle(isPrimary: isWorldCupRandomized))
                    .accessibilityLabel("Mezclar grupos de forma aleatoria")

                    Button {
                        resetWorldCupFixture()
                    } label: {
                        Label("ORIGINAL", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(WorldCupHeaderButtonStyle(isPrimary: !isWorldCupRandomized))
                    .accessibilityLabel(isWorldCupRandomized ? "Volver al fixture real" : "Limpiar resultados")
                }
            } else {
                HStack(spacing: 4) {
                    formatButton(league: false)
                    formatButton(league: true)
                }
                .padding(4)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
            }
        }
    }

    private func formatButton(league: Bool) -> some View {
        let selected = (shortLeague != nil) == league
        return Button {
            guard !selected else { return }
            SoundManager.shared.playTap()
            shortLeague = league ? ShortLeague.load(countryID: selectedCountryId) : nil
        } label: {
            Label(league ? "LIGA" : "COPA", systemImage: league ? "list.number" : "trophy.fill")
                .font(.custom("Nunito-Black", size: 16))
                .frame(minWidth: 94, minHeight: 56)
                .foregroundColor(selected ? Color(hex: "#20323F") : .white)
                .background(selected ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(league ? "tournament.league" : "tournament.cup")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func generateBracket() {
        let teams = CAMI_DATA.teams(for: selectedCountryId).shuffled()
        bracket = TournamentBracket(seedTeams: teams)
    }

    private func resetBracket() {
        bracket = .empty
        generateBracket()
    }

    // MARK: - World Cup

    private func onTournamentChange() {
        if shortLeague != nil {
            shortLeague = isWorldCup ? nil : ShortLeague.load(countryID: selectedCountryId)
        }
        if isWorldCup {
            wcScores.removeAll()
        } else {
            resetBracket()
        }
    }

    private func randomizeWorldCupGroups() {
        SoundManager.shared.playTap()
        worldCup = WorldCup2026Fixture(randomTeamIds: selectedRandomTeamIds)
        wcScores.removeAll()
        isWorldCupRandomized = true
    }

    private func resetWorldCupFixture() {
        SoundManager.shared.playTap()
        worldCup = WorldCup2026Fixture()
        wcScores.removeAll()
        isWorldCupRandomized = false
    }

    private func manualPickWC(matchId: String, side: MatchSide) {
        SoundManager.shared.playTap()
        wcScores[matchId] = FixtureScore(home: side == .home ? 1 : 0, away: side == .home ? 0 : 1)
        crownWorldCupChampionIfNeeded(matchId: matchId)
    }

    private func finishWCSim(_ context: WorldCupSimContext, result: MatchSimulationResult) {
        var score = FixtureScore(home: result.homeGoals, away: result.awayGoals)
        if context.isKnockout && result.homeGoals == result.awayGoals {
            score.penaltyWinnerId = (result.winner.id == context.homeTeam.id) ? context.homeFixtureId : context.awayFixtureId
        }
        wcScores[context.matchId] = score
        if context.matchId == "wc26_m104", let champion = worldCup.champion(scores: wcScores) {
            wcCover = .champion(team: worldCupTeam(for: champion), flag: champion.flag)
        } else {
            wcCover = nil
        }
    }

    private func crownWorldCupChampionIfNeeded(matchId: String) {
        guard matchId == "wc26_m104", let champion = worldCup.champion(scores: wcScores) else { return }
        wcCover = .champion(team: worldCupTeam(for: champion), flag: champion.flag)
    }

    private func simulateAllWC() {
        var newScores = wcScores

        for group in worldCup.groups {
            for match in group.matches where newScores[match.id]?.isComplete != true {
                let result = MatchSimulationFactory.makeResult(
                    home: worldCupTeam(for: match.home),
                    away: worldCupTeam(for: match.away)
                )
                newScores[match.id] = FixtureScore(home: result.homeGoals, away: result.awayGoals)
            }
        }

        // Each pass resolves one knockout round; five rounds need at most five passes.
        for _ in 0..<6 {
            let bracket = worldCup.knockoutBracket(scores: newScores)
            var changed = false
            for round in bracket.rounds {
                for match in round.matches {
                    guard let home = match.home, let away = match.away else { continue }
                    if newScores[match.id]?.isComplete == true { continue }
                    let homeTeam = worldCupTeam(for: home)
                    let awayTeam = worldCupTeam(for: away)
                    let result = MatchSimulationFactory.makeResult(home: homeTeam, away: awayTeam)
                    var score = FixtureScore(home: result.homeGoals, away: result.awayGoals)
                    if result.homeGoals == result.awayGoals {
                        score.penaltyWinnerId = (result.winner.id == homeTeam.id) ? home.id : away.id
                    }
                    newScores[match.id] = score
                    changed = true
                }
            }
            if !changed { break }
        }

        wcScores = newScores
        if let champion = worldCup.champion(scores: newScores) {
            wcCover = .champion(team: worldCupTeam(for: champion), flag: champion.flag)
        }
    }
}

// MARK: - Short domestic seasons

/// One round robin per division. Store IDs and scores only, never a copy of
/// the kit catalogue or the elimination bracket.
struct ShortLeague: Codable, Equatable {
    struct Game: Identifiable, Equatable {
        let season: Int
        let division: Int
        let day: Int
        let home: String
        let away: String
        var id: String { "\(season).\(division).\(day).\(home).\(away)" }
    }

    struct Score: Codable, Equatable {
        let home: Int
        let away: Int
    }

    struct Row: Identifiable {
        let id: String
        let drawOrder: Int
        var played = 0
        var points = 0
        var goals = 0
        var difference = 0

        mutating func add(_ scored: Int, against conceded: Int) {
            played += 1
            goals += scored
            difference += scored - conceded
            points += scored == conceded ? 1 : (scored > conceded ? 3 : 0)
        }
    }

    let countryID: String
    private(set) var divisions: [[String]]
    private(set) var season = 1
    private(set) var results: [String: Score] = [:]
    private(set) var favorite: String?

    init(countryID: String, drawnIDs: [String]) {
        self.countryID = countryID
        let count = max(1, (drawnIDs.count + 5) / 6)
        var groups = Array(repeating: [String](), count: count)
        for (i, id) in drawnIDs.enumerated() { groups[i % count].append(id) }
        divisions = groups
    }

    var favoriteDivision: Int? {
        guard let favorite else { return nil }
        return divisions.firstIndex { $0.contains(favorite) }
    }

    mutating func follow(_ team: String) {
        if divisions.contains(where: { $0.contains(team) }) { favorite = team }
    }

    var dayCount: Int {
        divisions.map { $0.count - ($0.count.isMultiple(of: 2) ? 1 : 0) }.max() ?? 0
    }

    /// Circle method. In an odd division the missing opponent is the bye.
    func games(on day: Int, in division: Int) -> [Game] {
        guard divisions.indices.contains(division), day >= 0 else { return [] }
        var seats = divisions[division].map(Optional.some)
        if !seats.count.isMultiple(of: 2) { seats.insert(nil, at: 0) }
        guard day < seats.count - 1 else { return [] }
        for _ in 0..<day {
            let last = seats.removeLast()
            seats.insert(last, at: 1)
        }
        return (0..<(seats.count / 2)).compactMap { slot in
            guard let a = seats[slot], let b = seats[seats.count - 1 - slot] else { return nil }
            // Alternate the fixed team's home dates. With an odd number of
            // clubs the fixed slot is the bye, so every club hosts twice.
            let reverse = (slot == 0 ? day : slot).isMultiple(of: 2)
            return Game(season: season, division: division, day: day,
                        home: reverse ? b : a, away: reverse ? a : b)
        }
    }

    private func games(on day: Int) -> [Game] {
        divisions.indices.flatMap { games(on: day, in: $0) }
    }

    var currentDay: Int {
        (0..<dayCount).first { day in
            games(on: day).contains { results[$0.id] == nil }
        } ?? dayCount
    }

    var finished: Bool { currentDay == dayCount }

    @discardableResult
    mutating func record(_ game: Game, home: Int, away: Int) -> Bool {
        guard game.day == currentDay, results[game.id] == nil,
              (0...99).contains(home), (0...99).contains(away),
              games(on: game.day, in: game.division).contains(game) else { return false }
        results[game.id] = Score(home: home, away: away)
        return true
    }

    mutating func completeDay() {
        let day = currentDay
        for game in games(on: day) where results[game.id] == nil {
            guard let home = CAMI_DATA.team(countryId: countryID, teamId: game.home),
                  let away = CAMI_DATA.team(countryId: countryID, teamId: game.away) else { continue }
            let result = MatchSimulationFactory.makeResult(home: home, away: away)
            // Draws are final in the table. Ignore the knockout tiebreaker.
            results[game.id] = Score(home: result.homeGoals, away: result.awayGoals)
        }
    }

    func standings(in division: Int) -> [Row] {
        guard divisions.indices.contains(division) else { return [] }
        var rows = divisions[division].enumerated().map { Row(id: $1, drawOrder: $0) }
        for day in 0..<dayCount {
            for game in games(on: day, in: division) {
                guard let score = results[game.id],
                      let home = rows.firstIndex(where: { $0.id == game.home }),
                      let away = rows.firstIndex(where: { $0.id == game.away }) else { continue }
                rows[home].add(score.home, against: score.away)
                rows[away].add(score.away, against: score.home)
            }
        }
        return rows.sorted { a, b in
            if a.points != b.points { return a.points > b.points }
            if a.difference != b.difference { return a.difference > b.difference }
            if a.goals != b.goals { return a.goals > b.goals }
            return a.drawOrder < b.drawOrder
        }
    }

    mutating func advanceSeason() {
        guard finished, !divisions.isEmpty else { return }
        // Compute all tables before the first swap. A promoted team cannot
        // cross two divisions during the same offseason.
        let tables = divisions.indices.map { standings(in: $0) }
        var next = tables.map { $0.map(\.id) }
        for lower in divisions.indices.dropFirst() {
            let upper = lower - 1
            guard let relegated = tables[upper].last, let promoted = tables[lower].first else { return }
            next[upper][tables[upper].count - 1] = promoted.id
            next[lower][0] = relegated.id
        }
        divisions = next.map { $0.shuffled() }
        season += 1
        results.removeAll()
    }

    private static func key(_ country: String) -> String {
        "com.camisetasbasti.shortLeague.v1.\(country)"
    }

    func save(in defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key(countryID))
    }

    static func load(countryID: String, from defaults: UserDefaults = .standard) -> ShortLeague {
        let ids = CAMI_DATA.teams(for: countryID).map(\.id)
        let fresh = ShortLeague(countryID: countryID, drawnIDs: ids.shuffled())
        if let data = defaults.data(forKey: key(countryID)),
           let saved = try? JSONDecoder().decode(ShortLeague.self, from: data),
           saved.countryID == countryID, (1...1_000_000).contains(saved.season),
           saved.divisions.map(\.count) == fresh.divisions.map(\.count),
           Set(saved.divisions.joined()) == Set(ids),
           saved.favorite == nil || saved.favoriteDivision != nil {
            let schedule = (0...saved.currentDay).flatMap { saved.games(on: $0) }
            if Set(saved.results.keys).isSubset(of: Set(schedule.map(\.id))),
               saved.results.values.allSatisfy({ (0...99).contains($0.home) && (0...99).contains($0.away) }) {
                return saved
            }
        }
        fresh.save(in: defaults)
        return fresh
    }
}

private struct ShortLeagueBoard: View {
    @Binding var league: ShortLeague
    @Binding var pickingClub: Bool
    let mode: TournamentPlayMode

    @State private var selectedDivision: Int?
    @State private var pastDay: Int?
    @State private var watching: ShortLeague.Game?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let gold = Color(hex: "#FFDA69")
    private let green = Color(hex: "#85ECA8")
    private let orange = Color(hex: "#FFAD88")
    private let ink = Color(hex: "#18303A")
    private var division: Int { selectedDivision ?? league.favoriteDivision ?? 0 }
    private var day: Int { pastDay ?? league.currentDay }
    private var summary: Bool { day == league.dayCount }

    private func team(_ id: String) -> Team? {
        CAMI_DATA.team(countryId: league.countryID, teamId: id)
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                let layout = geo.size.width >= 800
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                    : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    table
                    fixtures
                }
                .frame(maxWidth: .infinity)
                .foregroundColor(.white)
                .font(.custom("Nunito-Black", size: 16))
            }
        }
        .sheet(isPresented: $pickingClub) { clubPicker }
        .fullScreenCover(item: $watching) { game in
            if let home = team(game.home), let away = team(game.away) {
                let support: MatchSide? = league.favorite == game.home ? .home
                    : (league.favorite == game.away ? .away : nil)
                MatchSimulationModal(home: home, away: away, showsPenaltyShootout: false,
                                     supportedSide: support) { result in
                    finish(game, home: result.homeGoals, away: result.awayGoals)
                    watching = nil
                }
            }
        }
    }

    private var table: some View {
        let rows = league.standings(in: division)
        return VStack(spacing: 5) {
            HStack(spacing: 6) {
                Text("DIVISIÓN")
                    .font(.custom("Nunito-Black", size: 17))
                Spacer(minLength: 2)
                ForEach(league.divisions.indices, id: \.self) { index in
                    Button {
                        SoundManager.shared.playTap()
                        selectedDivision = index
                    } label: {
                        Text("\(index + 1)")
                            .font(.custom("Nunito-Black", size: 21))
                            .frame(width: 56, height: 56)
                            .foregroundColor(index == division ? ink : .white)
                            .background(index == division ? Color.white : Color.white.opacity(0.1),
                                        in: RoundedRectangle(cornerRadius: 16))
                            .overlay(alignment: .topTrailing) {
                                if index == league.favoriteDivision {
                                    Image(systemName: "heart.fill").font(.system(size: 12))
                                        .foregroundColor(Color(hex: "#F96853")).padding(5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("league.division.\(index)")
                    .accessibilityLabel("División \(index + 1)")
                    .accessibilityAddTraits(index == division ? .isSelected : [])
                }
            }
            .padding(.bottom, 5)

            HStack(spacing: 6) {
                Text("EQUIPO")
                Spacer()
                Text("PJ").frame(width: 30)
                Text("DIF").frame(width: 38)
                Text("PTS").frame(width: 45)
            }
            .font(.custom("Nunito-Black", size: 13))
            .foregroundColor(.white.opacity(0.75))
            .padding(.horizontal, 10)
            ForEach(Array(rows.enumerated()), id: \.element.id) { position, row in
                if let club = team(row.id) {
                    standing(club, row: row, rank: position, count: rows.count)
                }
            }
            Text("GANAR +3     EMPATAR +1     PERDER 0")
                .font(.custom("Nunito-Black", size: 14))
                .padding(.top, 6)
                .foregroundColor(.white.opacity(0.83))
                .accessibilityHint("Desempate por diferencia de goles, goles a favor y orden del sorteo.")
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.26), value: league.results.count)
    }

    private func standing(_ club: Team, row: ShortLeague.Row, rank: Int, count: Int) -> some View {
        let leader = rank == 0
        let drops = rank == count - 1 && division + 1 < league.divisions.count
        let top = division == 0
        let color = leader ? (top ? gold : green) : (drops ? orange : .white)
        let status = leader ? (top ? (league.finished ? "CAMPEÓN" : "COPA") : "SUBE") : (drops ? "BAJA" : "")
        let favorite = league.favorite == club.id
        return Button {
            choose(club.id)
        } label: {
            HStack(spacing: 6) {
                Text("\(rank + 1)").frame(width: 19)
                FootballBadge(crest: club.crest, size: 34)
                Text(club.name.uppercased())
                    .lineLimit(1)
                    .minimumScaleFactor(0.63)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if favorite {
                    Image(systemName: "heart.fill").foregroundColor(Color(hex: "#FF8975"))
                }
                if !status.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: drops ? "arrow.down.circle.fill" : (top ? "trophy.fill" : "arrow.up.circle.fill"))
                        Text(status)
                    }
                    .font(.custom("Nunito-Black", size: 12))
                    .foregroundColor(color)
                    .fixedSize()
                }
                Text("\(row.played)").frame(width: 30)
                Text(row.difference > 0 ? "+\(row.difference)" : "\(row.difference)").frame(width: 38)
                Text("\(row.points)")
                    .font(.custom("Nunito-Black", size: 23))
                    .foregroundColor(color)
                    .frame(width: 45)
            }
            .monospacedDigit()
            .padding(.horizontal, 10)
            .frame(minHeight: 56)
            .background(color.opacity(leader || drops ? 0.14 : 0.05), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(favorite ? gold : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(rank + 1), \(club.name), \(row.played) jugados, diferencia \(row.difference), \(row.points) puntos. \(status)")
        .accessibilityHint("Elegir como mi equipo")
        .accessibilityAddTraits(favorite ? .isSelected : [])
        .accessibilityIdentifier("league.club.\(club.id)")
    }

    private var fixtures: some View {
        let games = league.games(on: day, in: division)
        return VStack(spacing: 12) {
            HStack {
                dayButton(previous: true)
                Spacer()
                VStack(spacing: 1) {
                    Text("TEMPORADA \(league.season)").font(.custom("Nunito-Black", size: 13)).foregroundColor(gold)
                    Text(summary ? "RESULTADOS" : "FECHA \(day + 1) DE \(league.dayCount)")
                        .font(.custom("Nunito-Black", size: 23))
                }
                Spacer()
                dayButton(previous: false)
            }
            if summary {
                seasonResults
            } else {
                ForEach(games) { game in
                    if let home = team(game.home), let away = team(game.away) {
                        match(game, home: home, away: away)
                    }
                }
                if let id = league.divisions[division].first(where: { id in
                    !games.contains { $0.home == id || $0.away == id }
                }), let bye = team(id) {
                    HStack {
                        FootballBadge(crest: bye.crest, size: 28)
                        Text("\(bye.name.uppercased()) DESCANSA")
                    }
                    .foregroundColor(.white.opacity(0.8))
                }
                if day == league.currentDay {
                    primaryButton("COMPLETAR FECHA", symbol: "forward.end.fill") {
                        let played = day
                        league.completeDay()
                        saveProgress(after: played)
                    }
                    Text("SE JUEGA LO QUE FALTA EN TODAS LAS DIVISIONES")
                        .font(.custom("Nunito-Black", size: 12))
                        .foregroundColor(.white.opacity(0.75))
                } else {
                    primaryButton(league.finished ? "VER RESULTADOS" : "IR A LA FECHA \(league.currentDay + 1)", symbol: "arrow.right") {
                        pastDay = nil
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24))
    }

    private func dayButton(previous: Bool) -> some View {
        let enabled = previous ? day > 0 : day < league.currentDay
        return Button {
            let target = day + (previous ? -1 : 1)
            pastDay = target == league.currentDay ? nil : target
            SoundManager.shared.playTap()
        } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .font(.system(size: 21, weight: .bold))
                .frame(width: 56, height: 56)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                .opacity(enabled ? 1 : 0.28)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(previous ? "Fecha anterior" : "Siguiente fecha")
    }

    @ViewBuilder
    private func match(_ game: ShortLeague.Game, home: Team, away: Team) -> some View {
        let favorite = league.favorite == home.id || league.favorite == away.id
        Group {
            if let score = league.results[game.id] {
                HStack {
                    clubLabel(home)
                    Text("\(score.home) – \(score.away)")
                        .font(.custom("Nunito-Black", size: 26)).monospacedDigit()
                    clubLabel(away)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(home.name) \(score.home), \(away.name) \(score.away)")
            } else if mode == .simulated {
                Button {
                    SoundManager.shared.playTap()
                    watching = game
                } label: {
                    HStack {
                        clubLabel(home)
                        Label("JUGAR", systemImage: "play.circle.fill").foregroundColor(gold)
                        clubLabel(away)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("league.play.\(game.id)")
                .accessibilityLabel("Jugar \(home.name) contra \(away.name)")
            } else {
                HStack(spacing: 8) {
                    Button { finish(game, home: 1, away: 0) } label: { clubLabel(home) }
                        .accessibilityLabel("Gana \(home.name)")
                    Button { finish(game, home: 0, away: 0) } label: {
                        Text("EMPATE").font(.custom("Nunito-Black", size: 14))
                            .frame(width: 88, height: 56)
                            .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityIdentifier("league.draw.\(game.id)")
                    Button { finish(game, home: 0, away: 1) } label: { clubLabel(away) }
                        .accessibilityLabel("Gana \(away.name)")
                }
            }
        }
        .buttonStyle(.plain)
        .padding(9)
        .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(favorite ? gold : .clear, lineWidth: 2))
    }

    private func clubLabel(_ club: Team) -> some View {
        HStack(spacing: 6) {
            FootballBadge(crest: club.crest, size: 42)
            Text(club.short.uppercased()).font(.custom("Nunito-Black", size: 18))
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .contentShape(Rectangle())
    }

    private var seasonResults: some View {
        let table = league.standings(in: division)
        return VStack(spacing: 12) {
            if let id = table.first?.id, let winner = team(id) {
                resultRow(winner, symbol: division == 0 ? "trophy.fill" : "arrow.up.circle.fill",
                          text: division == 0 ? "CAMPEÓN" : "SUBE A DIVISIÓN \(division)",
                          color: division == 0 ? gold : green)
            }
            if division + 1 < league.divisions.count, let id = table.last?.id, let last = team(id) {
                resultRow(last, symbol: "arrow.down.circle.fill", text: "BAJA A DIVISIÓN \(division + 2)", color: orange)
                if let incoming = league.standings(in: division + 1).first, let club = team(incoming.id) {
                    resultRow(club, symbol: "arrow.up.circle.fill", text: "SUBE A ESTA DIVISIÓN", color: green)
                }
            }
            primaryButton("NUEVA TEMPORADA", symbol: "arrow.right.circle.fill") {
                league.advanceSeason()
                league.save()
                selectedDivision = league.favoriteDivision ?? division
                pastDay = nil
            }
        }
    }

    private func resultRow(_ club: Team, symbol: String, text: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 25)).foregroundColor(color)
            FootballBadge(crest: club.crest, size: 42)
            VStack(alignment: .leading) {
                Text(text).font(.custom("Nunito-Black", size: 13)).foregroundColor(color)
                Text(club.name.uppercased()).font(.custom("Nunito-Black", size: 19))
            }
            Spacer()
        }
        .padding(11)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
    }

    private func primaryButton(_ text: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            SoundManager.shared.playTap()
            action()
        } label: {
            Label(text, systemImage: symbol)
                .font(.custom("Nunito-Black", size: 18))
                .frame(maxWidth: .infinity, minHeight: 60)
                .foregroundColor(ink)
                .background(gold, in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private var clubPicker: some View {
        VStack(spacing: 14) {
            HStack {
                Text("ELEGÍ TU EQUIPO").font(.custom("Nunito-Black", size: 25))
                Spacer()
                Button { pickingClub = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 30)).frame(width: 56, height: 56)
                }
                .accessibilityLabel("Cerrar")
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 10)], spacing: 10) {
                    ForEach(CAMI_DATA.teams(for: league.countryID).sorted { $0.name < $1.name }) { club in
                        Button {
                            choose(club.id)
                            pickingClub = false
                        } label: {
                            VStack {
                                FootballBadge(crest: club.crest, size: 46)
                                Text(club.name.uppercased()).font(.custom("Nunito-Black", size: 14))
                                    .lineLimit(2).minimumScaleFactor(0.75)
                            }
                            .frame(maxWidth: .infinity, minHeight: 96)
                            .background(league.favorite == club.id ? gold : .white, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundColor(ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("league.follow.\(club.id)")
                    }
                }
            }
        }
        .padding(20)
        .foregroundColor(.white)
        .background(ink.ignoresSafeArea())
    }

    private func choose(_ id: String) {
        league.follow(id)
        league.save()
        selectedDivision = league.favoriteDivision
        SoundManager.shared.playTap()
    }

    private func finish(_ game: ShortLeague.Game, home: Int, away: Int) {
        guard league.record(game, home: home, away: away) else { return }
        saveProgress(after: game.day)
    }

    private func saveProgress(after played: Int) {
        // Keep the scores on screen until the child chooses the next day.
        // The next playable date is already saved if they leave the tournament.
        if league.currentDay > played { pastDay = played }
        league.save()
        if league.finished { SoundManager.shared.playCelebrate() }
        else { SoundManager.shared.playSuccess() }
    }
}

private struct WorldCupHeaderButtonStyle: ButtonStyle {
    let isPrimary: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom("Nunito-Black", size: 13))
            .foregroundColor(isPrimary ? .white : Color(hex: "#263645"))
            .padding(.horizontal, 15)
            .frame(height: 50)
            .background(Capsule().fill(isPrimary ? Color(hex: "#FF7B3D") : .white))
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

private struct LeaguePicker: View {
    let leagues: [Country]
    @Binding var selectedCountryId: String
    let onChange: () -> Void

    var body: some View {
        Menu {
            ForEach(leagues) { league in
                Button(league.name) {
                    selectedCountryId = league.id
                    onChange()
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(leagues.first(where: { $0.id == selectedCountryId })?.flag ?? "")
                    .font(.system(size: 24))
                Text(leagues.first(where: { $0.id == selectedCountryId })?.name ?? "")
                    .font(.custom("Nunito-Black", size: 18))
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .black))
            }
            .foregroundColor(Color(hex: "#263645"))
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(Color.white)
            .cornerRadius(18)
        }
    }
}

private struct TournamentModePicker: View {
    @Binding var mode: TournamentPlayMode

    var body: some View {
        HStack(spacing: 4) {
            modeButton(.manual)
            modeButton(.simulated)
        }
        .padding(4)
        .frame(height: 56)
        .background(Color.white.opacity(0.12))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.16), lineWidth: 1)
        )
    }

    private func modeButton(_ value: TournamentPlayMode) -> some View {
        Button {
            SoundManager.shared.playTap()
            mode = value
        } label: {
            HStack(spacing: 8) {
                Image(systemName: value.icon)
                Text(value.title)
            }
            .font(.custom("Nunito-Black", size: 15))
            .foregroundColor(mode == value ? Color(hex: "#263645") : .white.opacity(0.72))
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(mode == value ? Color.white : Color.clear)
            .cornerRadius(14)
        }
        .buttonStyle(.plain)
    }
}

private struct TournamentBracketBoard: View {
    @Binding var bracket: TournamentBracket
    let title: String
    let size: CGSize
    let mode: TournamentPlayMode
    let onSimulate: (MatchSimulationContext) -> Void

    private var crestSize: CGFloat {
        min(max(size.width * 0.03, 32), 48)
    }

    var body: some View {
        ZStack {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if bracket.usesRoundOf32 {
                        bracketColumn(title: "RONDA DE 32", matches: $bracket.roundOf32, round: .roundOf32)
                        connectorColumn(lines: 16)
                    }
                    bracketColumn(title: "OCTAVOS", matches: $bracket.roundOf16, round: .roundOf16)
                    connectorColumn(lines: 8)
                    bracketColumn(title: "CUARTOS", matches: $bracket.quarterFinals, round: .quarterFinals)
                    connectorColumn(lines: 4)
                    bracketColumn(title: "SEMIS", matches: $bracket.semiFinals, round: .semiFinals)
                    connectorColumn(lines: 2)

                    VStack(spacing: 18) {
                        Text(title)
                            .font(.custom("Nunito-Black", size: 22))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Image(systemName: "trophy.fill")
                            .font(.system(size: 70, weight: .bold))
                            .foregroundColor(bracket.champion == nil ? Color(hex: "#D9DEE6") : Color(hex: "#FFC93C"))
                            .shadow(color: Color.black.opacity(0.28), radius: 8, x: 0, y: 8)

                        finalMatch
                    }
                    .frame(width: min(max(size.width * 0.13, 142), 184))

                    connectorColumn(lines: 2)
                    bracketColumn(title: "SEMIS", matches: $bracket.semiFinalsRight, round: .semiFinalsRight)
                    connectorColumn(lines: 4)
                    bracketColumn(title: "CUARTOS", matches: $bracket.quarterFinalsRight, round: .quarterFinalsRight)
                    connectorColumn(lines: 8)
                    bracketColumn(title: "OCTAVOS", matches: $bracket.roundOf16Right, round: .roundOf16Right)
                    if bracket.usesRoundOf32 {
                        connectorColumn(lines: 16)
                        bracketColumn(title: "RONDA DE 32", matches: $bracket.roundOf32Right, round: .roundOf32Right)
                    }
                }
                .padding(18)
                .background(Color.white.opacity(0.06))
                .cornerRadius(24)
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
            }

            if let champion = bracket.champion {
                ChampionGloryOverlay(champion: champion)
                    .transition(.scale(scale: 0.86).combined(with: .opacity))
                    .zIndex(5)
            }
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.78), value: bracket.champion)
    }

    private var finalMatch: some View {
        VStack(spacing: 12) {
            if mode == .simulated {
                SimulatedMatchCard(
                    match: bracket.final,
                    crestSize: crestSize + 8,
                    isRecommended: bracket.isRecommended(round: .final, matchIndex: 0),
                    title: "FINAL"
                ) {
                    startSimulation(round: .final, matchIndex: 0, match: bracket.final)
                }
            } else {
                BracketSlot(team: bracket.final.home, crestSize: crestSize + 6) {
                    advance(.final, slot: .home)
                }
                Text("FINAL")
                    .font(.custom("Nunito-Black", size: 13))
                    .foregroundColor(.white.opacity(0.62))
                BracketSlot(team: bracket.final.away, crestSize: crestSize + 6) {
                    advance(.final, slot: .away)
                }
            }
            if let champion = bracket.champion {
                VStack(spacing: 8) {
                    Text("CAMPEÓN")
                        .font(.custom("Nunito-Black", size: 13))
                        .foregroundColor(Color(hex: "#FFC93C"))
                    CrestView(crest: champion.crest, size: crestSize + 18)
                }
                .padding(.top, 8)
            }
        }
    }

    private func bracketColumn(title: String, matches: Binding<[TournamentMatch]>, round: TournamentRound) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.custom("Nunito-Black", size: 13))
                .foregroundColor(.white.opacity(0.7))
            ForEach(matches.indices, id: \.self) { index in
                MatchView(
                    match: matches[index],
                    crestSize: crestSize,
                    mode: mode,
                    isRecommended: bracket.isRecommended(round: round, matchIndex: index)
                ) { slot in
                    advance(round, matchIndex: index, slot: slot)
                } onSimulate: {
                    startSimulation(round: round, matchIndex: index, match: matches[index].wrappedValue)
                }
            }
        }
        .frame(width: min(max(size.width * 0.08, 84), 118))
    }

    private func connectorColumn(lines: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<lines, id: \.self) { _ in
                Rectangle()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 18, height: 2)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 20)
    }

    private func advance(_ round: TournamentRound, matchIndex: Int = 0, slot: MatchSide) {
        SoundManager.shared.playTap()
        bracket.advance(round: round, matchIndex: matchIndex, slot: slot)
    }

    private func startSimulation(round: TournamentRound, matchIndex: Int, match: TournamentMatch) {
        guard match.isPlayable, match.result == nil else { return }
        SoundManager.shared.playTap()
        onSimulate(MatchSimulationContext(round: round, matchIndex: matchIndex, match: match))
    }
}

private struct MatchView: View {
    @Binding var match: TournamentMatch
    let crestSize: CGFloat
    let mode: TournamentPlayMode
    let isRecommended: Bool
    let onPick: (MatchSide) -> Void
    let onSimulate: () -> Void

    var body: some View {
        Group {
            if mode == .simulated {
                SimulatedMatchCard(
                    match: match,
                    crestSize: crestSize,
                    isRecommended: isRecommended,
                    title: nil,
                    action: onSimulate
                )
            } else {
                VStack(spacing: 4) {
                    BracketSlot(team: match.home, crestSize: crestSize) {
                        onPick(.home)
                    }
                    BracketSlot(team: match.away, crestSize: crestSize) {
                        onPick(.away)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct SimulatedMatchCard: View {
    let match: TournamentMatch
    let crestSize: CGFloat
    let isRecommended: Bool
    let title: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                if let title {
                    Text(title)
                        .font(.custom("Nunito-Black", size: 11))
                        .foregroundColor(.white.opacity(0.62))
                }
                HStack(spacing: 6) {
                    teamRow(team: match.home, score: match.result?.homeGoals)
                    Text(match.result == nil ? "VS" : "-")
                        .font(.custom("Nunito-Black", size: 10))
                        .foregroundColor(.white.opacity(0.52))
                    teamRow(team: match.away, score: match.result?.awayGoals)
                }
                Text(statusText)
                    .font(.custom("Nunito-Black", size: 9))
                    .foregroundColor(statusColor)
                    .lineLimit(1)
            }
            .padding(7)
            .frame(height: title == nil ? crestSize * 2 + 20 : crestSize * 2 + 40)
            .background(backgroundColor)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(borderColor, lineWidth: isRecommended ? 2 : 1)
            )
            .shadow(color: isRecommended ? Color(hex: "#FFC93C").opacity(0.26) : Color.clear, radius: 10, x: 0, y: 0)
        }
        .buttonStyle(.plain)
        .disabled(!match.isPlayable || match.result != nil)
    }

    private func teamRow(team: Team?, score: Int?) -> some View {
        HStack(spacing: 5) {
            if let team {
                FootballBadge(crest: team.crest, size: crestSize * 0.72)
                Text(team.short.uppercased())
                    .font(.custom("Nunito-Black", size: 9))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let score {
                    Text("\(score)")
                        .font(.custom("Nunito-Black", size: 13))
                        .foregroundColor(.white)
                }
            } else {
                Circle()
                    .stroke(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    .frame(width: crestSize * 0.72, height: crestSize * 0.72)
                Text("LIBRE")
                    .font(.custom("Nunito-Black", size: 8))
                    .foregroundColor(.white.opacity(0.35))
            }
            Spacer(minLength: 0)
        }
    }

    private var statusText: String {
        if match.result != nil { return "FINALIZADO" }
        if !match.isPlayable { return "FALTA RIVAL" }
        return isRecommended ? "JUGAR AHORA" : "PENDIENTE"
    }

    private var statusColor: Color {
        if match.result != nil { return Color(hex: "#7DDB8B") }
        if !match.isPlayable { return .white.opacity(0.34) }
        return isRecommended ? Color(hex: "#FFC93C") : .white.opacity(0.6)
    }

    private var backgroundColor: Color {
        if match.result != nil { return Color(hex: "#2B5840").opacity(0.55) }
        if !match.isPlayable { return Color.white.opacity(0.04) }
        return Color.white.opacity(isRecommended ? 0.16 : 0.1)
    }

    private var borderColor: Color {
        if isRecommended && match.result == nil && match.isPlayable { return Color(hex: "#FFC93C") }
        return Color.white.opacity(match.isPlayable ? 0.16 : 0.08)
    }
}

private struct BracketSlot: View {
    let team: Team?
    let crestSize: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let team {
                    FootballBadge(crest: team.crest, size: crestSize)
                    Text(team.short.uppercased())
                        .font(.custom("Nunito-Black", size: 11))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    Circle()
                        .stroke(Color.white.opacity(0.28), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                        .frame(width: crestSize, height: crestSize)
                    Text("LIBRE")
                        .font(.custom("Nunito-Black", size: 10))
                        .foregroundColor(.white.opacity(0.42))
                }
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(height: crestSize + 12)
            .background(Color.white.opacity(team == nil ? 0.04 : 0.1))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
        .disabled(team == nil)
        .accessibilityIdentifier(team.map { "tournament.team.\($0.id)" } ?? "tournament.bye")
    }
}

struct ChampionGloryOverlay: View {
    let champion: Team
    var flag: String? = nil
    var useWorldCupTrophy = false
    @State private var animate = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.34)
                .ignoresSafeArea()

            if useWorldCupTrophy {
                ChampionConfettiRain(animate: animate)
                ChampionFireworksLayer(animate: animate)
            }

            ForEach(0..<18, id: \.self) { index in
                GloryRay(index: index, animate: animate)
            }

            ForEach(0..<44, id: \.self) { index in
                GloryParticle(index: index, animate: animate)
            }

            VStack(spacing: 14) {
                if useWorldCupTrophy {
                    Image("WorldCupTrophy")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 156, height: 220)
                        .shadow(color: Color(hex: "#FFC93C").opacity(0.9), radius: animate ? 34 : 12, x: 0, y: 0)
                        .scaleEffect(animate ? 1.06 : 0.82)
                } else {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 104, weight: .black))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: "#FFF3A3"), Color(hex: "#FFC93C"), Color(hex: "#FF7B3D")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(hex: "#FFC93C").opacity(0.8), radius: animate ? 28 : 8, x: 0, y: 0)
                        .scaleEffect(animate ? 1.08 : 0.86)
                }

                Group {
                    FootballBadge(crest: champion.crest, size: 112, flag: flag)
                }
                .padding(18)
                .background(
                    Circle()
                        .fill(Color.white)
                        .shadow(color: Color(hex: "#FFC93C").opacity(0.85), radius: animate ? 30 : 10, x: 0, y: 0)
                )
                .scaleEffect(animate ? 1 : 0.72)

                Text("CAMPEÓN")
                    .font(.custom("Nunito-Black", size: useWorldCupTrophy ? 62 : 54))
                    .foregroundColor(Color(hex: "#FFC93C"))
                    .shadow(color: Color.black.opacity(0.42), radius: 8, x: 0, y: 6)

                Text(champion.name.uppercased())
                    .font(.custom("Nunito-Black", size: 30))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
            }
            .padding(useWorldCupTrophy ? 44 : 38)
            .background(
                RoundedRectangle(cornerRadius: 30)
                    .fill(Color(hex: "#1C2833").opacity(useWorldCupTrophy ? 0.72 : 0.82))
                    .overlay(
                        RoundedRectangle(cornerRadius: 30)
                            .stroke(Color(hex: "#FFC93C").opacity(0.75), lineWidth: 2)
                    )
            )
            .scaleEffect(animate ? 1 : 0.78)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.66)) {
                animate = true
            }
        }
    }
}

private struct ChampionFireworksLayer: View {
    let animate: Bool

    var body: some View {
        ZStack {
            ForEach(0..<7, id: \.self) { index in
                ChampionFireworkBurst(index: index, animate: animate)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct ChampionFireworkBurst: View {
    let index: Int
    let animate: Bool

    private var x: CGFloat {
        [0.14, 0.32, 0.68, 0.86, 0.48, 0.22, 0.78][index % 7]
    }

    private var y: CGFloat {
        [0.16, 0.24, 0.18, 0.30, 0.12, 0.42, 0.42][index % 7]
    }

    private var baseColor: Color {
        [Color(hex: "#FFC93C"), Color(hex: "#FF7B3D"), Color(hex: "#6BCBFF"), Color(hex: "#7DDB8B")][index % 4]
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<18, id: \.self) { ray in
                    let angle = Double(ray) * 20
                    Circle()
                        .fill(baseColor)
                        .frame(width: 8, height: 8)
                        .offset(
                            x: animate ? cos(angle * .pi / 180) * CGFloat(58 + index * 8) : 0,
                            y: animate ? sin(angle * .pi / 180) * CGFloat(58 + index * 8) : 0
                        )
                        .opacity(animate ? 0 : 0.95)
                }
                Circle()
                    .stroke(baseColor.opacity(0.65), lineWidth: 3)
                    .frame(width: animate ? 148 : 14, height: animate ? 148 : 14)
                    .opacity(animate ? 0 : 0.86)
            }
            .position(x: geo.size.width * x, y: geo.size.height * y)
            .animation(.easeOut(duration: 1.45).repeatForever(autoreverses: false).delay(Double(index) * 0.18), value: animate)
        }
    }
}

private struct ChampionConfettiRain: View {
    let animate: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<90, id: \.self) { index in
                    ChampionRainPiece(index: index, animate: animate, size: geo.size)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct ChampionRainPiece: View {
    let index: Int
    let animate: Bool
    let size: CGSize

    private var color: Color {
        [Color(hex: "#FFC93C"), Color(hex: "#FF7B3D"), Color(hex: "#6BCBFF"), Color.white, Color(hex: "#7DDB8B")][index % 5]
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: CGFloat(7 + index % 5), height: CGFloat(12 + index % 7))
            .rotationEffect(.degrees(animate ? Double(index * 37 + 280) : Double(index * 13)))
            .position(
                x: CGFloat((index * 53) % 100) / 100 * size.width,
                y: animate ? size.height + CGFloat((index % 12) * 34) : -CGFloat((index % 18) * 26)
            )
            .opacity(0.92)
            .animation(.linear(duration: Double(3 + index % 4)).repeatForever(autoreverses: false).delay(Double(index % 16) * 0.08), value: animate)
    }
}

private struct GloryRay: View {
    let index: Int
    let animate: Bool

    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Color(hex: "#FFC93C").opacity(0.0), Color(hex: "#FFC93C").opacity(0.52), Color(hex: "#FF7B3D").opacity(0.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: animate ? 460 : 120, height: 10)
            .rotationEffect(.degrees(Double(index) * 20))
            .opacity(animate ? 1 : 0)
            .animation(.easeOut(duration: 0.75).delay(Double(index) * 0.018), value: animate)
    }
}

private struct GloryParticle: View {
    let index: Int
    let animate: Bool

    private var angle: Double { Double(index) * 137.5 }
    private var distance: CGFloat { CGFloat(140 + (index % 9) * 28) }
    private var color: Color {
        [Color(hex: "#FFC93C"), Color(hex: "#FF7B3D"), Color.white, Color(hex: "#7DDB8B")][index % 4]
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: CGFloat(8 + (index % 4) * 3), height: CGFloat(14 + (index % 3) * 5))
            .rotationEffect(.degrees(animate ? angle + 260 : angle))
            .offset(
                x: animate ? cos(angle * .pi / 180) * distance : 0,
                y: animate ? sin(angle * .pi / 180) * distance : 0
            )
            .opacity(animate ? 0 : 1)
            .animation(.easeOut(duration: 1.35).delay(Double(index % 10) * 0.035), value: animate)
    }
}

/// A replay borrows the existing playhead. The score, minute and tournament
/// stay at the return point while the pitch and commentary revisit the play.
struct MatchPlaybackControls {
    private(set) var isPaused = false
    private(set) var replayEnd: TimeInterval?
    private var pausedBeforeReplay = false

    mutating func togglePause() { isPaused.toggle() }

    func canReplay(at time: TimeInterval, in phase: Range<TimeInterval>) -> Bool {
        replayEnd == nil && phase.contains(time) && time - phase.lowerBound >= 1
    }

    mutating func beginReplay(at time: TimeInterval, in phase: Range<TimeInterval>) -> TimeInterval? {
        guard canReplay(at: time, in: phase) else { return nil }
        replayEnd = time
        pausedBeforeReplay = isPaused
        isPaused = false
        return max(phase.lowerBound, time - 6)
    }

    mutating func endReplay() -> TimeInterval? {
        guard let replayEnd else { return nil }
        self.replayEnd = nil
        isPaused = pausedBeforeReplay
        return replayEnd
    }
}

struct MatchSimulationModal: View {
    let home: Team
    let away: Team
    let homeFlag: String?
    let awayFlag: String?
    let showsPenaltyShootout: Bool
    let onFinish: (MatchSimulationResult) -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase
    private var reduceMotion: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--match-preview") &&
            ProcessInfo.processInfo.arguments.contains("--match-reduce-motion") { return true }
        #endif
        return systemReduceMotion
    }
    @StateObject private var playback = MatchPlaybackClock()
    @StateObject private var soundscape = MatchSoundscape()
    @State private var soundEnabled = true
    @State private var supportedSide: MatchSide?
    @State private var changes = MatchChanges()
    @State private var showingBench = false
    @State private var lastEditedSide: MatchSide?
    @State private var penaltySoundStep = 0
    @State private var controls = MatchPlaybackControls()
    @State private var started = false
    @State private var stage: MatchSimulationStage = .match
    @State private var simulation: MatchSimulation
    @State private var motionTimeline: MatchMotionTimeline
    @State private var penaltyShootout: PenaltyShootout?
    @State private var duration: TimeInterval

    private var officialTime: Double { controls.replayEnd ?? playback.elapsed }
    private var officialProgress: Double { min(1, officialTime / duration) }
    private var presentationTime: Double { min(officialTime, playback.elapsed) }
    private var elapsed: Double { min(duration, presentationTime) }
    private var penaltyElapsed: Double { min(penaltyDuration, max(0, presentationTime - duration)) }
    private var officialPenaltyElapsed: Double { min(penaltyDuration, max(0, officialTime - duration)) }
    private var phaseRange: Range<TimeInterval> {
        stage == .penalties ? duration..<(duration + penaltyDuration) : 0..<duration
    }

    private var result: MatchSimulationResult { simulation.result }
    private var beats: [MatchBeat] { simulation.beats }

    init(
        home: Team,
        away: Team,
        homeFlag: String? = nil,
        awayFlag: String? = nil,
        showsPenaltyShootout: Bool = true,
        supportedSide: MatchSide? = nil,
        simulation suppliedSimulation: MatchSimulation? = nil,
        onFinish: @escaping (MatchSimulationResult) -> Void
    ) {
        self.home = home
        self.away = away
        self.homeFlag = homeFlag
        self.awayFlag = awayFlag
        _supportedSide = State(initialValue: supportedSide)
        self.showsPenaltyShootout = showsPenaltyShootout
        self.onFinish = onFinish
        let simulation = suppliedSimulation ?? MatchSimulationFactory.makeSimulation(home: home, away: away)
        _simulation = State(initialValue: simulation)
        _motionTimeline = State(initialValue: MatchMotionTimeline(beats: simulation.beats))
        if showsPenaltyShootout && simulation.result.decidedByPenalties {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--match-preview") {
                var generator = MatchPreviewGenerator()
                _penaltyShootout = State(initialValue: PenaltyShootoutFactory.makeShootout(
                    home: home, away: away, winner: simulation.result.winner, rng: &generator))
            } else {
                _penaltyShootout = State(initialValue: PenaltyShootoutFactory.makeShootout(home: home, away: away, winner: simulation.result.winner))
            }
            #else
            _penaltyShootout = State(initialValue: PenaltyShootoutFactory.makeShootout(home: home, away: away, winner: simulation.result.winner))
            #endif
        } else {
            _penaltyShootout = State(initialValue: nil)
        }
        _duration = State(initialValue: 100)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "#132D38"), Color(hex: "#132722")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 14) {
                    scoreboard
                        .frame(maxWidth: 980)

                    Group {
                        if showPenaltyScene, let penaltyShootout {
                            PenaltyShootoutView(
                                home: home, away: away, homeFlag: homeFlag, awayFlag: awayFlag,
                                shootout: penaltyShootout, elapsed: penaltyElapsed,
                                visibleShotCount: visiblePenaltyShotCount,
                                duration: penaltyDuration, reduceMotion: reduceMotion, changes: changes
                            )
                        } else {
                            MatchPitchView(
                                home: home, away: away,
                                frame: MatchPresentation.frame(beats: beats, progress: progress,
                                    reducedMotion: reduceMotion, motion: motionTimeline, duration: duration, broadcast: true),
                                beats: beats, progress: progress, elapsed: elapsed,
                                duration: duration, reduceMotion: reduceMotion,
                                supportedSide: supportedSide, changes: changes
                            )
                        }
                    }
                    .frame(maxWidth: 1180, maxHeight: geo.size.height * 0.72)
                    .aspectRatio(1.72, contentMode: .fit)
                    .padding(.horizontal, 18)

                    HStack(spacing: 10) {
                        bottomEvent
                        if !isFinished { playbackButtons }
                    }
                    .frame(maxWidth: 980)
                    .padding(.horizontal, 18)
                }
                .padding(.top, 24)
                .padding(.bottom, 22)

                if isFinished {
                    finishedPanel
                        .transition(.scale(scale: 0.86).combined(with: .opacity))
                }
            }
        }
        .overlay {
            if showingBench {
                ZStack {
                    Color.black.opacity(0.76).ignoresSafeArea()
                    MatchBench(home: home, away: away, changes: changes, time: officialTime,
                        close: { showingBench = false },
                        confirm: { side, slot, sub in
                            let roster = MatchRoster.squads[team(for: side).id] ?? []
                            if changes.replace(roster, side: side, slot: slot, substitute: sub, time: officialTime) {
                                lastEditedSide = side
                                showingBench = false
                            }
                        }, side: lastEditedSide ?? supportedSide ?? .home)
                    .accessibilityAddTraits(.isModal)
                }
            }
        }
        .onChange(of: showingBench) { _ in updatePlayback() }
        .statusBarHidden(true)
        .onChange(of: scenePhase) { phase in updatePlayback(active: phase == .active) }
        .onChange(of: reduceMotion) { reduced in updatePlayback(lowMotion: reduced) }
        .onDisappear {
            playback.stop()
            soundscape.setPlaying(false)
        }
        .onAppear {
            guard !started else { updatePlayback(); return }
            started = true
            // A slightly quicker match, with kick timing still measured in seconds.
            duration = reduceMotion ? 100 : MatchMotionTimeline.broadcastDuration
            var initialElapsed = 0.0
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--match-preview") {
                duration = reduceMotion ? 100 : MatchMotionTimeline.broadcastDuration
                if let value = ProcessInfo.processInfo.environment["MATCH_PREVIEW_PROGRESS"], let initial = Double(value) {
                    initialElapsed = min(1, max(0, initial)) * duration
                }
                if let moment = ProcessInfo.processInfo.environment["MATCH_PREVIEW_MOMENT"] {
                    if moment.hasPrefix("shootout"), let penaltyShootout {
                        let index = penaltyShootout.shots.firstIndex(where: { $0.outcome == .goal }) ?? 0
                        stage = moment == "shootout-finished" ? .finished : .penalties
                        let local = moment == "shootout-before-goal" ? 0.74 : 0.82
                        initialElapsed = duration + (stage == .finished ? penaltyDuration : (Double(index) + local) * penaltyShotDuration)
                    }
                    let kind: MatchSetPiece? = moment.hasPrefix("free-kick") ? .freeKick
                        : moment.hasPrefix("penalty") ? .penalty : nil
                    let previewBeat = beats.first { beat in
                        let patterns: [String: MatchPlayPattern] = ["one-two": .oneTwo,
                            "through-ball": .throughBall, "switch-play": .switchPlay,
                            "counterattack": .counterattack]
                        if let pattern = patterns[moment] { return beat.playPattern == pattern && beat.action.isPass }
                        if let kind {
                            guard beat.setPiece == kind else { return false }
                            if moment.hasSuffix("start") {
                                if case .foul = beat.action { return true }
                                return false
                            }
                            if moment.hasSuffix("shot") || moment.hasSuffix("result") { return beat.action.isShot }
                            if case .setPieceSetup = beat.action { return true }
                            return false
                        }
                        return beat.action.shotOutcome == .goal
                    }
                    if let previewBeat, !moment.hasPrefix("shootout") {
                        let local = kind != nil
                            ? (moment.hasSuffix("start") ? 0.05 : moment.hasSuffix("shot") ? 0.64 : moment.hasSuffix("result") ? 0.86 : 0.96)
                            : (moment == "before-goal" ? 0.74 : 0.82)
                        initialElapsed = (previewBeat.startProgress + (previewBeat.endProgress - previewBeat.startProgress) * local) * duration
                    }
                }
            }
            #endif
            playback.seek(to: initialElapsed)
            updatePlayback()
        }
        .onChange(of: playback.elapsed) { time in
            if let end = controls.replayEnd {
                if time >= end { returnToMatch() }
                return
            }
            if stage == .match {
                soundscape.advance(to: presentationTime, duration: duration, beats: beats, supportedSide: supportedSide)
            } else if stage == .penalties {
                playPenaltyCue()
            }
            let next: MatchSimulationStage = time < duration ? .match
                : (shouldShowPenaltyShootout && time < duration + penaltyDuration ? .penalties : .finished)
            guard stage != next else { return }
            if reduceMotion { stage = next }
            else { withAnimation(.easeOut(duration: 0.3)) { stage = next } }
            if next == .finished {
                playback.pause()
                soundscape.setPlaying(false)
            }
        }
    }

    private var isFinished: Bool {
        stage == .finished
    }

    private func shouldPlay(active: Bool? = nil) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--match-preview-still") { return false }
        #endif
        return !isFinished && !showingBench && !controls.isPaused && (active ?? (scenePhase == .active))
    }

    private func updatePlayback(active: Bool? = nil, lowMotion: Bool? = nil) {
        let playing = shouldPlay(active: active)
        soundscape.setPlaying(playing && soundEnabled)
        if playing { playback.start(reducedMotion: lowMotion ?? reduceMotion) }
        else { playback.pause() }
    }

    // Consume each kick and impact once, including while muted. Toggling the
    // speaker or returning from a replay must never repeat a previous goal.
    private func playPenaltyCue() {
        guard let shot = currentPenaltyShot, currentPenaltyLocalProgress >= PenaltyScene.strike else { return }
        let impact = currentPenaltyLocalProgress >= MatchPresentation.shotImpactProgress
        let step = currentPenaltyIndex * 2 + (impact ? 2 : 1)
        guard step > penaltySoundStep else { return }
        penaltySoundStep = step
        guard soundEnabled, shouldPlay() else { return }
        soundscape.play(impact ? (shot.outcome == .goal ? .goal : .save) : .kick)
    }

    private func toggleSupport(_ side: MatchSide) {
        supportedSide = supportedSide == side ? nil : side
        if supportedSide != nil && soundEnabled && shouldPlay() {
            soundscape.play(.cheer)
        }
    }

    private func returnToMatch() {
        guard let time = controls.endReplay() else { return }
        playback.seek(to: time)
        updatePlayback()
    }

    private var shouldShowPenaltyShootout: Bool {
        showsPenaltyShootout && result.decidedByPenalties && penaltyShootout != nil
    }

    private var showPenaltyScene: Bool {
        stage == .penalties || (stage == .finished && shouldShowPenaltyShootout)
    }

    private var isDrawWithoutPenalty: Bool {
        result.homeGoals == result.awayGoals && !shouldShowPenaltyShootout
    }

    private var penaltyDuration: TimeInterval {
        50
    }

    private var penaltyShotDuration: TimeInterval {
        guard let penaltyShootout else { return 3.2 }
        return penaltyDuration / Double(max(1, penaltyShootout.shots.count))
    }

    private var currentPenaltyIndex: Int {
        guard let penaltyShootout else { return 0 }
        if stage == .finished { return max(0, penaltyShootout.shots.count - 1) }
        return min(max(0, penaltyShootout.shots.count - 1), Int(penaltyElapsed / penaltyShotDuration))
    }

    private var currentPenaltyLocalProgress: CGFloat {
        guard stage == .penalties else { return 1 }
        let shotStart = Double(currentPenaltyIndex) * penaltyShotDuration
        return min(1, max(0, CGFloat((penaltyElapsed - shotStart) / penaltyShotDuration)))
    }

    private var visiblePenaltyShotCount: Int {
        guard let penaltyShootout else { return 0 }
        if stage == .finished { return penaltyShootout.shots.count }
        let completed = Int(officialPenaltyElapsed / penaltyShotDuration)
        let local = (officialPenaltyElapsed - Double(completed) * penaltyShotDuration) / penaltyShotDuration
        let includeCurrent = local >= MatchPresentation.shotImpactProgress ? 1 : 0
        return min(penaltyShootout.shots.count, completed + includeCurrent)
    }

    private var livePenaltyScore: (home: Int, away: Int) {
        penaltyShootout?.score(after: visiblePenaltyShotCount) ?? (0, 0)
    }

    private var finalPenaltyScore: (home: Int, away: Int)? {
        penaltyShootout?.score(after: penaltyShootout?.shots.count ?? 0)
    }

    private var progress: Double {
        guard duration > 0 else { return 1 }
        return min(1, elapsed / duration)
    }

    private var matchMinute: Int {
        min(90, Int(officialProgress * 90))
    }

    private var liveHomeGoals: Int {
        liveGoals(for: .home)
    }

    private var liveAwayGoals: Int {
        liveGoals(for: .away)
    }

    private var currentEvent: String {
        if stage == .penalties, let shot = currentPenaltyShot {
            let teamName = team(for: shot.side).short.uppercased()
            if currentPenaltyLocalProgress < PenaltyScene.strike - 0.08 { return "\(teamName) TOMA CARRERA" }
            if currentPenaltyLocalProgress < PenaltyScene.strike + 0.045 { return "PATEA \(teamName)" }
            if currentPenaltyLocalProgress < MatchPresentation.shotImpactProgress { return "VIAJA LA PELOTA" }
            return shot.outcome == .goal ? "GOOOL DE \(teamName)" : "ATAJÓ EL ARQUERO"
        }
        if isFinished {
            if shouldShowPenaltyShootout { return "FINAL POR PENALES" }
            if isDrawWithoutPenalty { return "EMPATE FINAL" }
            return "FINAL DEL PARTIDO"
        }
        guard let beat = currentOpenPlayBeat else { return "ARRANCA EL PARTIDO" }
        return eventCopy(for: beat)
    }

    private var currentPenaltyShot: PenaltyShot? {
        guard let penaltyShootout, penaltyShootout.shots.indices.contains(currentPenaltyIndex) else { return nil }
        return penaltyShootout.shots[currentPenaltyIndex]
    }

    private var currentOpenPlayBeat: MatchBeat? {
        beats.first {
            progress >= $0.startProgress && (progress < $0.endProgress || $0.id == beats.last?.id)
        } ?? beats.last
    }

    private func liveGoals(for side: MatchSide) -> Int {
        beats.filter { beat in
            guard case let .shot(shooter, outcome) = beat.action,
                  shooter.side == side,
                  outcome == .goal else { return false }
            let goalCrossing = beat.startProgress + (beat.endProgress - beat.startProgress) * MatchPresentation.shotImpactProgress
            return officialProgress >= goalCrossing
        }.count
    }

    private func eventCopy(for beat: MatchBeat) -> String {
        let local = beat.localProgress(at: progress)
        switch beat.action {
        case .kickoff:
            return "ARRANCA EL PARTIDO"
        case let .carry(player):
            if beat.playPattern == .counterattack { return "SALE DE CONTRA \(team(for: player.side).short.uppercased())" }
            if beat.playPattern == .dribble { return "ENCARA \(team(for: player.side).short.uppercased())" }
            if beat.playPattern == .throughBall { return "CORRE AL ESPACIO" }
            return "AVANZA \(team(for: player.side).short.uppercased())"
        case let .pass(from, _):
            switch beat.playPattern {
            case .oneTwo: return local < 0.22 ? "TOCA Y VA A BUSCAR" : "¡PARED!"
            case .throughBall: return local < 0.22 ? "SE DESMARCA EL DELANTERO" : "PASE AL ESPACIO"
            case .switchPlay: return "CAMBIA DE FRENTE"
            case .counterattack: return "LANZA EL CONTRAATAQUE"
            case .wideCross: return "ABRE A LA BANDA"
            default: break
            }
            return local < 0.22
                ? "LEVANTA LA CABEZA \(team(for: from.side).short.uppercased())"
                : "PASE DE \(team(for: from.side).short.uppercased())"
        case let .cross(from, _):
            return local < 0.16
                ? "DESBORDA \(team(for: from.side).short.uppercased())"
                : local < 0.84
                    ? "TIRA EL CENTRO \(team(for: from.side).short.uppercased())"
                    : "LLEGA EL DELANTERO"
        case let .pressure(_, defender):
            return "PRESIONA \(team(for: defender.side).short.uppercased())"
        case let .duel(carrier, _, retained):
            if local < 0.58 { return "DUELO POR LA PELOTA" }
            return retained
                ? "SIGUE \(team(for: carrier.side).short.uppercased())"
                : "PELOTA DIVIDIDA"
        case let .interception(_, _, defender):
            return local < 0.52
                ? "LEE EL PASE \(team(for: defender.side).short.uppercased())"
                : "INTERCEPTA \(team(for: defender.side).short.uppercased())"
        case let .tackle(_, defender):
            return local < 0.5
                ? "VA AL CRUCE \(team(for: defender.side).short.uppercased())"
                : "RECUPERA \(team(for: defender.side).short.uppercased())"
        case let .foul(carrier, _):
            return "¡FALTA! A FAVOR DE \(team(for: carrier.side).short.uppercased())"
        case let .setPieceSetup(taker, kind):
            let teamName = team(for: taker.side).short.uppercased()
            return kind == .penalty ? "PENAL PARA \(teamName) · TOMA CARRERA"
                : "TIRO LIBRE PARA \(teamName) · SE ARMA LA BARRERA"
        case let .shot(shooter, outcome):
            let teamName = team(for: shooter.side).short.uppercased()
            if local < max(0.34, MatchPresentation.releaseTime(beat, duration: duration) ?? 0.26) {
                if let kind = beat.setPiece {
                    return "\(kind == .penalty ? "PENAL" : "TIRO LIBRE") · TOMA CARRERA \(teamName)"
                }
                return "ARMA EL REMATE \(teamName)"
            }
            if local < MatchPresentation.shotImpactProgress { return "PATEA \(teamName)" }
            switch outcome {
            case .goal: return "GOOOL DE \(teamName)"
            case .saved: return "ATAJADÓN DEL ARQUERO"
            case .wide: return "AFUERA"
            case .blocked: return "BLOQUEA LA DEFENSA"
            }
        case let .restart(_, _, reason):
            switch reason {
            case .kickoffAfterGoal: return "SACA DEL MEDIO"
            case .goalkeeperPossession: return "SALE JUGANDO EL ARQUERO"
            case .goalKick: return local < MatchPresentation.restartCut ? "AFUERA" : "SAQUE DE ARCO"
            case .clearance: return "DESPEJA LA DEFENSA"
            }
        case .finalWhistle:
            return "FINAL DEL PARTIDO"
        }
    }

    private var scoreboard: some View {
        VStack(spacing: 0) {
          HStack(spacing: 16) {
            scoreTeam(.home, score: displayHomeGoals, penaltyScore: homePenaltyDisplay)
            VStack(spacing: 5) {
                HStack(spacing: 5) {
                    Circle().fill(Color(hex: controls.replayEnd != nil || controls.isPaused ? "#FFC93C" : "#7DDB8B"))
                        .frame(width: 6, height: 6)
                    Text(playbackStatus)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(0.8).foregroundColor(.white)
                }
                .frame(minWidth: 94)
                Text(scoreboardTitle)
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Color(hex: "#FFC93C"))
                Text(scoreboardSubtitle)
                    .font(.custom("Nunito-Black", size: 10))
                    .foregroundColor(.white.opacity(0.52))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(home.short) \(displayHomeGoals), \(away.short) \(displayAwayGoals)")
            .accessibilityIdentifier("match.scoreboard")
            scoreTeam(.away, score: displayAwayGoals, penaltyScore: awayPenaltyDisplay)
          }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
          GeometryReader { geometry in
              Rectangle().fill(.white.opacity(0.08))
              Rectangle().fill(Color(hex: "#7DDB8B"))
                  .frame(width: geometry.size.width * officialProgress)
          }.frame(height: 3)
        }
        .background(Color(hex: "#10242E").opacity(0.95))
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }

    private var displayHomeGoals: Int {
        stage == .match ? liveHomeGoals : result.homeGoals
    }

    private var displayAwayGoals: Int {
        stage == .match ? liveAwayGoals : result.awayGoals
    }

    private var homePenaltyDisplay: Int? {
        showPenaltyScene ? livePenaltyScore.home : nil
    }

    private var awayPenaltyDisplay: Int? {
        showPenaltyScene ? livePenaltyScore.away : nil
    }

    private var scoreboardTitle: String {
        if stage == .penalties, let penaltyShootout {
            let shot = Int(officialPenaltyElapsed / penaltyShotDuration) + 1
            return "PEN \(min(shot, penaltyShootout.shots.count))/\(penaltyShootout.shots.count)"
        }
        if showPenaltyScene { return "PENALES" }
        return "\(matchMinute)'"
    }

    private var scoreboardSubtitle: String {
        showPenaltyScene ? "DEFINICIÓN" : "PARTIDO"
    }

    private func scoreTeam(_ side: MatchSide, score: Int, penaltyScore: Int?) -> some View {
        HStack(spacing: 12) {
            if side == .away {
                scoreNumber(score, side: .away)
            } else {
                supportButton(.home)
                Spacer(minLength: 0)
            }
            if let penaltyScore {
                Text("P \(penaltyScore)")
                    .font(.custom("Nunito-Black", size: 15))
                    .foregroundColor(Color(hex: "#FFC93C"))
                    .monospacedDigit()
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
                    .accessibilityLabel("\(team(for: side).name), \(penaltyScore) en penales")
            }
            if side == .home {
                scoreNumber(score, side: .home)
            } else {
                Spacer(minLength: 0)
                supportButton(.away)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func supportButton(_ side: MatchSide) -> some View {
        let team = team(for: side)
        let flag = side == .home ? homeFlag : awayFlag
        let chosen = supportedSide == side
        let accent = Color(hex: "#FFC93C")
        let shape = RoundedRectangle(cornerRadius: 16)
        return Button {
            toggleSupport(side)
        } label: {
            HStack(spacing: 10) {
                FootballBadge(crest: team.crest, size: 44, flag: flag)
                VStack(alignment: .leading, spacing: 0) {
                    Text(team.short.uppercased())
                        .font(.system(size: 22, weight: .black, design: .rounded))
                    Text(chosen ? "MI EQUIPO" : "ALENTAR")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundColor(chosen ? accent : .white.opacity(0.84))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                Spacer(minLength: 0)
                Image(systemName: chosen ? "heart.fill" : "heart")
                    .font(.system(size: 25, weight: .bold))
                    .foregroundColor(chosen ? accent : .white)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: 196, minHeight: 60)
            .foregroundColor(.white)
            .background(chosen ? accent.opacity(0.13) : Color(hex: "#20404D"), in: shape)
            .overlay(shape.strokeBorder(chosen ? accent : .white.opacity(0.18), lineWidth: chosen ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFinished)
        .accessibilityLabel(chosen ? "Dejar de alentar a \(team.name)" : "Alentar a \(team.name)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier(side == .home ? "match.support.home" : "match.support.away")
    }

    private func scoreNumber(_ score: Int, side: MatchSide) -> some View {
        let age = goalAge(for: side)
        return Text("\(score)")
            .font(.system(size: 46, weight: .black, design: .rounded))
            .foregroundColor(age == nil ? .white : Color(hex: "#FFC93C")).monospacedDigit()
            .frame(minWidth: 54)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06)))
            .scaleEffect(reduceMotion ? 1 : 1 + (age.map { 0.16 * exp(-$0 * 4) * sin($0 * 16) } ?? 0))
            .accessibilityHidden(true)
    }

    private func goalAge(for side: MatchSide) -> Double? {
        guard stage == .match, let beat = beats.last(where: {
            $0.action.shotOutcome == .goal && $0.action.primaryPlayer?.side == side &&
            officialProgress >= $0.startProgress + ($0.endProgress - $0.startProgress) * MatchPresentation.shotImpactProgress
        }) else { return nil }
        let impact = beat.startProgress + (beat.endProgress - beat.startProgress) * MatchPresentation.shotImpactProgress
        let age = (officialProgress - impact) * duration
        return age < 2.4 ? age : nil
    }

    private var winnerFlag: String? {
        result.winner.id == home.id ? homeFlag : awayFlag
    }

    private var playbackStatus: String {
        if isFinished { return "FINAL" }
        if controls.replayEnd != nil { return "REPETICIÓN" }
        return controls.isPaused ? "EN PAUSA" : "EN JUEGO"
    }

    private var changeAnnouncement: String? {
        guard stage == .match, let last = changes.history.last,
              presentationTime >= last.time, presentationTime - last.time < 2.8 else { return nil }
        let roster = MatchRoster.squads[team(for: last.side).id] ?? []
        guard roster.indices.contains(last.substitute) else { return nil }
        return "ENTRA " + roster[last.substitute].name
    }

    private var accessibleEvent: String {
        let state = controls.replayEnd == nil ? "" : "Repetición. "
        let pause = controls.isPaused ? "En pausa. " : ""
        return "Minuto \(matchMinute). \(home.short) \(displayHomeGoals), \(away.short) \(displayAwayGoals). \(state)\(pause)\(currentEvent)"
    }

    private var playbackButtons: some View {
        let paused = controls.isPaused
        let replaying = controls.replayEnd != nil
        let available = replaying || controls.canReplay(at: playback.elapsed, in: phaseRange)
        return HStack(spacing: 10) {
            if stage == .match && !replaying {
                Button {
                    playback.pause()
                    soundscape.setPlaying(false)
                    showingBench = true
                } label: {
                    playbackLabel("CAMBIOS", icon: "arrow.left.arrow.right", highlighted: true)
                }
                .accessibilityIdentifier("match.bench")
            }
            Button {
                soundEnabled.toggle()
                soundscape.setPlaying(soundEnabled && shouldPlay())
            } label: {
                playbackLabel(soundEnabled ? "SONIDO" : "SILENCIO",
                              icon: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill", highlighted: false)
            }
            .accessibilityLabel(soundEnabled ? "Silenciar el estadio" : "Activar el sonido del estadio")
            .accessibilityValue(soundEnabled ? "Activado" : "Silenciado")
            .accessibilityIdentifier("match.audio")

            Button {
                if controls.replayEnd != nil {
                    returnToMatch()
                } else if let start = controls.beginReplay(at: playback.elapsed, in: phaseRange) {
                    playback.seek(to: start)
                    updatePlayback()
                }
            } label: {
                playbackLabel(replaying ? "VOLVER" : "OTRA VEZ",
                              icon: replaying ? "forward.end.fill" : "gobackward", highlighted: replaying)
            }
            .disabled(!available)
            .opacity(available ? 1 : 0.45)
            .accessibilityLabel(replaying ? "Volver al partido" : "Repetir la jugada")
            .accessibilityHint(replaying ? "Termina la repetición" : "Muestra los últimos segundos sin cambiar el marcador")
            .accessibilityIdentifier("match.replay")

            Button {
                controls.togglePause()
                updatePlayback()
            } label: {
                playbackLabel(paused ? "SEGUIR" : "PAUSA",
                              icon: paused ? "play.fill" : "pause.fill", highlighted: paused)
            }
            .accessibilityLabel(paused ? "Reanudar" : "Pausar")
            .accessibilityValue(replaying ? "Repetición" : "Partido")
            .accessibilityIdentifier("match.pause")
        }
        .buttonStyle(.plain)
    }

    private func playbackLabel(_ title: String, icon: String, highlighted: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 24, weight: .bold))
            Text(title).font(.system(size: 12, weight: .black, design: .rounded))
        }
        .frame(width: 84, height: 60)
        .foregroundColor(highlighted ? Color(hex: "#10242E") : .white)
        .background(highlighted ? Color(hex: "#FFC93C") : Color(hex: "#28525C"),
                    in: RoundedRectangle(cornerRadius: 18))
        .contentShape(Rectangle())
    }

    private var bottomEvent: some View {
        HStack(spacing: 14) {
            Image(systemName: changeAnnouncement == nil ? eventIcon : "arrow.left.arrow.right")
                .font(.system(size: 23, weight: .bold))
                .frame(width: 44, height: 40)
                .foregroundColor(Color(hex: "#FFC93C"))
            Text(changeAnnouncement ?? currentEvent)
            .font(.system(size: 22, weight: .black, design: .rounded))
            .foregroundColor((currentEvent.contains("GOOOL") || currentEvent.contains("ATAJAD")) ? Color(hex: "#FFC93C") : .white)
            .lineLimit(2)
            .minimumScaleFactor(0.65)
            Spacer(minLength: 0)
        }
            .padding(.horizontal, 18)
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(0.26))
            .cornerRadius(20)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibleEvent)
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier("match.event")
    }

    private var eventIcon: String {
        if isFinished { return "flag.checkered" }
        if currentEvent.contains("GOOOL") { return "star.fill" }
        if currentEvent.contains("ATAJA") { return "hand.raised.fill" }
        if currentEvent.contains("FALTA") { return "hand.raised.fill" }
        if currentOpenPlayBeat?.setPiece != nil { return "scope" }
        guard let action = currentOpenPlayBeat?.action else { return "soccerball" }
        if action.isShot { return "scope" }
        if action.defender != nil { return "shield.fill" }
        if action.isPass || action.isCross { return "arrow.triangle.branch" }
        return "soccerball"
    }

    private var finishedPanel: some View {
        VStack(spacing: 16) {
            Text(finishedTitle)
                .font(.custom("Nunito-Black", size: 24))
                .foregroundColor(Color(hex: "#FFC93C"))
            Group {
                if isDrawWithoutPenalty {
                    HStack(spacing: 20) {
                        teamMark(team: home, flag: homeFlag, size: 74)
                        Text("-")
                            .font(.custom("Nunito-Black", size: 36))
                            .foregroundColor(Color(hex: "#FFC93C"))
                        teamMark(team: away, flag: awayFlag, size: 74)
                    }
                } else if let winnerFlag {
                    Text(winnerFlag).font(.system(size: 84))
                } else {
                    CrestView(crest: result.winner.crest, size: 96)
                }
            }
            .padding(14)
            .background(Circle().fill(Color.white))
            .shadow(color: Color(hex: "#FFC93C").opacity(0.75), radius: 22, x: 0, y: 0)
            Text(isDrawWithoutPenalty ? "EMPATE" : result.winner.name.uppercased())
                .font(.custom("Nunito-Black", size: 34))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("\(result.homeGoals) - \(result.awayGoals)")
                .font(.custom("Nunito-Black", size: 48))
                .foregroundColor(.white)
                .monospacedDigit()
            if let finalPenaltyScore, shouldShowPenaltyShootout {
                Text("PENALES \(home.short.uppercased()) \(finalPenaltyScore.home) - \(finalPenaltyScore.away) \(away.short.uppercased())")
                    .font(.custom("Nunito-Black", size: 17))
                    .foregroundColor(Color(hex: "#FFC93C"))
                    .monospacedDigit()
            }
            Button {
                if soundEnabled { SoundManager.shared.playTap() }
                onFinish(result)
            } label: {
                Text("CERRAR")
                    .font(.custom("Nunito-Black", size: 20))
                    .foregroundColor(Color(hex: "#263645"))
                    .padding(.horizontal, 42)
                    .frame(height: 58)
                    .background(Color(hex: "#FFC93C"))
                    .cornerRadius(20)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("match.close")
        }
        .padding(36)
        .frame(maxWidth: 540)
        .background(Color(hex: "#172330").opacity(0.94))
        .cornerRadius(30)
        .overlay(
            RoundedRectangle(cornerRadius: 30)
                .stroke(Color(hex: "#FFC93C").opacity(0.72), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.34), radius: 30, x: 0, y: 18)
    }

    private var finishedTitle: String {
        if shouldShowPenaltyShootout { return "GANÓ POR PENALES" }
        if isDrawWithoutPenalty { return "EMPATE FINAL" }
        return "FINAL DEL PARTIDO"
    }

    @ViewBuilder
    private func teamMark(team: Team, flag: String?, size: CGFloat) -> some View {
        FootballBadge(crest: team.crest, size: size, flag: flag)
    }

    private func team(for side: MatchSide) -> Team {
        switch side {
        case .home: return home
        case .away: return away
        }
    }
}


import AVFoundation

@MainActor
private final class MatchReader: ObservableObject {
    private let voice = AVSpeechSynthesizer()
    func say(_ name: String) {
        stop()
        let phrase = AVSpeechUtterance(string: name.lowercased())
        phrase.voice = AVSpeechSynthesisVoice(language: "es-AR") ?? AVSpeechSynthesisVoice(language: "es-ES")
        phrase.rate = 0.41
        voice.speak(phrase)
    }
    func stop() { voice.stopSpeaking(at: .immediate) }
}

private struct MatchBench: View {
    let home: Team
    let away: Team
    let changes: MatchChanges
    let time: Double
    let close: () -> Void
    let confirm: (MatchSide, Int, Int) -> Void
    @State var side: MatchSide
    @State var out: Int?
    @State var incoming: Int?
    @StateObject private var reader = MatchReader()

    private let navy = Color(hex: "#102B3C")
    private let mint = Color(hex: "#70E7B1")
    private let gold = Color(hex: "#FFD451")
    private var team: Team { side == .home ? home : away }
    private var roster: [MatchFootballer] { MatchRoster.squads[team.id] ?? [] }
    private var active: [MatchFootballer] { changes.field(roster, side: side, at: time) }
    private var bench: [Int] { changes.bench(roster, side: side) }
    private var style: MatchKitStyle {
        let kits = MatchKitStyle.pair(home: home, away: away)
        return side == .home ? kits.0 : kits.1
    }
    private var ready: Bool { out != nil && incoming != nil }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                ForEach([MatchSide.home, .away], id: \.self) { s in
                    let club = s == .home ? home : away
                    Button {
                        side = s
                        out = nil
                        incoming = nil
                        reader.stop()
                    } label: {
                        HStack {
                            FootballBadge(crest: club.crest, size: 32)
                            Text(club.name.uppercased()).lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .padding(.horizontal, 14).frame(height: 52)
                        .foregroundStyle(side == s ? navy : .white)
                        .background(side == s ? gold : Color.white.opacity(0.12), in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                Button(action: close) {
                    Label("VOLVER", systemImage: "xmark").padding(.horizontal, 16).frame(height: 52)
                        .background(.white.opacity(0.13), in: Capsule())
                }
                .accessibilityIdentifier("bench.close")
            }
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 10) {
                    Label("¿QUIÉN SALE?", systemImage: "arrow.up.left").foregroundStyle(gold)
                    fitted {
                        VStack(spacing: 7) {
                            ForEach(0..<((active.count + 1) / 2), id: \.self) { row in
                                HStack(spacing: 7) {
                                    card(active[2 * row], 2 * row, onField: true)
                                    if active.indices.contains(2 * row + 1) {
                                        card(active[2 * row + 1], 2 * row + 1, onField: true)
                                    } else {
                                        Color.clear.frame(maxWidth: .infinity).frame(height: 54)
                                    }
                                }
                            }
                        }
                    }
                }.frame(maxWidth: .infinity)
                VStack(spacing: 10) {
                    Label("BANCO · ¿QUIÉN ENTRA?", systemImage: "arrow.down.right").foregroundStyle(mint)
                    fitted {
                        VStack(spacing: 8) {
                            ForEach(bench, id: \.self) { i in
                                card(roster[i], i, onField: false)
                            }
                            if bench.isEmpty { Text(active.isEmpty ? "SIN PLANTEL" : "YA HICISTE LOS CAMBIOS") }
                        }
                    }
                }.frame(maxWidth: 355)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            HStack(spacing: 14) {
                if let out, active.indices.contains(out) {
                    Text("SALE  " + active[out].name).foregroundStyle(gold)
                    if let incoming, roster.indices.contains(incoming) {
                        Text("ENTRA  " + roster[incoming].name).foregroundStyle(mint)
                    } else { Text(out == 0 ? "ELEGÍ OTRO ARQUERO" : "ELEGÍ UN SUPLENTE") }
                } else {
                    Label("TOCÁ PARA ESCUCHAR", systemImage: "speaker.wave.2.fill")
                }
                Spacer(minLength: 0)
                Button {
                    if let out, let incoming { confirm(side, out, incoming) }
                } label: {
                    Label("HACER CAMBIO", systemImage: "arrow.left.arrow.right")
                        .padding(.horizontal, 20).frame(height: 58)
                        .foregroundStyle(navy).background(ready ? mint : Color.gray, in: Capsule())
                }
                .disabled(!ready).accessibilityIdentifier("bench.confirm")
            }
            .lineLimit(1).minimumScaleFactor(0.55)
        }
        .padding(20)
        .frame(maxWidth: 1150, maxHeight: 720)
        .background(navy, in: RoundedRectangle(cornerRadius: 30))
        .padding(16)
        .font(.system(size: 19, weight: .black, design: .rounded))
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .onDisappear { reader.stop() }
    }

    private func fitted<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .vertical) {
            content().fixedSize(horizontal: false, vertical: true)
            ScrollView { content() }
        }
    }

    private func card(_ player: MatchFootballer, _ i: Int, onField: Bool) -> some View {
        let selected = onField ? out == i : incoming == i
        let available = onField || out.map { ($0 == 0) == (i == 11) } == true
        let tint = onField ? gold : mint
        let kit = style
        let keeper = onField ? i == 0 : i == 11
        return Button {
            reader.say(player.name)
            if onField {
                out = i
                incoming = nil
            } else if available { incoming = i }
        } label: {
            HStack(spacing: 6) {
                ZStack {
                    Canvas { context, size in
                        let rect = CGRect(origin: .zero, size: size)
                        if keeper { context.fill(Path(rect), with: .color(Color(hex: side == .home ? "#F64470" : "#8945D8"))) }
                        else { kit.drawShirt(in: &context, rect: rect) }
                    }
                    .frame(width: 44, height: 40)
                    .mask(Image(systemName: "tshirt.fill").resizable().scaledToFit())
                    Text(String(player.number)).font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(.white).padding(.horizontal, 3).background(navy, in: RoundedRectangle(cornerRadius: 4))
                }
                Text(player.name).font(.system(size: 18, weight: .black, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.52).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "checkmark.circle.fill" : "speaker.wave.2.fill").font(.system(size: 14))
            }
            .padding(.horizontal, 9).frame(height: 54)
            .foregroundStyle(selected ? navy : .white)
            .background(selected ? tint : Color.white.opacity(available ? 0.15 : 0.07), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(player.number) \(player.name)")
        .accessibilityIdentifier("bench.\(onField ? "out" : "in").\(i)")
    }
}

private enum MatchSimulationStage {
    case match
    case penalties
    case finished
}

struct PenaltyShootout: Equatable {
    let shots: [PenaltyShot]

    func score(after visibleShots: Int) -> (home: Int, away: Int) {
        let visible = shots.prefix(max(0, min(visibleShots, shots.count)))
        let homeGoals = visible.filter { $0.side == .home && $0.outcome == .goal }.count
        let awayGoals = visible.filter { $0.side == .away && $0.outcome == .goal }.count
        return (homeGoals, awayGoals)
    }

    var finalWinnerSide: MatchSide? {
        let final = score(after: shots.count)
        if final.home > final.away { return .home }
        if final.away > final.home { return .away }
        return nil
    }
}

struct PenaltyShot: Equatable, Identifiable {
    let id = UUID()
    let side: MatchSide
    let outcome: PenaltyShotOutcome
    let target: CGPoint
    let keeperTarget: CGPoint
}

enum PenaltyShotOutcome: Equatable {
    case goal
    case save
}

enum PenaltyShootoutFactory {
    static func makeShootout(home: Team, away: Team, winner: Team) -> PenaltyShootout {
        var rng = SystemRandomNumberGenerator()
        return makeShootout(home: home, away: away, winner: winner, rng: &rng)
    }

    static func makeShootout<R: RandomNumberGenerator>(
        home: Team,
        away: Team,
        winner: Team,
        rng: inout R
    ) -> PenaltyShootout {
        let winnerSide: MatchSide = winner.id == home.id ? .home : .away
        let winnerGoals = Int.random(in: 4...5, using: &rng)
        let loserGoals = max(1, winnerGoals - Int.random(in: 1...2, using: &rng))
        let homeGoalTarget = winnerSide == .home ? winnerGoals : loserGoals
        let awayGoalTarget = winnerSide == .away ? winnerGoals : loserGoals
        let homeOutcomes = outcomes(goalCount: homeGoalTarget, rng: &rng)
        let awayOutcomes = outcomes(goalCount: awayGoalTarget, rng: &rng)
        var shots: [PenaltyShot] = []

        for round in 0..<5 {
            shots.append(makeShot(side: .home, outcome: homeOutcomes[round], round: round, rng: &rng))
            shots.append(makeShot(side: .away, outcome: awayOutcomes[round], round: round, rng: &rng))
        }

        return PenaltyShootout(shots: shots)
    }

    private static func outcomes<R: RandomNumberGenerator>(goalCount: Int, rng: inout R) -> [PenaltyShotOutcome] {
        let clampedGoals = max(0, min(5, goalCount))
        var outcomes = Array(repeating: PenaltyShotOutcome.goal, count: clampedGoals)
        outcomes += Array(repeating: PenaltyShotOutcome.save, count: 5 - clampedGoals)
        outcomes.shuffle(using: &rng)
        return outcomes
    }

    private static func makeShot<R: RandomNumberGenerator>(
        side: MatchSide,
        outcome: PenaltyShotOutcome,
        round: Int,
        rng: inout R
    ) -> PenaltyShot {
        let columns: [CGFloat] = [0.40, 0.50, 0.60]
        let heights: [CGFloat] = [0.22, 0.29, 0.36]
        let target = CGPoint(
            x: columns[Int.random(in: 0..<columns.count, using: &rng)],
            y: heights[(round + Int.random(in: 0..<heights.count, using: &rng)) % heights.count]
        )
        let wrongSideX: CGFloat = target.x < 0.5 ? 0.62 : 0.38
        let keeperTarget = outcome == .save
            ? CGPoint(x: target.x, y: min(0.39, max(0.23, target.y)))
            : CGPoint(x: wrongSideX, y: min(0.39, max(0.24, target.y + CGFloat.random(in: -0.03...0.03, using: &rng))))

        return PenaltyShot(side: side, outcome: outcome, target: target, keeperTarget: keeperTarget)
    }
}

private struct PenaltyShootoutView: View {
    let home: Team
    let away: Team
    let homeFlag: String?
    let awayFlag: String?
    let shootout: PenaltyShootout
    let elapsed: TimeInterval
    let visibleShotCount: Int
    let duration: TimeInterval
    let reduceMotion: Bool
    var changes = MatchChanges()

    var body: some View {
        GeometryReader { geo in
            let interval = max(0.001, duration / Double(max(1, shootout.shots.count)))
            let index = max(0, min(shootout.shots.count - 1, Int(elapsed / interval)))
            let phase = min(1, max(0, (elapsed - Double(index) * interval) / interval))
            let styles = MatchKitStyle.pair(home: home, away: away, changes: changes, at: .infinity)
            let scale = min(geo.size.width / 1080, geo.size.height / 640)
            if shootout.shots.indices.contains(index) {
                let shot = shootout.shots[index]
                let scene = PenaltyScene(
                    shot: shot, index: index, phase: phase,
                    kit: shot.side == .home ? styles.0 : styles.1,
                    reduceMotion: reduceMotion,
                    keeperNumber: (shot.side == .home ? styles.1 : styles.0).number(for: 0))
                ZStack(alignment: .bottom) {
                    Canvas { context, size in
                        scene.draw(in: &context, size: size)
                    }
                    .accessibilityHidden(true)
                    if phase >= MatchPresentation.shotImpactProgress {
                        Text(shot.outcome == .goal ? "¡GOOOL!" : "¡ATAJÓ!")
                            .font(.system(size: 36 * scale, weight: .black, design: .rounded))
                            .foregroundStyle(shot.outcome == .goal ? Color(hex: "#FFCF3F") : .white)
                            .padding(.horizontal, 26 * scale)
                            .padding(.vertical, 6 * scale)
                            .background(Capsule().fill(Color(hex: "#102635").opacity(0.96)))
                            .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 1.5 * scale))
                            .position(x: geo.size.width / 2, y: geo.size.height * 0.085)
                    }
                    let kicker = shot.side == .home ? styles.0 : styles.1
                    let slot = PenaltyScene.slot(index)
                    if kicker.players.indices.contains(slot) {
                        MatchNameTag(player: kicker.players[slot], team: shot.side == .home ? home : away)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 96 * scale).padding(.leading, 18)
                    }
                    PenaltyShootoutStrip(
                        home: home, away: away, homeFlag: homeFlag, awayFlag: awayFlag,
                        shots: shootout.shots, visibleShotCount: visibleShotCount,
                        score: shootout.score(after: visibleShotCount), scale: scale
                    )
                    .padding(.bottom, 10 * scale)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.18), lineWidth: 2))
            }
        }
    }
}

private struct PenaltyShootoutStrip: View {
    let home: Team
    let away: Team
    let homeFlag: String?
    let awayFlag: String?
    let shots: [PenaltyShot]
    let visibleShotCount: Int
    let score: (home: Int, away: Int)
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 18 * scale) {
            row(.home, home, homeFlag, score.home)
            Rectangle().fill(.white.opacity(0.3)).frame(width: scale, height: 26 * scale)
            row(.away, away, awayFlag, score.away)
        }
        .padding(.horizontal, 20 * scale)
        .padding(.vertical, 8 * scale)
        .background(Capsule().fill(Color(hex: "#102635").opacity(0.94)))
        .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 1.2 * scale))
    }

    private func row(_ side: MatchSide, _ team: Team, _ flag: String?, _ score: Int) -> some View {
        HStack(spacing: 9 * scale) {
            FootballBadge(crest: team.crest, size: 29 * scale, flag: flag)
            Text(team.short.uppercased()).foregroundStyle(.white)
                .font(.system(size: 18 * scale, weight: .black, design: .rounded))
            ForEach(shots.indices.filter { shots[$0].side == side }, id: \.self) { i in
                let visible = i < visibleShotCount
                let goal = shots[i].outcome == .goal
                Circle().fill(visible ? Color(hex: goal ? "#7DDB8B" : "#FF8870") : Color.white.opacity(0.15))
                    .frame(width: 18 * scale, height: 18 * scale)
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: scale))
                    .overlay {
                        if visible {
                            Image(systemName: goal ? "checkmark" : "xmark")
                                .font(.system(size: 10 * scale, weight: .black))
                                .foregroundStyle(Color(hex: "#102635"))
                        }
                    }
            }
            Text("\(score)").foregroundStyle(Color(hex: "#FFCF3F"))
                .font(.system(size: 24 * scale, weight: .black, design: .rounded)).monospacedDigit()
        }
    }
}

// One world-space play, sampled by both cameras. The goal line is z = 0;
// x runs along the crossbar, y is height and the penalty spot is at z = 11.
private struct PenaltyScene {
    static func slot(_ index: Int) -> Int { [9, 8, 10, 7, 6, 5, 4, 3, 2, 1, 0][(index / 2) % 11] }
    let shot: PenaltyShot
    let index: Int
    let phase: CGFloat
    let kit: MatchKitStyle
    let reduceMotion: Bool
    var keeperNumber = 1

    private struct Position {
        let x, y, z: CGFloat
        init(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) {
            self.x = x
            self.y = y
            self.z = z
        }
    }

    private struct Camera {
        let size: CGSize
        let distance, cosine, sine, focal, height, center, horizon: CGFloat

        func scale(_ x: CGFloat, _ z: CGFloat) -> CGFloat {
            focal / max(0.5, distance - x * sine - z * cosine)
        }

        func p(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CGPoint {
            let f = scale(x, z)
            return CGPoint(x: center + (x * cosine - z * sine) * f, y: horizon + (height - y) * f)
        }

        func project(_ v: Position) -> CGPoint { p(v.x, v.y, v.z) }
    }

    private var impact: CGFloat { MatchPresentation.shotImpactProgress }
    private var goal: Bool { shot.outcome == .goal }
    private var foot: CGFloat { shot.side == .home ? 1 : -1 }
    // Hold the wind-up, then shoot at game speed. Score and reaction
    // share the same impact, even across camera cuts.
    static let strike: CGFloat = 0.655
    private var time: CGFloat {
        if !reduceMotion {
            if phase < Self.strike {
                let t = phase / Self.strike
                return 0.44 * t * (0.35 + 0.65 * t)
            }
            if phase < impact { return 0.44 + (phase - Self.strike) * (impact - 0.44) / (impact - Self.strike) }
            return phase
        }
        if phase < Self.strike { return 0 }
        if phase < impact { return 0.6 }
        return goal ? 0.98 : 0.81
    }
    private var sideCamera: Bool { !reduceMotion && time >= 0.645 && (!goal || time < 0.914) }
    private var after: CGFloat { clamp((time - impact) / (1 - impact)) }
    private var targetX: CGFloat { (shot.target.x - 0.5) * (goal ? 29 : 23) }
    private var targetY: CGFloat { max(0.38, min(2.04, 1.18 + (0.29 - shot.target.y) * 11.6)) }

    private func clamp(_ value: CGFloat) -> CGFloat { min(1, max(0, value)) }
    private func ease(_ value: CGFloat) -> CGFloat {
        let t = clamp(value)
        return t * t * (3 - 2 * t)
    }
    private func camera(_ size: CGSize) -> Camera {
        let h = size.height
        if sideCamera {
            // Cut on the moving ball. Keep the near post and the entire net in view.
            let pan = ease((time - 0.645) / 0.2)
            let s: CGFloat = (0.36 + 0.23 * pan) * foot
            let d: CGFloat = 17.5 - 1.2 * pan
            return Camera(
                size: size, distance: d, cosine: sqrt(1 - s * s), sine: s,
                focal: min(h * 2.67, size.width * 1.59), height: 3.25,
                center: size.width * (0.5 + foot * (0.078 - 0.035 * pan)),
                horizon: h * (0.054 + 0.052 * pan))
        }
        let run = reduceMotion ? 0 : ease(time / 0.53)
        let d: CGFloat = 23.4 - 4.0 * run
        let orbit = reduceMotion ? 0 : ease((time - 0.44) / 0.15)
        let s: CGFloat = foot * (0.062 + 0.075 * run + 0.046 * orbit)
        let lens: CGFloat = 2.22 + 0.08 * run
        return Camera(
            size: size, distance: d, cosine: sqrt(1 - s * s), sine: s,
            focal: h * lens, height: 2.5, center: size.width * (0.5 + (0.047 + 0.083 * run) * foot),
            horizon: h * (0.431 - lens * 2.5 / d))
    }

    private func ball(at t: CGFloat) -> Position {
        let u = clamp((t - 0.44) / (impact - 0.44))
        let flight = u + 0.19 * u * (1 - u)
        let depth: CGFloat = goal ? -0.12 : 0.42
        if t <= impact {
            let bend = 0.30 * sin(.pi * flight) * foot
            return Position(
                targetX * flight + bend,
                0.115 + (targetY - 0.115) * flight + 1.55 * flight * (1 - flight),
                11 + (depth - 11) * flight)
        }
        let age = clamp((t - impact) / (1 - impact))
        if goal {
            let net = clamp(age / 0.31)
            let drop = clamp((age - 0.26) / 0.74)
            let bounce = 0.22 * max(0, sin((drop - 0.72) * .pi / 0.28))
            let y = max(0.115, targetY - 0.12 * net - 1.85 * targetY * drop * drop) + bounce
            return Position(targetX * (1 + 0.052 * net), y, depth - 1.93 * net + 0.92 * ease(drop))
        }
        if abs(targetX) < 0.01 {
            let catchY = targetY + (0.92 - targetY) * ease(age / 0.58)
            return Position(0, catchY, 0.42)
        }
        let side: CGFloat = targetX < 0 ? -1 : 1
        let y = max(0.115, targetY + 1.24 * age - (targetY + 1.5) * age * age)
        return Position(targetX + side * 0.9 * age, y, depth + 2.4 * age)
    }

    func draw(in context: inout GraphicsContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let cam = camera(size)
        stadium(&context, cam)
        goalFrame(&context, cam)
        let b = ball(at: time)
        let radius = max(size.height * 0.015, cam.scale(b.x, b.z) * 0.125)
        let ground = cam.p(b.x, 0, b.z)
        let shadow = CGRect(
            x: ground.x - radius, y: ground.y - radius * 0.22,
            width: 2 * radius, height: 0.44 * radius)
        context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.31 / (1 + b.y))))
        keeper(&context, cam)
        if !sideCamera { kicker(&context, cam) }
        football(&context, cam, b, radius)
        if goal && !reduceMotion && after > 0.58 { celebration(&context, cam) }
    }

    private func line(_ ctx: inout GraphicsContext, _ points: [CGPoint], _ color: Color, _ width: CGFloat) {
        var path = Path()
        path.addLines(points)
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func stadium(_ ctx: inout GraphicsContext, _ cam: Camera) {
        let w = cam.size.width
        let h = cam.size.height
        let edge = cam.p(0, 0, -6).y
        func background(_ x: CGFloat, height: CGFloat) -> CGPoint {
            let screen = (x - cam.center) / cam.focal
            let worldX = (screen * (cam.distance + 6 * cam.cosine) - 6 * cam.sine) / (cam.cosine + screen * cam.sine)
            return cam.p(worldX, height, -6)
        }
        let near = background(-1, height: 0)
        let far = background(w + 1, height: 0)
        let left = background(-1, height: 0.51)
        let right = background(w + 1, height: 0.51)
        let slope = (right.y - left.y) / w
        ctx.fill(
            Path(CGRect(origin: .zero, size: cam.size)),
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#101A31"), Color(hex: "#325266")]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: edge)))
        let palette = [kit.primary, kit.secondary, Color.white, Color(hex: "#FBCD56"), Color(hex: "#6B98B3")]
        let cheer = goal && !reduceMotion ? ease(after * 7) : 0
        for row in 0..<9 {
            var dots = Array(repeating: Path(), count: 5)
            let level = (CGFloat(row) + 0.65) / 9
            for i in 0..<90 {
                let seed = (i * 29 + row * 37 + i * row * 7) % 73
                let dx = CGFloat(i) + CGFloat(seed % 4) * 0.16
                let x = (dx / 89) * w
                let y = (left.y + slope * x) * level
                let lift = h * 0.009 * cheer * sin(CGFloat(seed) + after * 10)
                let r = h * (0.0036 + 0.00028 * CGFloat(row))
                let dy = CGFloat(seed % 5) * h * 0.0016
                dots[seed % 5].addEllipse(in: CGRect(x: x - r, y: y - r + dy + lift, width: 2 * r, height: 2.35 * r))
            }
            for i in dots.indices {
                ctx.fill(dots[i], with: .color(palette[i].opacity(0.30 + 0.038 * Double(row) + 0.20 * cheer)))
            }
        }
        var board = Path()
        board.addLines([left, right, far, near])
        board.closeSubpath()
        ctx.fill(board, with: .color(Color(hex: "#122B42")))
        for i in 0..<4 {
            let cx = (CGFloat(i) + 0.5) * w / 4
            let center = background(cx, height: 0.25)
            var banner = ctx
            banner.translateBy(x: center.x, y: center.y)
            banner.rotate(by: .radians(atan(slope)))
            let label = Text("CAMISETAS  BASTI").font(.system(size: 0.018 * h, weight: .black, design: .rounded))
                .foregroundColor(i.isMultiple(of: 2) ? .white : Color(hex: "#FFCF3F"))
            banner.draw(label, at: .zero)
        }
        line(&ctx, [left, right], .white.opacity(0.56), h * 0.002)
        var pitch = Path()
        pitch.addLines([near, far, CGPoint(x: w + 1, y: h), CGPoint(x: -1, y: h)])
        pitch.closeSubpath()
        ctx.fill(
            pitch,
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#21844D"), Color(hex: "#41A753"), Color(hex: "#12623E")]),
                startPoint: CGPoint(x: 0, y: edge), endPoint: CGPoint(x: 0, y: h)))
        var lawn = ctx
        lawn.clip(to: pitch)
        for i in -5...5 {
            let x = CGFloat(i) * 5.6
            let z: CGFloat = sideCamera ? 12 : 18
            var path = Path()
            path.addLines([cam.p(x, 0, -10), cam.p(x + 2.8, 0, -10), cam.p(x + 2.8, 0, z), cam.p(x, 0, z)])
            path.closeSubpath()
            lawn.fill(path, with: .color(.white.opacity(0.047)))
        }
        line(&lawn, [cam.p(-15, 0, 0), cam.p(15, 0, 0)], .white.opacity(0.85), h * 0.005)
        line(
            &lawn, [cam.p(-9.16, 0, 0), cam.p(-9.16, 0, 5.5), cam.p(9.16, 0, 5.5), cam.p(9.16, 0, 0)],
            .white.opacity(0.86), h * 0.006)
        if !sideCamera {
            let spot = cam.p(0, 0, 11)
            let r = cam.scale(0, 11) * 0.15
            lawn.fill(
                Path(ellipseIn: CGRect(x: spot.x - r, y: spot.y - 0.3 * r, width: 2 * r, height: 0.6 * r)),
                with: .color(.white.opacity(0.95)))
        }
    }

    private func goalFrame(_ ctx: inout GraphicsContext, _ cam: Camera) {
        let h = cam.size.height
        let flex = goal && !reduceMotion ? 0.48 * max(0, 1 - abs(after - 0.31) / 0.26) : 0
        func net(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let dx = x - targetX
            let dy = y - targetY
            let movement = flex * max(0, 1 - (dx * dx + dy * dy) * 0.57)
            return cam.p(x, y, -1.84 - movement)
        }
        var netting = Path()
        for i in 0...32 {
            let x = 7.32 * (CGFloat(i) / 32 - 0.5)
            netting.move(to: cam.p(x, 2.44, 0))
            for j in (0...11).reversed() { netting.addLine(to: net(x, CGFloat(j) * 2.44 / 11)) }
        }
        for j in 0...11 {
            let y = CGFloat(j) * 2.44 / 11
            netting.move(to: cam.p(-3.66, y, 0))
            for i in 0...32 { netting.addLine(to: net(7.32 * (CGFloat(i) / 32 - 0.5), y)) }
            netting.addLine(to: cam.p(3.66, y, 0))
        }
        for i in 1...8 {
            let z = -1.84 * CGFloat(i) / 8
            netting.move(to: cam.p(-3.66, 0, z))
            netting.addLine(to: cam.p(-3.66, 2.44, z))
            netting.addLine(to: cam.p(3.66, 2.44, z))
            netting.addLine(to: cam.p(3.66, 0, z))
        }
        var backing = Path()
        backing.addLines([net(-3.66, 0), net(-3.66, 2.44), net(3.66, 2.44), net(3.66, 0)])
        backing.closeSubpath()
        ctx.fill(backing, with: .color(Color(hex: "#0A2438").opacity(0.30)))
        ctx.stroke(netting, with: .color(.white.opacity(0.49)), lineWidth: h * 0.0018)
        let posts = [cam.p(-3.66, 0, 0), cam.p(-3.66, 2.44, 0), cam.p(3.66, 2.44, 0), cam.p(3.66, 0, 0)]
        line(&ctx, posts, Color(hex: "#22435A").opacity(0.7), h * 0.018)
        line(&ctx, posts, .white, h * 0.012)
        line(
            &ctx, [cam.p(-3.66, 0, 0), net(-3.66, 0), net(3.66, 0), cam.p(3.66, 0, 0)], .white.opacity(0.85), h * 0.004)
    }

    private func keeper(_ ctx: inout GraphicsContext, _ cam: Camera) {
        let side: CGFloat = shot.keeperTarget.x < 0.5 ? -1 : 1
        let centerSave = !goal && abs(targetX) < 0.01
        let push = ease((time - 0.542) / 0.238)
        let load = ease((time - 0.34) / 0.16) * (1 - push)
        let land = ease(after / 0.58)
        let reach: CGFloat = centerSave ? 0 : push
        let x = side * reach * (1.26 + 0.34 * land)
        let handY = goal ? 1.18 + (0.29 - shot.keeperTarget.y) * 10 : targetY
        let y = 0.92 - 0.16 * load + 0.23 * sin(push * .pi)
        let diveY = centerSave ? max(0.48, handY - 0.74) : max(0.39, handY - 0.42)
        let bodyY = (y + (diveY - y) * push) * (1 - land) + (centerSave ? 0.64 : 0.2) * land
        let root = cam.p(x, bodyY, 0.22)
        let scale = cam.scale(x, 0.22)
        let angle = side * reach * (1.16 + 0.40 * land)
        let shadow = cam.p(x, 0, 0.22)
        ctx.fill(
            Path(
                ellipseIn: CGRect(
                    x: shadow.x - scale * 0.71, y: shadow.y - scale * 0.074,
                    width: scale * 1.42, height: scale * 0.15)), with: .color(.black.opacity(0.26)))
        var body = ctx
        body.translateBy(x: root.x, y: root.y)
        body.rotate(by: .radians(angle))
        body.scaleBy(x: scale / 100, y: scale / 100)
        let shirt = Color(hex: shot.side == .home ? "#8934D3" : "#EC3C56")
        let dark = Color(hex: "#17223B")
        let skin = Color(hex: "#C78757")
        var catches: [(CGPoint, CGPoint, CGPoint)] = []
        for sign: CGFloat in [-1, 1] {
            let hip = CGPoint(x: sign * 11, y: 2)
            let squat = centerSave ? max(0, 0.92 - bodyY) : 0.16 * load
            let knee = CGPoint(x: sign * (26 + squat * 47 - reach * 10), y: 40 - squat * 59)
            let boot = CGPoint(x: sign * (36 - reach * 24), y: 87 - squat * 100 - reach * 7)
            line(&body, [hip, knee, boot], dark, 14)
            line(&body, [knee, boot], shirt, 12)
            line(&body, [boot, CGPoint(x: boot.x + sign * 10, y: boot.y)], dark, 11)
            let shoulder = CGPoint(x: sign * 19, y: -41)
            let gloveX: CGFloat = centerSave ? sign * 0.148 : side * 2.30 + sign * 0.045
            let gloveY = (handY + (centerSave ? 0 : sign * 0.11)) * (1 - land) + (centerSave ? 0.92 : 0.17) * land
            let target = cam.p(gloveX + side * land * reach * 0.34, gloveY, 0.42)
            let dx = (target.x - root.x) * 100 / scale
            let dy = (target.y - root.y) * 100 / scale
            let gx = dx * cos(angle) + dy * sin(angle)
            let gy = dy * cos(angle) - dx * sin(angle)
            // Reach over the head as the torso turns, then lock the gloves to the ball.
            let contact = centerSave ? push : ease((push - 0.62) / 0.38)
            let arm = centerSave ? 0 : push
            let lift = CGPoint(x: sign * (58 - 48 * arm), y: -20 - 89 * arm)
            let glove = CGPoint(x: lift.x + (gx - lift.x) * contact, y: lift.y + (gy - lift.y) * contact)
            let elbow = CGPoint(
                x: (shoulder.x + glove.x) * 0.5 + sign * 6, y: (shoulder.y + glove.y) * 0.5 + 10 * (1 - push))
            if centerSave && push > 0.30 {
                catches.append((shoulder, elbow, glove))
                continue
            }
            line(&body, [shoulder, elbow, glove], dark, 15)
            line(&body, [shoulder, elbow, glove], shirt, 12)
            line(&body, [glove, CGPoint(x: glove.x + sign * 3, y: glove.y - 4)], .white, 17)
        }
        let torso = Path(roundedRect: CGRect(x: -23, y: -54, width: 46, height: 60), cornerRadius: 10)
        body.fill(torso, with: .color(shirt))
        body.stroke(torso, with: .color(dark.opacity(0.6)), lineWidth: 1.8)
        line(&body, [CGPoint(x: -15, y: 2), CGPoint(x: 15, y: 2)], dark, 15)
        body.draw(
            Text(String(keeperNumber)).font(.system(size: 26, weight: .black, design: .rounded)).foregroundColor(.white),
            at: CGPoint(x: 0, y: -26))
        body.fill(Path(ellipseIn: CGRect(x: -15, y: -87, width: 30, height: 35)), with: .color(skin))
        body.fill(Path(roundedRect: CGRect(x: -16, y: -89, width: 32, height: 13), cornerRadius: 6), with: .color(dark))
        for dx: CGFloat in [-6, 6] {
            body.fill(Path(ellipseIn: CGRect(x: dx - 1.7, y: -71, width: 3.4, height: 4.7)), with: .color(dark))
        }
        for (shoulder, elbow, glove) in catches {
            line(&body, [shoulder, elbow, glove], dark, 15)
            line(&body, [shoulder, elbow, glove], shirt, 12)
            line(&body, [glove, CGPoint(x: glove.x, y: glove.y - 4)], .white, 17)
        }
    }

    private func kicker(_ ctx: inout GraphicsContext, _ cam: Camera) {
        let run = ease(time / 0.465)
        let follow = ease((time - 0.465) / 0.18)
        let joy = goal ? ease(after / 0.62) : 0
        let jump = goal && !reduceMotion ? 0.23 * sin(.pi * clamp((after - 0.59) / 0.41)) : 0
        let z: CGFloat = 14.85 - 3.78 * run - 0.79 * follow
        // With a fixed accessibility camera, leave the near post fully visible too.
        let clearance: CGFloat = reduceMotion ? 1.70 : 0.57
        let x = -foot * (1.47 - 1.12 * run + clearance * follow)
        let scale = cam.scale(x, z) / 100
        let at = cam.p(x, 0, z)
        let stride = sin(run * .pi * 6) * (1 - ease((time - 0.36) / 0.068))
        // Work in the same centimetre space as the player. Project the
        // stationary ball and planted boot through the current camera first,
        // so the ankle targets don't slide during the dolly or change of foot.
        func local(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x - at.x) * foot / scale, y: (p.y - at.y) / scale)
        }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
        }
        let plant = local(cam.p(-0.54 * foot, 0.052, 11.06))
        let anchor = ease((time - 0.368) / 0.050) * (1 - ease((time - 0.482) / 0.076))
        let spot = local(cam.p(0, 0.115, 11))
        // The outside of the round toe is tangent to the lower near quadrant.
        // Add both radii including the ball's half-outline, not its diameter.
        let toeRadius: CGFloat = 5.15
        let radius = cam.scale(0, 11) * 0.125 * 1.065 / scale + toeRadius
        let touch = CGPoint(x: spot.x - 0.945 * radius, y: spot.y + 0.32707 * radius)
        let cock = ease((time - 0.355) / 0.058)
        let wind = clamp((time - 0.413) / 0.027)
        let swing = wind * wind
        let recovery = ease((time - 0.492) / 0.087)
        let release = clamp((time - 0.44) / 0.077)
        let lift = release * (2 - release)
        let strike = ease((time - 0.363) / 0.057) * (1 - ease((time - 0.473) / 0.075))
        var body = ctx
        body.translateBy(x: at.x, y: at.y)
        body.scaleBy(x: scale * foot, y: scale)
        body.fill(Path(ellipseIn: CGRect(x: -40, y: -7, width: 80, height: 14)), with: .color(.black.opacity(0.25)))
        body.translateBy(x: 0, y: -jump * 100 - abs(stride) * 3)
        let skin = Color(hex: index.isMultiple(of: 3) ? "#DA9769" : "#A26443")
        let dark = Color(hex: "#122337")
        for side: CGFloat in [-1, 1] {
            let kicking = side > 0
            let hip = CGPoint(x: side * 10, y: -78)
            let running = CGPoint(x: side * 19, y: -6 - max(0, side * stride) * 24)
            let toe: CGPoint
            if kicking {
                let back = lerp(running, CGPoint(x: 9, y: -34), cock)
                let through = lerp(touch, CGPoint(x: 25, y: -39), lift)
                toe = lerp(lerp(back, through, swing), running, recovery)
            } else {
                // Heel pivots into the follow-through after weight transfer.
                let support = lerp(running, plant, anchor)
                toe = CGPoint(x: min(-13, support.x), y: support.y)
            }
            let pointDown = kicking ? cock * (1 - swing) : 0
            let ankle = CGPoint(x: toe.x - side * (7 - 3 * pointDown), y: toe.y - 2 + 6 * pointDown)
            // Flex the knee laterally as the heel comes up, keeping the
            // striking shin outside the silhouette of the resting ball.
            let bend = kicking ? -2 * cock * (1 - swing) - lift * (1 - recovery) * 4 : 1 * anchor
            let knee = CGPoint(x: (hip.x + ankle.x) / 2 - bend,
                               y: -43 - abs(toe.y + 6) * 0.38)
            line(&body, [hip, knee], skin, 15)
            line(&body, [knee, ankle], kit.socks, 11)
            line(&body, [lerp(knee, ankle, 0.11), lerp(knee, ankle, 0.17)], kit.primary, 11.4)
            let heel = CGPoint(x: ankle.x - side * 1.8, y: ankle.y + 2)
            line(&body, [heel, toe], dark, 2 * toeRadius)
            let sole = Color(hex: "#FFAB42")
            line(&body, [CGPoint(x: heel.x, y: heel.y + 3.7),
                         CGPoint(x: toe.x, y: toe.y + 3.7)], sole, 1.7)
            for axis in [CGFloat(0.08), 0.84] {
                let stud = lerp(heel, toe, axis)
                line(&body, [CGPoint(x: stud.x, y: stud.y + 4),
                             CGPoint(x: stud.x, y: stud.y + 5)], sole, 1.65)
            }
            line(&body, [hip, lerp(hip, knee, 0.41)], kit.shorts, 21)
            let shoulder = CGPoint(x: side * 20, y: -128)
            let open = max(joy, strike * (side < 0 ? 0.83 : 0.27))
            let elbow = CGPoint(x: side * (34 + open * 13), y: -106 - joy * 41 - strike * 9)
            let hand = CGPoint(
                x: side * (35 + open * 36), y: -85 - side * stride * 17 - joy * 88 - strike * (side < 0 ? 49 : 32))
            line(&body, [shoulder, elbow], skin, 11)
            line(&body, [elbow, hand], skin, 9)
            body.fill(Path(ellipseIn: CGRect(x: hand.x - 5.7, y: hand.y - 6.5, width: 11.4, height: 13)), with: .color(skin))
            line(
                &body, [shoulder, CGPoint(x: (shoulder.x + elbow.x) * 0.5, y: (shoulder.y + elbow.y) * 0.5)],
                kit.sleeveColor, 19)
        }
        body.fill(Path(roundedRect: CGRect(x: -23, y: -90, width: 46, height: 23), cornerRadius: 7), with: .color(kit.shorts))
        body.translateBy(x: 0, y: -83)
        body.rotate(by: .radians(-0.15 * strike + 0.043 * stride))
        let rect = CGRect(x: -26, y: -56, width: 52, height: 58)
        var shirt = Path()
        shirt.move(to: CGPoint(x: -7, y: -56))
        shirt.addQuadCurve(to: CGPoint(x: -24, y: -45), control: CGPoint(x: -25, y: -55))
        shirt.addQuadCurve(to: CGPoint(x: -20, y: -7), control: CGPoint(x: -19, y: -14))
        shirt.addQuadCurve(to: CGPoint(x: -17, y: 2), control: CGPoint(x: -23, y: 2))
        shirt.addQuadCurve(to: CGPoint(x: 17, y: 2), control: CGPoint(x: 2, y: 5))
        shirt.addQuadCurve(to: CGPoint(x: 20, y: -7), control: CGPoint(x: 23, y: 2))
        shirt.addQuadCurve(to: CGPoint(x: 24, y: -45), control: CGPoint(x: 19, y: -14))
        shirt.addQuadCurve(to: CGPoint(x: 7, y: -56), control: CGPoint(x: 25, y: -55))
        shirt.closeSubpath()
        body.fill(shirt, with: .color(kit.primary))
        var clipped = body
        clipped.clip(to: shirt)
        kit.drawPattern(in: &clipped, rect: rect)
        clipped.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0.16), .clear, .black.opacity(0.20)]),
                startPoint: CGPoint(x: -26, y: 0), endPoint: CGPoint(x: 26, y: 0)))
        body.stroke(shirt, with: .color(.black.opacity(0.32)), lineWidth: 1.2)
        body.scaleBy(x: foot, y: 1)
        let number = kit.number(for: Self.slot(index))
        body.draw(
            Text("\(number)").font(.system(size: 28, weight: .black, design: .rounded)).foregroundColor(kit.ink),
            at: CGPoint(x: 0, y: -24))
        body.fill(Path(roundedRect: CGRect(x: -9, y: -64, width: 18, height: 12), cornerRadius: 5), with: .color(skin))
        body.fill(Path(ellipseIn: CGRect(x: -17, y: -92, width: 34, height: 35)), with: .color(skin))
        body.fill(
            Path(roundedRect: CGRect(x: -17, y: -93, width: 34, height: 28), cornerRadius: 10), with: .color(dark))
        body.fill(
            Path(roundedRect: CGRect(x: -13, y: -91, width: 23, height: 6), cornerRadius: 3),
            with: .color(.white.opacity(0.10)))
    }

    private func celebration(_ ctx: inout GraphicsContext, _ cam: Camera) {
        let t = clamp((after - 0.58) / 0.42)
        let h = cam.size.height
        let colors = [kit.primary, kit.secondary, .white, Color(hex: "#FFCF3F")]
        for i in 0..<54 {
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            let speed = CGFloat((i * 31) % 23) / 23
            let x = h * ((0.25 + 0.28 * speed) * t - 0.04)
            let y = h * (0.72 - t * (1.14 + CGFloat((i * 13) % 29) / 35) + 1.38 * t * t)
            var confetti = ctx
            confetti.translateBy(x: side > 0 ? x : cam.size.width - x, y: y)
            confetti.rotate(by: .radians(CGFloat(i) + 7 * t))
            confetti.opacity = min(1, (1 - t) * 4)
            confetti.fill(
                Path(CGRect(x: -0.004 * h, y: -0.009 * h, width: 0.008 * h, height: 0.018 * h)),
                with: .color(colors[i % 4]))
        }
    }

    private func football(_ ctx: inout GraphicsContext, _ cam: Camera, _ b: Position, _ r: CGFloat) {
        let at = cam.project(b)
        if !reduceMotion && time > 0.44 && time < impact {
            for i in 1...6 {
                let previous = cam.project(ball(at: max(0.44, time - CGFloat(i) * 0.004)))
                let next = cam.project(ball(at: max(0.44, time - CGFloat(i - 1) * 0.004)))
                line(&ctx, [previous, next], .white.opacity(Double(7 - i) * 0.077), r * CGFloat(7 - i) / 7)
            }
        }
        var ball = ctx
        ball.translateBy(x: at.x, y: at.y)
        // Rotation starts with displacement, never during the wind-up.
        let travel = max(0, 11 - b.z)
        ball.rotate(by: .radians(foot * (travel * 1.13 + after * 2.3)))
        let circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        ball.fill(circle, with: .color(.white))
        ball.stroke(circle, with: .color(Color(hex: "#132639")), lineWidth: r * 0.13)
        var panel = ball.resolve(Image(systemName: "soccerball"))
        panel.shading = .color(Color(hex: "#131F2C"))
        ball.draw(panel, in: CGRect(x: -r * 0.94, y: -r * 0.94, width: r * 1.88, height: r * 1.88))
    }
}



private struct BallTrail: Shape {
    let from: CGPoint
    let to: CGPoint
    let isShot: Bool
    let isCross: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let start = CGPoint(x: from.x * rect.width, y: from.y * rect.height)
        let end = CGPoint(x: to.x * rect.width, y: to.y * rect.height)
        let control: CGPoint
        if isCross {
            control = CGPoint(
                x: start.x >= end.x ? min(rect.width * 0.96, max(start.x, end.x) + 34) : max(rect.width * 0.04, min(start.x, end.x) - 34),
                y: (start.y + end.y) / 2
            )
        } else {
            control = CGPoint(x: (start.x + end.x) / 2, y: min(start.y, end.y) - (isShot ? 34 : 16))
        }
        path.move(to: start)
        path.addQuadCurve(to: end, control: control)
        return path
    }
}

private struct FootballView: View {
    let isShot: Bool
    let spin: Double

    var body: some View {
        Circle()
            .fill(Color.white)
            .frame(width: isShot ? 22 : 18, height: isShot ? 22 : 18)
            .overlay(
                Image(systemName: "soccerball")
                    .font(.system(size: isShot ? 16 : 13, weight: .black))
                    .foregroundColor(Color.black.opacity(0.72))
                    .rotationEffect(.degrees(spin * 1440))
            )
            .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 2))
            .shadow(color: Color.black.opacity(0.25), radius: 5, x: 0, y: 3)
    }
}


private struct JerseyStyle {
    let primaryHex: String
    let secondaryHex: String

    var primary: Color { Color(hex: primaryHex) }
    var secondary: Color { Color(hex: secondaryHex) }
    var border: Color { luminance(primaryHex) > 0.72 ? Color(hex: secondaryHex) : Color.white }
    var text: Color { luminance(primaryHex) > 0.62 ? Color(hex: "#1C2833") : .white }
    var textShadow: Color { luminance(primaryHex) > 0.62 ? .white.opacity(0.5) : .black.opacity(0.45) }
}

private struct RGB {
    let r: Double
    let g: Double
    let b: Double

    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        if cleaned.count == 3 {
            r = Double((int >> 8) * 17) / 255
            g = Double((int >> 4 & 0xF) * 17) / 255
            b = Double((int & 0xF) * 17) / 255
        } else {
            r = Double(int >> 16 & 0xFF) / 255
            g = Double(int >> 8 & 0xFF) / 255
            b = Double(int & 0xFF) / 255
        }
    }
}

private func luminance(_ hex: String) -> Double {
    let rgb = RGB(hex: hex)
    return 0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b
}


extension Team {
    var matchQualityScore: Double {
        TeamQuality.score(for: self)
    }
}

private enum TeamQuality {
    static func score(for team: Team) -> Double {
        teamScores[normalizedId(team.id)] ?? teamScores[team.short.lowercased()] ?? 72
    }

    private static func normalizedId(_ id: String) -> String {
        if id.hasPrefix("sel_") {
            return String(id.dropFirst(4))
        }
        return id
    }

    /// Offline quality tiers for the World Cup simulator. They are FIFA-ranking inspired,
    /// but intentionally local so match simulation keeps working without network access.
    private static let teamScores: [String: Double] = [
        "argentina": 96,
        "france": 95,
        "spain": 94,
        "brazil": 93,
        "portugal": 93,
        "england": 92,
        "germany": 90,
        "netherlands": 90,
        "belgium": 86,
        "croatia": 86,
        "uruguay": 86,
        "morocco": 84,
        "colombia": 84,
        "japan": 82,
        "switzerland": 82,
        "austria": 82,
        "senegal": 81,
        "mexico": 80,
        "turkiye": 80,
        "sweden": 80,
        "usa": 78,
        "ecuador": 78,
        "norway": 78,
        "south_korea": 76,
        "paraguay": 76,
        "algeria": 76,
        "czechia": 75,
        "ivory_coast": 75,
        "egypt": 75,
        "iran": 75,
        "scotland": 74,
        "ghana": 74,
        "canada": 73,
        "australia": 73,
        "tunisia": 70,
        "saudi_arabia": 70,
        "bosnia": 69,
        "dr_congo": 68,
        "south_africa": 67,
        "qatar": 66,
        "cape_verde": 66,
        "uzbekistan": 65,
        "jordan": 63,
        "iraq": 62,
        "panama": 62,
        "new_zealand": 58,
        "curacao": 55,
        "haiti": 54,
        "italy": 86
    ]
}

enum MatchSimulationFactory {
    static func makeResult(home: Team, away: Team) -> MatchSimulationResult {
        var rng = SystemRandomNumberGenerator()
        return makeResult(home: home, away: away, rng: &rng)
    }

    static func makeResult<R: RandomNumberGenerator>(home: Team, away: Team, rng: inout R) -> MatchSimulationResult {
        let profile = MatchupProfile(homeScore: home.matchQualityScore, awayScore: away.matchQualityScore)
        let outcome = pickOutcome(profile: profile, rng: &rng)
        let score = makeScore(outcome: outcome, profile: profile, rng: &rng)
        let homeGoals = score.0
        let awayGoals = score.1
        let decidedByPenalties = homeGoals == awayGoals
        let winner: Team
        if homeGoals > awayGoals {
            winner = home
        } else if awayGoals > homeGoals {
            winner = away
        } else {
            winner = Double.random(in: 0..<1, using: &rng) < profile.homePenaltyProbability ? home : away
        }

        var events: [MatchGoalEvent] = []
        let totalGoals = homeGoals + awayGoals
        if totalGoals > 0 {
            let minutes = uniqueGoalMinutes(count: totalGoals, rng: &rng)
            var sides: [MatchSide] = Array(repeating: .home, count: homeGoals) + Array(repeating: .away, count: awayGoals)
            sides.shuffle(using: &rng)
            events = zip(minutes, sides).map { MatchGoalEvent(minute: $0.0, side: $0.1) }.sorted { $0.minute < $1.minute }
        }
        let chances = makeChances(goalEvents: events, homeChanceProbability: profile.homeChanceProbability, rng: &rng)

        return MatchSimulationResult(
            homeGoals: homeGoals,
            awayGoals: awayGoals,
            winner: winner,
            decidedByPenalties: decidedByPenalties,
            goalEvents: events,
            chanceEvents: chances
        )
    }

    private static func pickOutcome<R: RandomNumberGenerator>(profile: MatchupProfile, rng: inout R) -> MatchOutcome {
        let roll = Double.random(in: 0..<1, using: &rng)
        if roll < profile.homeWinProbability { return .homeWin }
        if roll < profile.homeWinProbability + profile.drawProbability { return .draw }
        return .awayWin
    }

    private static func makeScore<R: RandomNumberGenerator>(
        outcome: MatchOutcome,
        profile: MatchupProfile,
        rng: inout R
    ) -> (Int, Int) {
        switch outcome {
        case .homeWin:
            return winningScore(winnerEdge: profile.homeScore - profile.awayScore, rng: &rng)
        case .awayWin:
            let score = winningScore(winnerEdge: profile.awayScore - profile.homeScore, rng: &rng)
            return (score.1, score.0)
        case .draw:
            let goals = drawGoals(rng: &rng)
            return (goals, goals)
        }
    }

    private static func winningScore<R: RandomNumberGenerator>(winnerEdge: Double, rng: inout R) -> (Int, Int) {
        let close = [(1, 0), (2, 1), (3, 2)]
        let controlled = [(2, 0), (3, 1), (3, 0)]
        let rare = [(4, 0), (4, 1), (5, 2)]
        let roll = Int.random(in: 0..<100, using: &rng)

        if winnerEdge < -10 {
            if roll < 86 { return random(close, rng: &rng) }
            if roll < 99 { return random(controlled, rng: &rng) }
            return random(rare, rng: &rng)
        }
        if winnerEdge > 24 {
            if roll < 42 { return random(close, rng: &rng) }
            if roll < 90 { return random(controlled, rng: &rng) }
            return random(rare, rng: &rng)
        }
        if winnerEdge > 10 {
            if roll < 58 { return random(close, rng: &rng) }
            if roll < 95 { return random(controlled, rng: &rng) }
            return random(rare, rng: &rng)
        }
        if roll < 72 { return random(close, rng: &rng) }
        if roll < 97 { return random(controlled, rng: &rng) }
        return random(rare, rng: &rng)
    }

    private static func drawGoals<R: RandomNumberGenerator>(rng: inout R) -> Int {
        let roll = Int.random(in: 0..<100, using: &rng)
        if roll < 22 { return 0 }
        if roll < 88 { return 1 }
        return 2
    }

    private static func random<R: RandomNumberGenerator>(_ scores: [(Int, Int)], rng: inout R) -> (Int, Int) {
        scores.randomElement(using: &rng) ?? (1, 0)
    }

    private static func uniqueGoalMinutes<R: RandomNumberGenerator>(count: Int, rng: inout R) -> [Int] {
        guard count > 0 else { return [] }
        var minutes: Set<Int> = []
        while minutes.count < count {
            minutes.insert(Int.random(in: 8...86, using: &rng))
        }
        return Array(minutes).sorted()
    }

    private static func makeChances<R: RandomNumberGenerator>(
        goalEvents: [MatchGoalEvent],
        homeChanceProbability: Double,
        rng: inout R
    ) -> [MatchChanceEvent] {
        var chances = goalEvents.map {
            MatchChanceEvent(minute: $0.minute, side: $0.side, outcome: .goal)
        }
        let extraCount = Int.random(in: 4...6, using: &rng)
        var used = Set(goalEvents.map(\.minute))
        var attempts = 0
        while chances.count < goalEvents.count + extraCount && attempts < 160 {
            attempts += 1
            let minute = Int.random(in: 6...88, using: &rng)
            guard !used.contains(where: { abs($0 - minute) < 5 }) else { continue }
            used.insert(minute)
            let side: MatchSide = Double.random(in: 0..<1, using: &rng) < homeChanceProbability ? .home : .away
            let outcome: MatchChanceOutcome = Int.random(in: 0..<100, using: &rng) < 68 ? .save : .wide
            chances.append(MatchChanceEvent(minute: minute, side: side, outcome: outcome))
        }
        return chances.sorted { $0.minute < $1.minute }
    }
}

private struct MatchupProfile {
    let homeScore: Double
    let awayScore: Double

    var drawProbability: Double {
        let gap = min(abs(homeScore - awayScore), 40)
        return clamp(0.27 - (gap / 40 * 0.12), min: 0.13, max: 0.27)
    }

    var homeWinProbability: Double {
        (1 - drawProbability) * homeNonDrawShare
    }

    var homePenaltyProbability: Double {
        clamp(0.5 + ((homeScore - awayScore) / 100), min: 0.38, max: 0.62)
    }

    var homeChanceProbability: Double {
        clamp(0.5 + ((homeScore - awayScore) / 120), min: 0.32, max: 0.68)
    }

    private var homeNonDrawShare: Double {
        clamp(1 / (1 + exp(-(homeScore - awayScore) / 12)), min: 0.18, max: 0.82)
    }

    private func clamp(_ value: Double, min minValue: Double, max maxValue: Double) -> Double {
        Swift.max(minValue, Swift.min(maxValue, value))
    }
}

private enum MatchOutcome {
    case homeWin
    case awayWin
    case draw
}

enum MatchSide: Equatable, Hashable {
    case home, away
}

private enum TournamentPlayMode: String {
    case manual
    case simulated

    var title: String {
        switch self {
        case .manual: return "Manual"
        case .simulated: return "Partidos"
        }
    }

    var icon: String {
        switch self {
        case .manual: return "hand.tap.fill"
        case .simulated: return "play.circle.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .manual: return "TOCÁ UN ESCUDO PARA HACERLO AVANZAR"
        case .simulated: return "TOCÁ UN PARTIDO PARA JUGARLO"
        }
    }
}

struct TournamentSeedPlan {
    let openingSlots: [Team?]
    let usesRoundOf32: Bool

    var seededTeamIds: [String] {
        openingSlots.compactMap { $0?.id }
    }

    init(teams: [Team]) {
        let supportedTeams = Array(teams.prefix(32))
        usesRoundOf32 = supportedTeams.count > 16

        if usesRoundOf32 {
            let midpoint = min(15, supportedTeams.count)
            let leftTeams = Array(supportedTeams.prefix(midpoint))
            let rightTeams = Array(supportedTeams.dropFirst(midpoint))
            openingSlots = Self.sideSlots(for: leftTeams) + Self.sideSlots(for: rightTeams)
        } else {
            openingSlots = supportedTeams.map(Optional.some)
                + Array(repeating: nil, count: max(0, 16 - supportedTeams.count))
        }
    }

    private static func sideSlots(for teams: [Team]) -> [Team?] {
        var slots = teams.map(Optional.some)
        if slots.count < 16 {
            slots.insert(nil, at: min(1, slots.count))
        }
        while slots.count < 16 { slots.append(nil) }
        return Array(slots.prefix(16))
    }
}

private enum TournamentRound: String {
    case roundOf32, roundOf32Right, roundOf16, roundOf16Right, quarterFinals, quarterFinalsRight, semiFinals, semiFinalsRight, final
}

private struct TournamentMatch: Equatable {
    var home: Team?
    var away: Team?

    var winner: Team?
    var result: MatchSimulationResult?

    var isPlayable: Bool {
        home != nil && away != nil
    }
}

private struct MatchSimulationContext: Identifiable {
    let id = UUID()
    let round: TournamentRound
    let matchIndex: Int
    let match: TournamentMatch
}

struct MatchSimulationResult: Equatable {
    let homeGoals: Int
    let awayGoals: Int
    let winner: Team
    let decidedByPenalties: Bool
    let goalEvents: [MatchGoalEvent]
    let chanceEvents: [MatchChanceEvent]
}

struct MatchGoalEvent: Equatable, Identifiable {
    let minute: Int
    let side: MatchSide

    var id: String {
        "goal-\(minute)-\(side == .home ? "home" : "away")"
    }
}

struct MatchChanceEvent: Equatable, Identifiable {
    let minute: Int
    let side: MatchSide
    let outcome: MatchChanceOutcome

    var id: String {
        "chance-\(minute)-\(side == .home ? "home" : "away")-\(outcome.idComponent)"
    }
}

enum MatchChanceOutcome: Equatable {
    case goal
    case save
    case wide

    fileprivate var idComponent: String {
        switch self {
        case .goal: return "goal"
        case .save: return "save"
        case .wide: return "wide"
        }
    }
}

private struct TournamentBracket: Equatable {
    var roundOf32: [TournamentMatch]
    var roundOf32Right: [TournamentMatch]
    var roundOf16: [TournamentMatch]
    var roundOf16Right: [TournamentMatch]
    var quarterFinals: [TournamentMatch]
    var quarterFinalsRight: [TournamentMatch]
    var semiFinals: [TournamentMatch]
    var semiFinalsRight: [TournamentMatch]
    var final: TournamentMatch
    var champion: Team?

    var usesRoundOf32: Bool {
        !roundOf32.isEmpty || !roundOf32Right.isEmpty
    }

    static let empty = TournamentBracket(
        roundOf32: [],
        roundOf32Right: [],
        roundOf16: Array(repeating: TournamentMatch(), count: 4),
        roundOf16Right: Array(repeating: TournamentMatch(), count: 4),
        quarterFinals: Array(repeating: TournamentMatch(), count: 2),
        quarterFinalsRight: Array(repeating: TournamentMatch(), count: 2),
        semiFinals: Array(repeating: TournamentMatch(), count: 1),
        semiFinalsRight: Array(repeating: TournamentMatch(), count: 1),
        final: TournamentMatch(),
        champion: nil
    )

    init(seedTeams teams: [Team]) {
        let plan = TournamentSeedPlan(teams: teams)
        let slots = plan.openingSlots

        if plan.usesRoundOf32 {
            roundOf32 = Self.matches(from: Array(slots.prefix(16)))
            roundOf32Right = Self.matches(from: Array(slots.dropFirst(16).prefix(16)))
            roundOf16 = Array(repeating: TournamentMatch(), count: 4)
            roundOf16Right = Array(repeating: TournamentMatch(), count: 4)
        } else {
            roundOf32 = []
            roundOf32Right = []
            roundOf16 = Self.matches(from: Array(slots.prefix(8)))
            roundOf16Right = Self.matches(from: Array(slots.dropFirst(8).prefix(8)))
        }
        quarterFinals = Array(repeating: TournamentMatch(), count: 2)
        quarterFinalsRight = Array(repeating: TournamentMatch(), count: 2)
        semiFinals = Array(repeating: TournamentMatch(), count: 1)
        semiFinalsRight = Array(repeating: TournamentMatch(), count: 1)
        final = TournamentMatch()
        champion = nil

        autoAdvanceByes()
    }

    private init(
        roundOf32: [TournamentMatch],
        roundOf32Right: [TournamentMatch],
        roundOf16: [TournamentMatch],
        roundOf16Right: [TournamentMatch],
        quarterFinals: [TournamentMatch],
        quarterFinalsRight: [TournamentMatch],
        semiFinals: [TournamentMatch],
        semiFinalsRight: [TournamentMatch],
        final: TournamentMatch,
        champion: Team?
    ) {
        self.roundOf32 = roundOf32
        self.roundOf32Right = roundOf32Right
        self.roundOf16 = roundOf16
        self.roundOf16Right = roundOf16Right
        self.quarterFinals = quarterFinals
        self.quarterFinalsRight = quarterFinalsRight
        self.semiFinals = semiFinals
        self.semiFinalsRight = semiFinalsRight
        self.final = final
        self.champion = champion
    }

    private static func matches(from slots: [Team?]) -> [TournamentMatch] {
        stride(from: 0, to: slots.count, by: 2).map {
            TournamentMatch(home: slots[$0], away: slots[$0 + 1])
        }
    }

    mutating func advance(round: TournamentRound, matchIndex: Int, slot: MatchSide) {
        switch round {
        case .roundOf32:
            guard let winner = selectedTeam(in: roundOf32[matchIndex], slot: slot) else { return }
            roundOf32[matchIndex].winner = winner
            roundOf32[matchIndex].result = nil
            setRoundOf16Winner(winner, sourceIndex: matchIndex, rightSide: false)
        case .roundOf32Right:
            guard let winner = selectedTeam(in: roundOf32Right[matchIndex], slot: slot) else { return }
            roundOf32Right[matchIndex].winner = winner
            roundOf32Right[matchIndex].result = nil
            setRoundOf16Winner(winner, sourceIndex: matchIndex, rightSide: true)
        case .roundOf16:
            guard let winner = selectedTeam(in: roundOf16[matchIndex], slot: slot) else { return }
            roundOf16[matchIndex].winner = winner
            roundOf16[matchIndex].result = nil
            setQuarterWinner(winner, sourceIndex: matchIndex, rightSide: false)
        case .roundOf16Right:
            guard let winner = selectedTeam(in: roundOf16Right[matchIndex], slot: slot) else { return }
            roundOf16Right[matchIndex].winner = winner
            roundOf16Right[matchIndex].result = nil
            setQuarterWinner(winner, sourceIndex: matchIndex, rightSide: true)
        case .quarterFinals:
            guard let winner = selectedTeam(in: quarterFinals[matchIndex], slot: slot) else { return }
            quarterFinals[matchIndex].winner = winner
            quarterFinals[matchIndex].result = nil
            setSemiWinner(winner, sourceIndex: matchIndex, rightSide: false)
        case .quarterFinalsRight:
            guard let winner = selectedTeam(in: quarterFinalsRight[matchIndex], slot: slot) else { return }
            quarterFinalsRight[matchIndex].winner = winner
            quarterFinalsRight[matchIndex].result = nil
            setSemiWinner(winner, sourceIndex: matchIndex, rightSide: true)
        case .semiFinals:
            guard let winner = selectedTeam(in: semiFinals[matchIndex], slot: slot) else { return }
            semiFinals[matchIndex].winner = winner
            semiFinals[matchIndex].result = nil
            final.home = winner
            final.winner = nil
            final.result = nil
            champion = nil
        case .semiFinalsRight:
            guard let winner = selectedTeam(in: semiFinalsRight[matchIndex], slot: slot) else { return }
            semiFinalsRight[matchIndex].winner = winner
            semiFinalsRight[matchIndex].result = nil
            final.away = winner
            final.winner = nil
            final.result = nil
            champion = nil
        case .final:
            guard let winner = selectedTeam(in: final, slot: slot) else { return }
            final.winner = winner
            final.result = nil
            champion = winner
        }
    }

    mutating func applySimulation(context: MatchSimulationContext, result: MatchSimulationResult) {
        switch context.round {
        case .roundOf32:
            guard roundOf32.indices.contains(context.matchIndex) else { return }
            roundOf32[context.matchIndex].winner = result.winner
            roundOf32[context.matchIndex].result = result
            setRoundOf16Winner(result.winner, sourceIndex: context.matchIndex, rightSide: false)
        case .roundOf32Right:
            guard roundOf32Right.indices.contains(context.matchIndex) else { return }
            roundOf32Right[context.matchIndex].winner = result.winner
            roundOf32Right[context.matchIndex].result = result
            setRoundOf16Winner(result.winner, sourceIndex: context.matchIndex, rightSide: true)
        case .roundOf16:
            guard roundOf16.indices.contains(context.matchIndex) else { return }
            roundOf16[context.matchIndex].winner = result.winner
            roundOf16[context.matchIndex].result = result
            setQuarterWinner(result.winner, sourceIndex: context.matchIndex, rightSide: false)
        case .roundOf16Right:
            guard roundOf16Right.indices.contains(context.matchIndex) else { return }
            roundOf16Right[context.matchIndex].winner = result.winner
            roundOf16Right[context.matchIndex].result = result
            setQuarterWinner(result.winner, sourceIndex: context.matchIndex, rightSide: true)
        case .quarterFinals:
            guard quarterFinals.indices.contains(context.matchIndex) else { return }
            quarterFinals[context.matchIndex].winner = result.winner
            quarterFinals[context.matchIndex].result = result
            setSemiWinner(result.winner, sourceIndex: context.matchIndex, rightSide: false)
        case .quarterFinalsRight:
            guard quarterFinalsRight.indices.contains(context.matchIndex) else { return }
            quarterFinalsRight[context.matchIndex].winner = result.winner
            quarterFinalsRight[context.matchIndex].result = result
            setSemiWinner(result.winner, sourceIndex: context.matchIndex, rightSide: true)
        case .semiFinals:
            guard semiFinals.indices.contains(context.matchIndex) else { return }
            semiFinals[context.matchIndex].winner = result.winner
            semiFinals[context.matchIndex].result = result
            final.home = result.winner
            final.winner = nil
            final.result = nil
            champion = nil
        case .semiFinalsRight:
            guard semiFinalsRight.indices.contains(context.matchIndex) else { return }
            semiFinalsRight[context.matchIndex].winner = result.winner
            semiFinalsRight[context.matchIndex].result = result
            final.away = result.winner
            final.winner = nil
            final.result = nil
            champion = nil
        case .final:
            final.winner = result.winner
            final.result = result
            champion = result.winner
        }
    }

    func isRecommended(round: TournamentRound, matchIndex: Int) -> Bool {
        guard let first = firstPlayableMatchWithoutResult() else { return false }
        return first.round == round && first.matchIndex == matchIndex
    }

    private func firstPlayableMatchWithoutResult() -> (round: TournamentRound, matchIndex: Int)? {
        let groups: [(TournamentRound, [TournamentMatch])] = [
            (.roundOf32, roundOf32),
            (.roundOf32Right, roundOf32Right),
            (.roundOf16, roundOf16),
            (.roundOf16Right, roundOf16Right),
            (.quarterFinals, quarterFinals),
            (.quarterFinalsRight, quarterFinalsRight),
            (.semiFinals, semiFinals),
            (.semiFinalsRight, semiFinalsRight),
            (.final, [final])
        ]
        for group in groups {
            if let index = group.1.firstIndex(where: { $0.isPlayable && $0.result == nil }) {
                return (group.0, index)
            }
        }
        return nil
    }

    private mutating func setRoundOf16Winner(_ winner: Team, sourceIndex: Int, rightSide: Bool) {
        let targetIndex = sourceIndex / 2
        let isHome = sourceIndex % 2 == 0
        if rightSide {
            if isHome { roundOf16Right[targetIndex].home = winner } else { roundOf16Right[targetIndex].away = winner }
            roundOf16Right[targetIndex].winner = nil
            roundOf16Right[targetIndex].result = nil
        } else {
            if isHome { roundOf16[targetIndex].home = winner } else { roundOf16[targetIndex].away = winner }
            roundOf16[targetIndex].winner = nil
            roundOf16[targetIndex].result = nil
        }
        clearFromRoundOf32Change(rightSide: rightSide)
    }

    private mutating func setQuarterWinner(_ winner: Team, sourceIndex: Int, rightSide: Bool) {
        let targetIndex = sourceIndex / 2
        let isHome = sourceIndex % 2 == 0
        if rightSide {
            if isHome { quarterFinalsRight[targetIndex].home = winner } else { quarterFinalsRight[targetIndex].away = winner }
            quarterFinalsRight[targetIndex].winner = nil
            quarterFinalsRight[targetIndex].result = nil
        } else {
            if isHome { quarterFinals[targetIndex].home = winner } else { quarterFinals[targetIndex].away = winner }
            quarterFinals[targetIndex].winner = nil
            quarterFinals[targetIndex].result = nil
        }
        clearFromQuarterChange(rightSide: rightSide)
    }

    private mutating func setSemiWinner(_ winner: Team, sourceIndex: Int, rightSide: Bool) {
        let isHome = sourceIndex == 0
        if rightSide {
            if isHome { semiFinalsRight[0].home = winner } else { semiFinalsRight[0].away = winner }
            semiFinalsRight[0].winner = nil
            semiFinalsRight[0].result = nil
            final.away = nil
        } else {
            if isHome { semiFinals[0].home = winner } else { semiFinals[0].away = winner }
            semiFinals[0].winner = nil
            semiFinals[0].result = nil
            final.home = nil
        }
        final = TournamentMatch(home: final.home, away: final.away, winner: nil)
        champion = nil
    }

    private mutating func clearFromQuarterChange(rightSide: Bool) {
        if rightSide {
            semiFinalsRight = Array(repeating: TournamentMatch(), count: 1)
            final.away = nil
        } else {
            semiFinals = Array(repeating: TournamentMatch(), count: 1)
            final.home = nil
        }
        final.winner = nil
        final.result = nil
        champion = nil
    }

    private mutating func clearFromRoundOf32Change(rightSide: Bool) {
        if rightSide {
            quarterFinalsRight = Array(repeating: TournamentMatch(), count: 2)
            semiFinalsRight = Array(repeating: TournamentMatch(), count: 1)
            final.away = nil
        } else {
            quarterFinals = Array(repeating: TournamentMatch(), count: 2)
            semiFinals = Array(repeating: TournamentMatch(), count: 1)
            final.home = nil
        }
        final.winner = nil
        final.result = nil
        champion = nil
    }

    private func selectedTeam(in match: TournamentMatch, slot: MatchSide) -> Team? {
        switch slot {
        case .home: return match.home
        case .away: return match.away
        }
    }

    private mutating func autoAdvanceByes() {
        if usesRoundOf32 {
            autoAdvanceByes(in: roundOf32, round: .roundOf32)
            autoAdvanceByes(in: roundOf32Right, round: .roundOf32Right)
            return
        }

        for index in roundOf16.indices {
            if roundOf16[index].home != nil && roundOf16[index].away == nil {
                advance(round: .roundOf16, matchIndex: index, slot: .home)
            } else if roundOf16[index].home == nil && roundOf16[index].away != nil {
                advance(round: .roundOf16, matchIndex: index, slot: .away)
            }
        }
        for index in roundOf16Right.indices {
            if roundOf16Right[index].home != nil && roundOf16Right[index].away == nil {
                advance(round: .roundOf16Right, matchIndex: index, slot: .home)
            } else if roundOf16Right[index].home == nil && roundOf16Right[index].away != nil {
                advance(round: .roundOf16Right, matchIndex: index, slot: .away)
            }
        }
    }

    private mutating func autoAdvanceByes(in matches: [TournamentMatch], round: TournamentRound) {
        for index in matches.indices {
            if matches[index].home != nil && matches[index].away == nil {
                advance(round: round, matchIndex: index, slot: .home)
            } else if matches[index].home == nil && matches[index].away != nil {
                advance(round: round, matchIndex: index, slot: .away)
            }
        }
    }
}

// MARK: - World Cup tournament (groups + knockouts) inside SIMULAR TORNEO

private struct WorldCupSimContext: Identifiable {
    let id = UUID()
    let matchId: String
    let homeFixtureId: String
    let awayFixtureId: String
    let homeTeam: Team
    let awayTeam: Team
    let homeFlag: String
    let awayFlag: String
    let isKnockout: Bool
}

private enum WCCover: Identifiable {
    case sim(WorldCupSimContext)
    case champion(team: Team, flag: String)

    var id: String {
        switch self {
        case .sim(let context): return "sim_\(context.id)"
        case .champion(let team, _): return "champion_\(team.id)"
        }
    }
}

private enum WCSection: String, CaseIterable {
    case groups = "ZONAS"
    case knockout = "LLAVES"
}

private struct WorldCupTournamentBoard: View {
    let mode: TournamentPlayMode
    let size: CGSize
    let tournament: WorldCup2026Fixture
    let scores: [String: FixtureScore]
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    @State private var section: WCSection = .groups

    private var crestSize: CGFloat {
        min(max(size.width * 0.026, 26), 38)
    }

    private var groupColumns: [GridItem] {
        let count = size.width >= 1180 ? 3 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 14), count: count)
    }

    var body: some View {
        VStack(spacing: 14) {
            WCSectionToggle(section: $section)

            ScrollView {
                if section == .groups {
                    LazyVGrid(columns: groupColumns, spacing: 14) {
                        ForEach(tournament.groups) { group in
                            WCGroupCard(
                                group: group,
                                standings: tournament.standings(for: group, scores: scores),
                                scores: scores,
                                mode: mode,
                                crestSize: crestSize,
                                onPlay: onPlay,
                                onManualPick: onManualPick
                            )
                        }
                    }
                    .padding(.vertical, 6)
                } else {
                    knockoutView
                }
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.06))
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var knockoutView: some View {
        let bracket = tournament.knockoutBracket(scores: scores)
        let champion = tournament.champion(scores: scores)
        return VStack(spacing: 18) {
            if let message = bracket.message {
                Text(message)
                    .font(.custom("Nunito-Black", size: 15))
                    .foregroundColor(Color(hex: "#FFC93C"))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(16)
            }

            ScrollView(.horizontal, showsIndicators: true) {
                WCBracketBoardView(
                    bracket: bracket,
                    scores: scores,
                    mode: mode,
                    crestSize: crestSize,
                    champion: champion,
                    minWidth: max(size.width - 64, 1620),
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )
                .padding(.vertical, 8)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct WCBracketBoardView: View {
    let bracket: KnockoutBracket
    let scores: [String: FixtureScore]
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let champion: FixtureTeam?
    let minWidth: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    private let leftRoundOf32 = [74, 77, 73, 75, 83, 84, 81, 82]
    private let leftRoundOf16 = [89, 90, 93, 94]
    private let leftQuarters = [97, 98]
    private let leftSemi = [101]

    private let rightSemi = [102]
    private let rightQuarters = [99, 100]
    private let rightRoundOf16 = [91, 92, 95, 96]
    private let rightRoundOf32 = [76, 78, 79, 80, 86, 88, 85, 87]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#08111B"), Color(hex: "#101B26"), Color(hex: "#071018")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color(hex: "#C8A95A").opacity(0.22), lineWidth: 1.4)
                )

            HStack(alignment: .center, spacing: 16) {
                WCBracketWingView(
                    side: .left,
                    columns: [
                        column("16AVOS", leftRoundOf32),
                        column("OCTAVOS", leftRoundOf16),
                        column("CUARTOS", leftQuarters),
                        column("SEMIFINAL", leftSemi)
                    ],
                    scores: scores,
                    mode: mode,
                    crestSize: crestSize,
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )

                WCFinalConnectorLine(side: .left)
                    .frame(width: 38, height: 620)

                WCBracketCenterView(
                    finalMatch: match(number: 104),
                    score: score(number: 104),
                    champion: champion,
                    mode: mode,
                    crestSize: crestSize,
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )

                WCFinalConnectorLine(side: .right)
                    .frame(width: 38, height: 620)

                WCBracketWingView(
                    side: .right,
                    columns: [
                        column("SEMIFINAL", rightSemi),
                        column("CUARTOS", rightQuarters),
                        column("OCTAVOS", rightRoundOf16),
                        column("16AVOS", rightRoundOf32)
                    ],
                    scores: scores,
                    mode: mode,
                    crestSize: crestSize,
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )
            }
            .padding(22)
        }
        .frame(minWidth: minWidth, minHeight: 780)
    }

    private func column(_ title: String, _ numbers: [Int]) -> WCBracketColumnModel {
        WCBracketColumnModel(title: title, matches: numbers.compactMap(match(number:)))
    }

    private func match(number: Int) -> KnockoutFixtureMatch? {
        bracket.rounds.flatMap(\.matches).first { $0.number == number }
    }

    private func score(number: Int) -> FixtureScore? {
        scores["wc26_m\(number)"]
    }
}

private enum WCBracketSide {
    case left
    case right
}

private struct WCBracketColumnModel: Identifiable {
    let title: String
    let matches: [KnockoutFixtureMatch]
    var id: String { "\(title)-\(matches.map(\.number))" }
}

private struct WCBracketWingView: View {
    let side: WCBracketSide
    let columns: [WCBracketColumnModel]
    let scores: [String: FixtureScore]
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                WCBracketRoundColumn(
                    column: column,
                    scores: scores,
                    mode: mode,
                    crestSize: crestSize,
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )

                if index < columns.count - 1 {
                    let nextCount = columns[index + 1].matches.count
                    WCBracketConnectorColumn(side: side, groups: max(nextCount, 1))
                        .frame(width: 34, height: 650)
                }
            }
        }
    }
}

private struct WCBracketRoundColumn: View {
    let column: WCBracketColumnModel
    let scores: [String: FixtureScore]
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    private var cardWidth: CGFloat {
        switch column.matches.count {
        case 0...1: return 210
        case 2: return 198
        case 3...4: return 188
        default: return 178
        }
    }

    private var cardHeight: CGFloat {
        switch column.matches.count {
        case 0...1: return 128
        case 2: return 108
        case 3...4: return 92
        default: return 74
        }
    }

    private var cardSpacing: CGFloat {
        switch column.matches.count {
        case 0...1: return 0
        case 2: return 176
        case 3...4: return 58
        default: return 10
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(column.title)
                .font(.custom("Nunito-Black", size: 13))
                .foregroundColor(Color(hex: "#D8BF72"))
                .tracking(1.6)

            VStack(spacing: cardSpacing) {
                ForEach(column.matches) { match in
                    WCBracketMatchCard(
                        match: match,
                        score: scores[match.id],
                        mode: mode,
                        crestSize: crestSize,
                        compact: column.matches.count > 4,
                        onPlay: onPlay,
                        onManualPick: onManualPick
                    )
                    .frame(width: cardWidth, height: cardHeight)
                }
            }
            .frame(height: 660)
        }
    }
}

private struct WCBracketConnectorColumn: View {
    let side: WCBracketSide
    let groups: Int

    var body: some View {
        Canvas { context, size in
            let inputCount = max(groups * 2, 2)
            let stroke = StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
            let color = Color(hex: "#C8A95A").opacity(0.7)

            for index in 0..<groups {
                let yTop = CGFloat(index * 2 + 1) / CGFloat(inputCount + 1) * size.height
                let yBottom = CGFloat(index * 2 + 2) / CGFloat(inputCount + 1) * size.height
                let yMid = (yTop + yBottom) / 2
                let branchX = side == .left ? size.width * 0.58 : size.width * 0.42
                let startX = side == .left ? 0 : size.width
                let endX = side == .left ? size.width : 0

                var path = Path()
                path.move(to: CGPoint(x: startX, y: yTop))
                path.addLine(to: CGPoint(x: branchX, y: yTop))
                path.addLine(to: CGPoint(x: branchX, y: yBottom))
                path.move(to: CGPoint(x: branchX, y: yMid))
                path.addLine(to: CGPoint(x: endX, y: yMid))
                context.stroke(path, with: .color(color), style: stroke)

                let flare = CGRect(x: branchX - 2, y: yMid - 16, width: 4, height: 32)
                context.fill(Path(ellipseIn: flare), with: .color(Color(hex: "#FFC93C").opacity(0.62)))
            }
        }
    }
}

private struct WCFinalConnectorLine: View {
    let side: WCBracketSide

    var body: some View {
        Canvas { context, size in
            let y = size.height * 0.5
            var path = Path()
            path.move(to: CGPoint(x: side == .left ? 0 : size.width, y: y))
            path.addLine(to: CGPoint(x: side == .left ? size.width : 0, y: y))
            context.stroke(
                path,
                with: .color(Color(hex: "#C8A95A").opacity(0.82)),
                style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
            )

            let centerX = side == .left ? size.width - 4 : 4
            context.fill(
                Path(ellipseIn: CGRect(x: centerX - 3, y: y - 34, width: 6, height: 68)),
                with: .color(Color(hex: "#FFC93C").opacity(0.58))
            )
        }
    }
}

private struct WCBracketCenterView: View {
    let finalMatch: KnockoutFixtureMatch?
    let score: FixtureScore?
    let champion: FixtureTeam?
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    @State private var pulse = false

    var body: some View {
        VStack(spacing: 16) {
            Text(champion == nil ? "CAMINO AL CAMPEÓN" : "GRAN CAMPEÓN")
                .font(.custom("Nunito-Black", size: 15))
                .foregroundColor(Color(hex: "#F3D582"))
                .tracking(2)
                .padding(.horizontal, 20)
                .frame(height: 36)
                .background(Capsule().fill(Color(hex: "#F3D582").opacity(0.1)))
                .overlay(Capsule().stroke(Color(hex: "#F3D582").opacity(0.42), lineWidth: 1.4))

            ZStack {
                Circle()
                    .fill(Color(hex: "#FFC93C").opacity(pulse ? 0.22 : 0.09))
                    .frame(width: 268, height: 268)
                    .blur(radius: 26)
                Image("WorldCupTrophy")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 188, height: 280)
                    .shadow(color: Color(hex: "#FFC93C").opacity(pulse ? 0.82 : 0.42), radius: pulse ? 30 : 14, x: 0, y: 10)
                    .scaleEffect(pulse ? 1.03 : 0.98)
            }
            .frame(width: 300, height: 300)

            if let champion {
                VStack(spacing: 6) {
                    FootballBadge(crest: worldCupTeam(for: champion).crest, size: 56, flag: champion.flag)
                    Text(champion.name.uppercased())
                        .font(.custom("Nunito-Black", size: 20))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.56)
                    Text("LEVANTA LA COPA")
                        .font(.custom("Nunito-Black", size: 11))
                        .foregroundColor(Color(hex: "#F3D582"))
                        .tracking(1.3)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(width: 280)
                .background(Color.white.opacity(0.08))
                .cornerRadius(22)
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color(hex: "#F3D582").opacity(0.5), lineWidth: 1.5))
            }

            Text("FINAL")
                .font(.custom("Nunito-Black", size: 18))
                .foregroundColor(Color(hex: "#F3D582"))
                .tracking(2.5)

            if let finalMatch {
                WCBracketMatchCard(
                    match: finalMatch,
                    score: score,
                    mode: mode,
                    crestSize: crestSize + 2,
                    compact: false,
                    onPlay: onPlay,
                    onManualPick: onManualPick
                )
                .frame(width: 286, height: 132)
            }
        }
        .frame(width: 330, height: 700)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

private struct WCBracketMatchCard: View {
    let match: KnockoutFixtureMatch
    let score: FixtureScore?
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let compact: Bool
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    private var ready: Bool { match.home != nil && match.away != nil }
    private var played: Bool { score?.isComplete == true }

    private var winnerSide: MatchSide? {
        guard let score, let homeGoals = score.home, let awayGoals = score.away else { return nil }
        if homeGoals > awayGoals { return .home }
        if awayGoals > homeGoals { return .away }
        if let penalty = score.penaltyWinnerId {
            if penalty == match.home?.id { return .home }
            if penalty == match.away?.id { return .away }
        }
        return nil
    }

    var body: some View {
        if mode == .simulated {
            Button {
                guard ready, !played, let context = makeContext() else { return }
                SoundManager.shared.playTap()
                onPlay(context)
            } label: {
                cardContent(allowsManualPick: false)
            }
            .buttonStyle(.plain)
            .disabled(!ready || played)
        } else {
            cardContent(allowsManualPick: true)
        }
    }

    private func cardContent(allowsManualPick: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            HStack(spacing: 6) {
                Text(played ? "RESUELTO" : ready ? "PRÓXIMO" : "A DEFINIR")
                    .font(.custom("Nunito-Black", size: compact ? 8 : 10))
                    .foregroundColor(played ? Color(hex: "#7DDB8B") : ready ? Color(hex: "#6BCBFF") : .white.opacity(0.45))
                    .padding(.horizontal, compact ? 7 : 9)
                    .frame(height: compact ? 18 : 22)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                Spacer(minLength: 0)
                Text("M\(match.number)")
                    .font(.custom("Nunito-Black", size: compact ? 8 : 10))
                    .foregroundColor(Color(hex: "#D8BF72").opacity(0.82))
            }

            VStack(spacing: compact ? 3 : 5) {
                teamLine(match.home, side: .home, goals: score?.home, winner: winnerSide == .home, allowsManualPick: allowsManualPick)
                teamLine(match.away, side: .away, goals: score?.away, winner: winnerSide == .away, allowsManualPick: allowsManualPick)
            }

            if !compact {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 1)
                Text("\(match.schedule.argentinaText) · \(match.venue)")
                    .font(.custom("Nunito-Bold", size: 10))
                    .foregroundColor(.white.opacity(0.48))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 7 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(cardBackground)
        .cornerRadius(compact ? 16 : 18)
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 16 : 18)
                .stroke(cardBorder, lineWidth: played ? 1.7 : 1.2)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 7)
    }

    @ViewBuilder
    private func teamLine(_ team: FixtureTeam?, side: MatchSide, goals: Int?, winner: Bool, allowsManualPick: Bool) -> some View {
        if allowsManualPick {
            Button {
                guard ready else { return }
                SoundManager.shared.playTap()
                onManualPick(match.id, side)
            } label: {
                teamLineContent(team, goals: goals, winner: winner)
            }
            .buttonStyle(.plain)
            .disabled(!ready)
        } else {
            teamLineContent(team, goals: goals, winner: winner)
        }
    }

    private func teamLineContent(_ team: FixtureTeam?, goals: Int?, winner: Bool) -> some View {
        HStack(spacing: compact ? 5 : 7) {
            if let team {
                WCMark(team: team, size: compact ? crestSize * 0.58 : crestSize * 0.7)
                Text(team.short)
                    .font(.custom("Nunito-Black", size: compact ? 10 : 12))
                    .foregroundColor(winner ? Color(hex: "#7DDB8B") : .white.opacity(ready ? 0.9 : 0.45))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1.2)
                    .frame(width: compact ? 23 : 30, height: compact ? 18 : 22)
                Text(placeholderText)
                    .font(.custom("Nunito-Bold", size: compact ? 9 : 11))
                    .foregroundColor(.white.opacity(0.4))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
            Spacer(minLength: 0)
            if let goals {
                HStack(spacing: 3) {
                    Text("\(goals)")
                    if score?.isTied == true && winner {
                        Text("P")
                            .font(.custom("Nunito-Black", size: compact ? 8 : 9))
                            .foregroundColor(Color(hex: "#FFC93C"))
                    }
                }
                .font(.custom("Nunito-Black", size: compact ? 13 : 16))
                .foregroundColor(.white)
                .monospacedDigit()
            }
        }
        .padding(.horizontal, compact ? 6 : 8)
        .frame(height: compact ? 22 : 30)
        .background(winner ? Color(hex: "#7DDB8B").opacity(0.18) : Color.white.opacity(0.055))
        .cornerRadius(compact ? 8 : 10)
    }

    private var placeholderText: String {
        match.placeholder.replacingOccurrences(of: "Ganador ", with: "G. ")
    }

    private var cardBackground: some ShapeStyle {
        if played {
            return AnyShapeStyle(Color(hex: "#123021").opacity(0.9))
        }
        if ready {
            return AnyShapeStyle(Color(hex: "#131B28").opacity(0.96))
        }
        return AnyShapeStyle(Color(hex: "#121821").opacity(0.68))
    }

    private var cardBorder: Color {
        if played { return Color(hex: "#7DDB8B").opacity(0.54) }
        if ready { return Color(hex: "#6BCBFF").opacity(0.36) }
        return Color.white.opacity(0.12)
    }

    private func makeContext() -> WorldCupSimContext? {
        guard let home = match.home, let away = match.away else { return nil }
        return WorldCupSimContext(
            matchId: match.id,
            homeFixtureId: home.id,
            awayFixtureId: away.id,
            homeTeam: worldCupTeam(for: home),
            awayTeam: worldCupTeam(for: away),
            homeFlag: home.flag,
            awayFlag: away.flag,
            isKnockout: true
        )
    }
}

private struct WCSectionToggle: View {
    @Binding var section: WCSection

    var body: some View {
        HStack(spacing: 4) {
            ForEach(WCSection.allCases, id: \.self) { value in
                Button {
                    SoundManager.shared.playTap()
                    section = value
                } label: {
                    Text(value.rawValue)
                        .font(.custom("Nunito-Black", size: 15))
                        .foregroundColor(section == value ? Color(hex: "#263645") : .white.opacity(0.72))
                        .padding(.horizontal, 24)
                        .frame(height: 44)
                        .background(section == value ? Color.white : Color.clear)
                        .cornerRadius(13)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.1))
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }
}

private struct WCGroupCard: View {
    let group: FixtureGroup
    let standings: [FixtureStanding]
    let scores: [String: FixtureScore]
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ZONA \(group.letter)")
                    .font(.custom("Nunito-Black", size: 17))
                    .foregroundColor(.white)
                Spacer()
                Text("\(standings.filter { $0.played == 3 }.count)/4")
                    .font(.custom("Nunito-Black", size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            VStack(spacing: 4) {
                ForEach(Array(standings.enumerated()), id: \.element.team.id) { index, standing in
                    WCStandingRow(index: index, standing: standing, crestSize: crestSize * 0.78)
                }
            }

            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)

            VStack(spacing: 6) {
                ForEach(group.matches) { match in
                    WCMatchCell(
                        matchId: match.id,
                        home: match.home,
                        away: match.away,
                        score: scores[match.id],
                        isKnockout: false,
                        mode: mode,
                        crestSize: crestSize,
                        onPlay: onPlay,
                        onManualPick: onManualPick
                    )
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05))
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }
}

private struct WCMark: View {
    let team: FixtureTeam
    let size: CGFloat

    var body: some View {
        FootballBadge(crest: worldCupTeam(for: team).crest, size: max(20, size), flag: team.flag)
            .frame(width: max(20, size * 1.18))
            .accessibilityLabel(team.name.uppercased())
    }
}

private struct WCStandingRow: View {
    let index: Int
    let standing: FixtureStanding
    let crestSize: CGFloat

    private var posColor: Color {
        index < 2 ? Color(hex: "#7DDB8B") : index == 2 ? Color(hex: "#FFC93C") : .white.opacity(0.4)
    }

    var body: some View {
        HStack(spacing: 7) {
            Text("\(index + 1)")
                .font(.custom("Nunito-Black", size: 11))
                .foregroundColor(posColor)
                .frame(width: 13)
            WCMark(team: standing.team, size: crestSize)
            Text(standing.team.short)
                .font(.custom("Nunito-Black", size: 11))
                .foregroundColor(.white)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(standing.goalDifferenceText)
                .font(.custom("Nunito-Bold", size: 10))
                .foregroundColor(.white.opacity(0.55))
                .frame(width: 26, alignment: .trailing)
            Text("\(standing.points)")
                .font(.custom("Nunito-Black", size: 12))
                .foregroundColor(.white)
                .frame(width: 20, alignment: .trailing)
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(index < 2 ? Color(hex: "#7DDB8B").opacity(0.12) : Color.clear)
        )
    }
}

private struct WCMatchCell: View {
    let matchId: String
    let home: FixtureTeam?
    let away: FixtureTeam?
    let score: FixtureScore?
    let isKnockout: Bool
    let mode: TournamentPlayMode
    let crestSize: CGFloat
    let onPlay: (WorldCupSimContext) -> Void
    let onManualPick: (String, MatchSide) -> Void

    private var ready: Bool { home != nil && away != nil }
    private var played: Bool { score?.isComplete == true }

    private var winnerSide: MatchSide? {
        guard let score, let homeGoals = score.home, let awayGoals = score.away else { return nil }
        if homeGoals > awayGoals { return .home }
        if awayGoals > homeGoals { return .away }
        if let penalty = score.penaltyWinnerId {
            if penalty == home?.id { return .home }
            if penalty == away?.id { return .away }
        }
        return nil
    }

    var body: some View {
        if mode == .simulated {
            simulatedCell
        } else {
            manualCell
        }
    }

    private var simulatedCell: some View {
        Button {
            guard ready, !played, let context = makeContext() else { return }
            onPlay(context)
        } label: {
            HStack(spacing: 5) {
                teamRow(home, goals: score?.home, winner: winnerSide == .home)
                Text(played ? "-" : "VS")
                    .font(.custom("Nunito-Black", size: 10))
                    .foregroundColor(.white.opacity(0.45))
                teamRow(away, goals: score?.away, winner: winnerSide == .away)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity)
            .background(cellBackground)
            .cornerRadius(11)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(cellBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!ready || played)
    }

    private var manualCell: some View {
        HStack(spacing: 5) {
            manualChip(home, side: .home, winner: winnerSide == .home)
            Text("-")
                .font(.custom("Nunito-Black", size: 10))
                .foregroundColor(.white.opacity(0.4))
            manualChip(away, side: .away, winner: winnerSide == .away)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.05))
        .cornerRadius(11)
    }

    private func manualChip(_ team: FixtureTeam?, side: MatchSide, winner: Bool) -> some View {
        Button {
            guard ready else { return }
            onManualPick(matchId, side)
        } label: {
            HStack(spacing: 5) {
                if let team {
                    WCMark(team: team, size: crestSize * 0.74)
                    Text(team.short)
                        .font(.custom("Nunito-Black", size: 10))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                } else {
                    Text("POR DEFINIR")
                        .font(.custom("Nunito-Bold", size: 9))
                        .foregroundColor(.white.opacity(0.4))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(winner ? Color(hex: "#7DDB8B").opacity(0.24) : Color.white.opacity(0.08))
            .cornerRadius(9)
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(winner ? Color(hex: "#7DDB8B") : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .disabled(!ready)
    }

    private func teamRow(_ team: FixtureTeam?, goals: Int?, winner: Bool) -> some View {
        HStack(spacing: 4) {
            if let team {
                WCMark(team: team, size: crestSize * 0.74)
                Text(team.short)
                    .font(.custom("Nunito-Black", size: 9))
                    .foregroundColor(winner ? Color(hex: "#7DDB8B") : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let goals {
                    Text("\(goals)")
                        .font(.custom("Nunito-Black", size: 12))
                        .foregroundColor(.white)
                }
            } else {
                Circle()
                    .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    .frame(width: crestSize * 0.66, height: crestSize * 0.66)
                Text("?")
                    .font(.custom("Nunito-Black", size: 9))
                    .foregroundColor(.white.opacity(0.4))
            }
            Spacer(minLength: 0)
        }
    }

    private var cellBackground: Color {
        if played { return Color(hex: "#2B5840").opacity(0.5) }
        if ready { return Color.white.opacity(0.1) }
        return Color.white.opacity(0.04)
    }

    private var cellBorder: Color {
        if played { return Color(hex: "#7DDB8B").opacity(0.4) }
        return Color.white.opacity(ready ? 0.14 : 0.06)
    }

    private func makeContext() -> WorldCupSimContext? {
        guard let home, let away else { return nil }
        return WorldCupSimContext(
            matchId: matchId,
            homeFixtureId: home.id,
            awayFixtureId: away.id,
            homeTeam: worldCupTeam(for: home),
            awayTeam: worldCupTeam(for: away),
            homeFlag: home.flag,
            awayFlag: away.flag,
            isKnockout: isKnockout
        )
    }
}

private struct WCChampionCover: View {
    let champion: Team
    let flag: String
    let onClose: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#1C2833"), Color(hex: "#0E1620")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ChampionGloryOverlay(champion: champion, flag: flag, useWorldCupTrophy: true)

            VStack {
                Spacer()
                Button {
                    SoundManager.shared.playTap()
                    onClose()
                } label: {
                    Text("CERRAR")
                        .font(.custom("Nunito-Black", size: 20))
                        .foregroundColor(Color(hex: "#263645"))
                        .padding(.horizontal, 44)
                        .frame(height: 58)
                        .background(Color(hex: "#FFC93C"))
                        .cornerRadius(20)
                        .shadow(color: Color.black.opacity(0.28), radius: 12, x: 0, y: 8)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 44)
            }
        }
    }
}

/// Uses the collection when available, then an explicit home/away pair. Flag
/// colors and automatic color inversion are not football-kit specifications.
/// These are stylized identities; edition/source gaps are recorded in the kit audit.
func worldCupTeam(for fixtureTeam: FixtureTeam) -> Team {
    let selId = "sel_\(fixtureTeam.id)"
    if let real = CAMI_DATA.team(countryId: "wc26", teamId: selId) {
        return real
    }
    let neutral = Kit(pattern: .solid, colors: ["#AEB4BA", "#FFFFFF"])
    let kits = worldCupKits[fixtureTeam.id] ?? (home: neutral, away: neutral)
    return Team(
        id: selId,
        name: fixtureTeam.name,
        short: fixtureTeam.short,
        home: kits.home,
        away: kits.away,
        crest: Crest(shape: .shield, text: fixtureTeam.short, colors: kits.home.colors, assetName: "crest_" + selId)
    )
}

/// All 35 playable selections outside the album, including random-draw extras.
/// No album entries or progress keys are added. Source: kit-audit-2026-09-07.md.
let worldCupKits: [String: (home: Kit, away: Kit)] = [
    "south_africa": (Kit(pattern: .solid, colors: ["#FFB81C", "#007749"]), Kit(pattern: .solid, colors: ["#007749", "#FFB81C"])),
    "czechia": (Kit(pattern: .solid, colors: ["#D7141A", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#184783"])),
    "switzerland": (Kit(pattern: .solid, colors: ["#DA291C", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#BDEC42", "#132744"])),
    "qatar": (Kit(pattern: .solid, colors: ["#8A1538", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#8A1538"])),
    "morocco": (Kit(pattern: .solid, colors: ["#C1272D", "#006233"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#006233", "#C1272D"])),
    "haiti": (Kit(pattern: .solid, colors: ["#00209F", "#D21034"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#00209F", "#D21034"])),
    "scotland": (Kit(pattern: .solid, colors: ["#172B4D", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#F17878", "#FFFFFF"])),
    "paraguay": (Kit(pattern: .stripesV, colors: ["#FFFFFF", "#D52B1E"]), Kit(pattern: .solid, colors: ["#15294B", "#55B7D9"])),
    "turkiye": (Kit(pattern: .sashH, colors: ["#FFFFFF", "#E30A17"]), Kit(pattern: .solid, colors: ["#E30A17", "#FFFFFF"])),
    "ivory_coast": (Kit(pattern: .solid, colors: ["#FF7900", "#007A45"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#007A45", "#FF7900"])),
    "tunisia": (Kit(pattern: .solid, colors: ["#FFFFFF", "#E70013"]), Kit(pattern: .solid, colors: ["#E70013", "#FFFFFF"])),
    "sweden": (Kit(pattern: .solid, colors: ["#FECC00", "#005293"]), Kit(pattern: .solid, colors: ["#005293", "#FECC00"])),
    "iran": (Kit(pattern: .solid, colors: ["#FFFFFF", "#239F40", "#DA291C"]), Kit(pattern: .solid, colors: ["#DA291C", "#FFFFFF"])),
    "new_zealand": (Kit(pattern: .solid, colors: ["#FFFFFF", "#1A1A1A"]), Kit(pattern: .solid, colors: ["#1A1A1A", "#FFFFFF"])),
    "senegal": (Kit(pattern: .solid, colors: ["#FFFFFF", "#00853F"]), Kit(pattern: .solid, colors: ["#00853F", "#FFCE00"])),
    "norway": (Kit(pattern: .solid, colors: ["#BA0C2F", "#00205B"]), Kit(pattern: .solid, colors: ["#131516", "#303236"])),
    "iraq": (Kit(pattern: .solid, colors: ["#FFFFFF", "#007A3D"]), Kit(pattern: .solid, colors: ["#007A3D", "#FFFFFF"])),
    "uzbekistan": (Kit(pattern: .solid, colors: ["#146EB4", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#146EB4"])),
    "dr_congo": (Kit(pattern: .solid, colors: ["#59B9ED", "#FFFFFF", "#D92137"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#59B9ED", "#FFFFFF", "#D92137"])),
    "panama": (Kit(pattern: .solid, colors: ["#D21034", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#142B50", "#FFFFFF", "#CBA752"])),
    "chile": (Kit(pattern: .solid, colors: ["#D52B1E", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#1E355E"])),
    "peru": (Kit(pattern: .sashD, colors: ["#FFFFFF", "#D91023"]), Kit(pattern: .solid, colors: ["#111111", "#D91023"])),
    "venezuela": (Kit(pattern: .solid, colors: ["#6B1939", "#D5B884"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#6B1939"])),
    "bolivia": (Kit(pattern: .solid, colors: ["#007A3D", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#007A3D"])),
    "nigeria": (Kit(pattern: .solid, colors: ["#008751", "#154A38"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#008751"])),
    "cameroon": (Kit(pattern: .solid, colors: ["#007A5E", "#FCD116", "#CE1126"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#007A5E", "#CE1126"])),
    "mali": (Kit(pattern: .solid, colors: ["#FFFFFF", "#14A24A", "#FCD116"]), Kit(pattern: .solid, colors: ["#14A24A", "#FCD116"])),
    "poland": (Kit(pattern: .solid, colors: ["#FFFFFF", "#DC143C"]), Kit(pattern: .solid, colors: ["#DC143C", "#FFFFFF"])),
    "denmark": (Kit(pattern: .solid, colors: ["#C8102E", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#C8102E"])),
    "serbia": (Kit(pattern: .solid, colors: ["#C6363C", "#FFFFFF"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#244680"])),
    "ukraine": (Kit(pattern: .solid, colors: ["#FFDD00", "#0057B7"]), Kit(pattern: .solid, colors: ["#0057B7", "#FFDD00"])),
    "greece": (Kit(pattern: .solid, colors: ["#FFFFFF", "#005BAA"]), Kit(pattern: .solid, colors: ["#005BAA", "#FFFFFF"])),
    "wales": (Kit(pattern: .solid, colors: ["#C8102E", "#006A44"]), Kit(pattern: .solid, colors: ["#F5F2E8", "#006A44"])),
    "ireland": (Kit(pattern: .solid, colors: ["#007A49", "#FFFFFF", "#FF883E"]), Kit(pattern: .solid, colors: ["#FFFFFF", "#152D44", "#A8C9A3"])),
    "slovenia": (Kit(pattern: .chevron, colors: ["#FFFFFF", "#1558B0"]), Kit(pattern: .chevron, colors: ["#3595D2", "#1558B0", "#FFFFFF"]))
]
