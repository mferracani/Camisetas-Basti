import SwiftUI

struct PenaltyScore: Equatable {
    let home, away: Int
    var display: String { "PEN  \(home)–\(away)" }
}

/// A draw has no winner outside knockouts. The old bracket payload is
/// constructed only for fixtures that must advance a team.
struct MatchReport {
    let homeGoals: Int
    let awayGoals: Int
    let winner: Team?
    let bracket: MatchSimulationResult?
    let penalties: PenaltyScore?

    init(simulation: MatchSimulationResult, knockout: Bool) {
        homeGoals = simulation.homeGoals
        awayGoals = simulation.awayGoals
        winner = knockout || homeGoals != awayGoals ? simulation.winner : nil
        bracket = knockout ? simulation : nil
        penalties = knockout ? simulation.penalties : nil
    }

    init?(game: LiveMatch, home: Team, away: Team) {
        guard game.phase == .final else { return nil }
        homeGoals = game.homeGoals
        awayGoals = game.awayGoals
        winner = game.winner.map { $0 == .home ? home : away }
        penalties = game.penalties.kicks.isEmpty ? nil : PenaltyScore(home: game.penalties.home, away: game.penalties.away)
        if game.knockout {
            guard let winner else { return nil }
            bracket = MatchSimulationResult(homeGoals: homeGoals, awayGoals: awayGoals, winner: winner,
                                            decidedByPenalties: penalties != nil, goalEvents: game.goals,
                                            chanceEvents: [], penalties: penalties)
        } else { bracket = nil }
    }
}

struct MatchRoom: View {
    private enum Stage { case lineup, live, watch }
    @Environment(\.dismiss) private var dismiss
    @State private var home: Team
    @State private var away: Team
    @State private var selected: MatchSide
    @State private var stage = Stage.lineup
    @State private var editing: MatchSide?
    @State private var session = UUID()
    @State private var submitted = false
    let homeFlag: String?
    let awayFlag: String?
    let knockout: Bool
    let finish: ((MatchReport) -> Void)?

    init(home: Team, away: Team, homeFlag: String? = nil, awayFlag: String? = nil,
         knockout: Bool, supportedSide: MatchSide? = nil, finish: ((MatchReport) -> Void)? = nil) {
        _home = State(initialValue: home)
        _away = State(initialValue: away)
        _selected = State(initialValue: supportedSide ?? .home)
        self.homeFlag = homeFlag
        self.awayFlag = awayFlag
        self.knockout = knockout
        self.finish = finish
    }

    var body: some View {
        Group {
            switch stage {
            case .lineup: lineup
            case .watch:
                MatchSimulationModal(home: home, away: away, homeFlag: homeFlag, awayFlag: awayFlag,
                                     showsPenaltyShootout: knockout, supportedSide: selected) {
                    close(MatchReport(simulation: $0, knockout: knockout))
                }
            case .live:
                LiveMatchView(home: home, away: away, human: selected, knockout: knockout,
                              friendly: finish == nil, exit: {
                    if finish == nil { stage = .lineup } else { dismiss() }
                }, replay: { session = UUID() }, finish: close)
                .id(session)
            }
        }
        .statusBarHidden()
        .interactiveDismissDisabled()
    }

    private func close(_ report: MatchReport) {
        guard !submitted else { return }
        if let finish {
            submitted = true
            finish(report)
        } else { stage = .lineup }
    }

    private var lineup: some View {
        GeometryReader { geo in
            let scale = min(1.16, geo.size.width / 1160, geo.size.height / 800)
            let kits = MatchKitStyle.pair(home: home, away: away)
            VStack(spacing: 0) {
                ZStack {
                    HStack {
                        StadiumBack { dismiss() }
                        Spacer()
                    }
                    VStack(spacing: 3) {
                        Text(finish == nil ? "PARTIDO RÁPIDO" : knockout ? "ELIMINATORIA" : "TORNEO")
                            .tracking(2).font(Stadium.type(14)).foregroundStyle(Stadium.lime)
                        Text("ELEGÍ TU EQUIPO").font(Stadium.headline(max(30, 46 * scale)))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 0) {
                    side(.home, kit: kits.0, scale: scale)
                    Text("VS").font(Stadium.headline(55 * scale)).foregroundStyle(.white.opacity(0.4))
                        .frame(width: 110 * scale)
                    side(.away, kit: kits.1, scale: scale)
                }
                .frame(maxWidth: 1070 * scale)
                Spacer(minLength: 12)
                HStack(spacing: 18) {
                    Button { stage = .live } label: {
                        Label("JUGAR", systemImage: "gamecontroller.fill").frame(minWidth: 222 * scale)
                    }.buttonStyle(StadiumButton(primary: true, height: max(60, 76 * scale)))
                        .accessibilityIdentifier("lineup.play")
                    Button { stage = .watch } label: {
                        Label("SIMULAR", systemImage: "play.rectangle.fill").frame(minWidth: 165 * scale)
                    }.buttonStyle(StadiumButton(height: max(60, 76 * scale)))
                        .accessibilityIdentifier("lineup.simulate")
                }
            }
            .padding(.horizontal, 42).padding(.vertical, max(16, 31 * scale))
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(StadiumBackdrop())
        .foregroundStyle(.white)
        .sheet(isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            if let editing {
                FriendlyTeamPicker(chosen: editing == .home ? home : away,
                                   excluded: editing == .home ? away : home) { club in
                    if editing == .home { home = club } else { away = club }
                    self.editing = nil
                }
            }
        }
    }

    private func side(_ side: MatchSide, kit: MatchKitStyle, scale: CGFloat) -> some View {
        let team = side == .home ? home : away
        let yours = selected == side
        let id = side == .home ? "home" : "away"
        return VStack(spacing: 8) {
            Button {
                selected = side
                SoundManager.shared.playTap()
            } label: {
                VStack(spacing: 12 * scale) {
                    Label(yours ? "TU EQUIPO" : "RIVAL", systemImage: yours ? "checkmark.circle.fill" : "cpu")
                        .font(Stadium.type(max(15, 18 * scale))).tracking(1)
                        .foregroundStyle(yours ? Stadium.lime : .white.opacity(0.74))
                    ShirtView(team: team, kit: kit.isHomeKit ? "home" : "away", size: 227 * scale, mode: .color,
                              matchNumber: kit.number(for: 9))
                        .shadow(color: .black.opacity(0.42), radius: 15, y: 11)
                    HStack(spacing: 12) {
                        FootballBadge(crest: team.crest, size: 44 * scale, flag: side == .home ? homeFlag : awayFlag)
                        Text(team.name.uppercased()).font(Stadium.headline(max(22, 32 * scale)))
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                    Label(side == .home ? "ATACÁ A LA DERECHA" : "ATACÁ A LA IZQUIERDA",
                          systemImage: side == .home ? "arrow.right" : "arrow.left")
                        .font(Stadium.type(max(13, 15 * scale))).foregroundStyle(Stadium.ice)
                        .opacity(yours ? 1 : 0)
                }
                .padding(20 * scale)
                .frame(maxWidth: .infinity)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 32).fill(Stadium.panel.opacity(0.65))
                        RadialGradient(colors: [kit.primary.opacity(yours ? 0.42 : 0.20), .clear],
                                       center: .center, startRadius: 0, endRadius: 235 * scale)
                    }.clipShape(RoundedRectangle(cornerRadius: 32))
                }
                .overlay(RoundedRectangle(cornerRadius: 32).stroke(yours ? Stadium.lime : Stadium.line,
                                                                   lineWidth: yours ? 3 : 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(team.name), \(yours ? "tu equipo" : "elegir equipo")")
            .accessibilityIdentifier("lineup.\(id)").accessibilityAddTraits(yours ? .isSelected : [])
            if finish == nil {
                Button { editing = side } label: {
                    Label("CAMBIAR", systemImage: "arrow.triangle.2.circlepath")
                        .font(Stadium.type(16)).padding(.horizontal, 20)
                        .frame(minHeight: 56).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cambiar \(team.name)")
                .accessibilityIdentifier("lineup.edit.\(id)")
            }
        }
    }
}

private struct FriendlyTeamPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var countryID: String
    let chosen: Team
    let excluded: Team
    let select: (Team) -> Void

    init(chosen: Team, excluded: Team, select: @escaping (Team) -> Void) {
        self.chosen = chosen
        self.excluded = excluded
        self.select = select
        _countryID = State(initialValue: CAMI_DATA.countries.first {
            CAMI_DATA.team(countryId: $0.id, teamId: chosen.id) != nil
        }?.id ?? "wc26")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 20) {
                StadiumBack { dismiss() }
                Text("CAMBIAR EQUIPO").font(Stadium.headline(32))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(CAMI_DATA.countries) { nation in
                        Button { countryID = nation.id } label: {
                            Text("\(nation.emoji) \(nation.name.uppercased())")
                        }
                        .buttonStyle(StadiumButton(primary: countryID == nation.id, height: 56))
                        .accessibilityIdentifier("picker.\(nation.id)")
                    }
                }
            }.fixedSize(horizontal: false, vertical: true)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                    ForEach(CAMI_DATA.teams(for: countryID)) { team in
                        Button { select(team) } label: {
                            VStack(spacing: 12) {
                                FootballBadge(crest: team.crest, size: 65)
                                Text(team.name.uppercased()).lineLimit(2).font(Stadium.type(15))
                                    .minimumScaleFactor(0.72).frame(height: 38)
                            }
                            .padding(12).frame(maxWidth: .infinity)
                            .background(Stadium.panel, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18)
                                .stroke(team.id == chosen.id ? Stadium.lime : .clear, lineWidth: 2))
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("picker.team.\(team.id)")
                            .disabled(team.id == excluded.id).opacity(team.id == excluded.id ? 0.3 : 1)
                    }
                }.padding(3)
            }.id(countryID)
        }
        .padding(26).foregroundStyle(.white).background(Stadium.ink.ignoresSafeArea())
    }
}

#Preview {
    if let home = CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"),
       let away = CAMI_DATA.team(countryId: "wc26", teamId: "sel_france") {
        MatchRoom(home: home, away: away, knockout: false)
    }
}
