import SwiftUI

struct LiveMatchView: View {
    let home, away: Team
    @State private var kits: (MatchKitStyle, MatchKitStyle)
    @State private var benchOpen = false
    @State private var swap: Swap?
    private struct Swap: Identifiable {
        let id = UUID()
        let side: MatchSide
        let outgoing, incoming: Int
    }
    let friendly: Bool
    let exit, replay: () -> Void
    let finish: (MatchReport) -> Void
    @StateObject private var session: LiveSession
    @State private var confirming = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    init(home: Team, away: Team, human: MatchSide, knockout: Bool, difficulty: LiveMatch.Difficulty,
         bothTeams: Bool, friendly: Bool,
         exit: @escaping () -> Void, replay: @escaping () -> Void, finish: @escaping (MatchReport) -> Void) {
        self.home = home
        self.away = away
        self.friendly = friendly
        self.exit = exit
        self.replay = replay
        self.finish = finish
        _kits = State(initialValue: MatchKitStyle.pair(home: home, away: away))
        var seed = UInt64.random(in: 1 ... UInt64.max)
        #if DEBUG
        // UI tests can shorten regulation. Scoring and resolution always go through the live engine.
        let duration = ProcessInfo.processInfo.environment["LIBRE_QA_DURATION"].flatMap(Double.init) ?? 99
        if let fixed = ProcessInfo.processInfo.environment["LIBRE_QA_SEED"].flatMap(UInt64.init) { seed = fixed }
        #else
        let duration = 99.0
        #endif
        _session = StateObject(wrappedValue: LiveSession(game: LiveMatch(
            human: human, knockout: knockout, seed: seed, duration: duration,
            difficulty: difficulty, bothTeams: bothTeams
        )))
    }

    private var game: LiveMatch { session.game }
    private func team(_ side: MatchSide) -> Team { side == .home ? home : away }

    var body: some View {
        GeometryReader { geo in
            let scale = max(0.66, min(1.18, geo.size.width / 1140, geo.size.height / 785))
            ZStack {
                LivePlayfield(frames: session.frames, session: session, kits: kits, scale: scale)
                    .accessibilityHidden(session.paused || game.phase == .final)
                if benchOpen {
                    Color.black.opacity(0.76)
                    MatchBench(home: home, away: away, changes: game.changes, time: game.elapsed,
                               close: closeBench, confirm: replace, side: game.human,
                               live: game, speaks: session.sound)
                        .accessibilityAddTraits(.isModal)
                } else if session.paused {
                    pauseMenu
                } else if let report = MatchReport(game: game, home: home, away: away) {
                    result(report, scale: scale)
                } else {
                    VStack(spacing: 0) {
                        header(scale)
                        if game.phase == .penalties {
                            penaltyControls(scale)
                        } else {
                            if !game.easy && game.cardNotice == nil { callout }
                            Spacer(minLength: 0)
                            if game.inPlay {
                                LiveControls(session: session, scale: scale)
                            }
                        }
                    }
                    if let swap, game.inPlay {
                        swapSignal(swap)
                            .offset(y: -geo.size.height * 0.32)
                            .allowsHitTesting(false)
                            .task(id: swap.id) {
                                try? await Task.sleep(nanoseconds: 1_450_000_000)
                                if !Task.isCancelled && self.swap?.id == swap.id { self.swap = nil }
                            }
                    }
                    if let notice = game.cardNotice {
                        let player = game.players[notice.slot]
                        FoulCardView(card: notice.card, team: team(player.side),
                                     kit: player.side == .home ? kits.0 : kits.1,
                                     role: player.role, scale: scale, reduced: reduceMotion)
                    }
                    if case .goal(let side) = game.phase {
                        goal(side, scale: scale)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .background(Stadium.ink)
        .foregroundStyle(.white)
        .persistentSystemOverlays(.hidden)
        .onAppear { session.start() }
        .onDisappear { session.stop() }
        .onChange(of: phase) { value in
            if value != .active { benchOpen = false; swap = nil; session.pause() }
        }
    }

    private func header(_ scale: CGFloat) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 10 * scale) {
                teamScore(.home, scale)
                HStack(spacing: 9 * scale) {
                    Text("\(game.homeGoals)")
                    Text("–").opacity(0.55)
                    Text("\(game.awayGoals)")
                }
                .font(Stadium.type(29 * scale)).monospacedDigit()
                .padding(.horizontal, 15 * scale).frame(height: 48 * scale)
                .foregroundStyle(Stadium.ink).background(.white, in: RoundedRectangle(cornerRadius: 10))
                teamScore(.away, scale)
                Rectangle().fill(.white.opacity(0.28)).frame(width: 1, height: 30 * scale)
                Text("\(game.minute)′").font(Stadium.type(22 * scale)).monospacedDigit()
                    .frame(minWidth: 46 * scale)
            }
            .padding(.horizontal, 13).frame(height: max(60, 76 * scale))
            .background(Stadium.ink.opacity(0.94), in: RoundedRectangle(cornerRadius: 17))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(home.name) \(game.homeGoals), \(away.name) \(game.awayGoals)")
            .accessibilityValue(game.bothTeams ? "Minuto \(game.minute), \(team(game.human).short)" : "Minuto \(game.minute)")
            .accessibilityHint(cardSummary(.home) + ". " + cardSummary(.away) + ". Controlás a \(team(game.human).name)")
            .accessibilityIdentifier("live.score")
            Spacer(minLength: 4)
            if !game.easy && game.phase != .penalties {
                HStack(spacing: 10) {
                    if game.human == .away { Image(systemName: "arrow.left") }
                    Text("ARCO RIVAL")
                    if game.human == .home { Image(systemName: "arrow.right") }
                }
                .font(Stadium.type(15 * scale)).foregroundStyle(Stadium.lime)
                .padding(.horizontal, 16).frame(height: max(36, 42 * scale))
                .background(Stadium.ink.opacity(0.75), in: Capsule())
            }
            if game.inPlay {
                Button {
                    guard session.canPlay else { return }
                    swap = nil
                    session.pause()
                    benchOpen = true
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 25, weight: .black))
                        .frame(width: max(56, 62 * scale), height: max(56, 62 * scale))
                        .foregroundStyle(Stadium.lime)
                        .background(Stadium.ink.opacity(0.94), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.45), lineWidth: 1.5))
                }
                .buttonStyle(.plain).accessibilityLabel("Cambiar jugadores").accessibilityIdentifier("live.bench")
            }
            Button { session.pause() } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 23, weight: .black))
                    .frame(width: max(56, 62 * scale), height: max(56, 62 * scale))
                    .foregroundStyle(.white)
                    .background(Stadium.ink.opacity(0.89), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.45), lineWidth: 1.5))
            }
            .buttonStyle(.plain).accessibilityLabel("Pausar partido").accessibilityIdentifier("live.pause")
        }
        .padding(.horizontal, 22 * scale).padding(.top, 18 * scale)
    }

    private func closeBench() {
        benchOpen = false
        if phase == .active { session.resume() }
    }

    private func replace(_ side: MatchSide, _ role: Int, _ reserve: Int) {
        let old = (side == .home ? kits.0 : kits.1).number(for: role)
        guard session.substitute(team(side), side: side, role: role, reserve: reserve) else { return }
        kits = MatchKitStyle.pair(home: home, away: away, changes: game.changes, at: game.elapsed)
        let new = (side == .home ? kits.0 : kits.1).number(for: role)
        closeBench()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
            swap = Swap(side: side, outgoing: old, incoming: new)
        }
    }

    private func swapSignal(_ change: Swap) -> some View {
        HStack(spacing: 16) {
            FootballBadge(crest: team(change.side).crest, size: 36)
            Label(String(change.outgoing), systemImage: "arrow.down").foregroundStyle(.yellow)
                .transition(.move(edge: .top).combined(with: .opacity))
            Label(String(change.incoming), systemImage: "arrow.up").foregroundStyle(Stadium.lime)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .font(Stadium.type(26)).padding(12)
        .background(Stadium.ink.opacity(0.95), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(team(change.side).name), sale \(change.outgoing), entra \(change.incoming)")
        .accessibilityIdentifier("live.swap")
    }

    private func cardSummary(_ side: MatchSide) -> String {
        let counts = game.totals(side)
        return "\(team(side).short) \(counts.yellow) amarillas, \(counts.red) expulsados"
    }

    private func teamScore(_ side: MatchSide, _ scale: CGFloat) -> some View {
        let counts = game.totals(side)
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                if side == .home { FootballBadge(crest: home.crest, size: 32 * scale) }
                abbreviation(side, scale)
                if side == .away { FootballBadge(crest: away.crest, size: 32 * scale) }
            }
            HStack(spacing: 12) {
                count(counts.yellow, red: false, scale: scale)
                count(counts.red, red: true, scale: scale)
            }
        }
    }

    private func count(_ value: Int, red: Bool, scale: CGFloat) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(red ? Color(red: 1, green: 0.3, blue: 0.32) : Color.yellow)
                .frame(width: 12, height: 16)
                .overlay {
                    if red { Image(systemName: "xmark").font(Stadium.type(11)).foregroundStyle(Stadium.ink) }
                }
            Text(String(value)).font(Stadium.type(max(15, 18 * scale))).monospacedDigit()
                .frame(width: red ? 14 : 26)
                .id(value)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: value)
    }

    private func abbreviation(_ side: MatchSide, _ scale: CGFloat) -> some View {
        let label = team(side).short.uppercased()
        return Text(label)
            .font(Stadium.type(20 * scale))
            .lineLimit(1).minimumScaleFactor(0.58)
            .frame(maxWidth: min(100, max(45, Double(label.count)*15)) * scale)
            .foregroundStyle(side == game.human ? Stadium.lime : Color.white)
            .overlay(alignment: .bottom) {
                if side == game.human {
                    Capsule().fill(Stadium.lime).frame(height: 4).offset(y: 7)
                }
            }
    }

    @ViewBuilder private var callout: some View {
        switch game.phase {
        case .ready(let kind), .out(let kind):
            let ours = game.restartSide == game.human
            let title = kind == .kickoff && game.elapsed == 0 ? "MOVETE O TOCÁ PASE" :
                kind.title + "  ·  " + (ours ? "TU EQUIPO" : team(game.restartSide).short.uppercased())
            HStack(spacing: 10) {
                Image(systemName: ours ? "gamecontroller.fill" : "sportscourt.fill")
                Text(title)
                if ours && (kind == .corner || kind == .touchline) { Text("·  PASE O HUECO") }
            }
            .font(Stadium.type(16)).foregroundStyle(ours ? Stadium.lime : Color.white)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .background(Stadium.ink.opacity(0.89), in: Capsule()).padding(.top, 18)
            .allowsHitTesting(false)
        case .playing where session.showNotice:
            Text(game.event == .save ? "¡ATAJÓ!" : game.event == .post ? "¡PALO!" : "¡BLOQUEO!")
                .font(Stadium.headline(27)).padding(.horizontal, 18).padding(.vertical, 6)
                .background(Stadium.ink.opacity(0.85), in: Capsule()).padding(.top, 18)
                .allowsHitTesting(false)
        default: EmptyView()
        }
    }

    private func goal(_ side: MatchSide, scale: CGFloat) -> some View {
        HStack(spacing: 24) {
            FootballBadge(crest: team(side).crest, size: 84 * scale)
            VStack(alignment: .leading, spacing: 0) {
                Text("¡GOL!").font(Stadium.headline(72 * scale)).foregroundStyle(Stadium.lime)
                Text(team(side).name.uppercased()).font(Stadium.type(22 * scale))
            }
        }
        .padding(.vertical, 18).padding(.horizontal, 34)
        .background(Stadium.ink.opacity(0.93), in: RoundedRectangle(cornerRadius: 26))
        .offset(y: 112 * scale).allowsHitTesting(false)
    }

    private func penaltyControls(_ scale: CGFloat) -> some View {
        let p = game.penalties
        let side = p.pending?.side ?? p.next
        let shoot = side == game.human
        let resolved = p.pending != nil && p.animation >= MatchPresentation.shotImpactProgress
        return VStack(spacing: 10) {
            HStack(spacing: 15) {
                Text("PENALES").foregroundStyle(Stadium.lime)
                Text("\(home.short.uppercased())   \(p.home) – \(p.away)   \(away.short.uppercased())")
            }
            .font(Stadium.type(max(17, 23 * scale)))
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(Stadium.ink.opacity(0.91), in: Capsule())
            .accessibilityIdentifier("live.penaltyScore")
            Spacer()
            if resolved {
                Text(p.pending?.goal == true ? "¡GOL!" : "¡ATAJÓ!")
                    .font(Stadium.headline(47 * scale)).padding(.horizontal, 28).padding(.vertical, 12)
                    .foregroundStyle(Stadium.lime).background(Stadium.ink.opacity(0.9), in: Capsule())
            } else if p.pending == nil {
                HStack(spacing: 8) {
                    Image(systemName: shoot ? "soccerball" : "hand.raised.fill")
                        .accessibilityHidden(true)
                    Text(shoot ? "PATEÁ" : "ATAJÁ")
                }
                .font(Stadium.headline(41 * scale))
                .shadow(color: .black, radius: 3, y: 2)
                HStack(spacing: 16 * scale) {
                    zone(.left, "IZQUIERDA", "arrow.up.left", scale)
                    zone(.center, "CENTRO", "arrow.up", scale)
                    zone(.right, "DERECHA", "arrow.up.right", scale)
                }.frame(maxWidth: 700 * scale)
            }
        }
        .padding(.top, 5).padding(.bottom, 38 * scale)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [.clear, .clear, Stadium.ink.opacity(0.75)],
                                   startPoint: .top, endPoint: .bottom))
    }

    private func zone(_ zone: LivePenalties.Zone, _ name: String, _ icon: String, _ scale: CGFloat) -> some View {
        Button { session.penalty(zone) } label: {
            Image(systemName: icon).font(.system(size: 40, weight: .black))
                .accessibilityLabel(name)
        }
            .buttonStyle(StadiumButton(primary: true, height: max(80, 96 * scale), expand: true))
            .accessibilityIdentifier("live.penalty.\(zone.rawValue)")
    }

    private var pauseMenu: some View {
        ZStack {
            Stadium.ink.opacity(0.81)
            HStack(spacing: 18) {
                if !confirming && !game.easy && game.phase != .penalties {
                    LiveControlGuide()
                }
                pauseActions
            }
            .padding(.horizontal, 28)
        }
    }

    private var pauseActions: some View {
        VStack(spacing: 16) {
            Text(confirming ? "¿SALÍS DEL PARTIDO?" : "PAUSA").font(Stadium.headline(50))
            if confirming {
                Text(friendly ? "SE PIERDE EL RESULTADO DE ESTE PARTIDO." : "EL PARTIDO QUEDA PENDIENTE EN EL TORNEO.")
                    .font(Stadium.type(18, .bold)).multilineTextAlignment(.center).padding(.bottom, 14)
                Button { confirming = false } label: { Label("VOLVER", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(StadiumButton(primary: true, expand: true))
                Button(action: exit) { Label("SALIR SIN GUARDAR", systemImage: "rectangle.portrait.and.arrow.right") }
                    .buttonStyle(StadiumButton(expand: true)).accessibilityIdentifier("live.discard")
            } else {
                Text("\(home.short)  \(game.homeGoals) – \(game.awayGoals)  \(away.short)   ·   \(game.minute)′")
                    .font(Stadium.type(21)).foregroundStyle(Stadium.ice)
                Button { session.resume() } label: { Label("SEGUIR", systemImage: "play.fill") }
                    .buttonStyle(StadiumButton(primary: true, expand: true)).accessibilityIdentifier("live.resume")
                Button { session.toggleSound() } label: {
                    Label(session.sound ? "SILENCIAR" : "ACTIVAR SONIDO",
                          systemImage: session.sound ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }.buttonStyle(StadiumButton(expand: true)).accessibilityIdentifier("live.sound")
                Button { confirming = true } label: { Label("SALIR", systemImage: "xmark") }
                    .buttonStyle(StadiumButton(expand: true)).accessibilityIdentifier("live.exit")
            }
        }
        .frame(maxWidth: 425)
        .padding(38)
        .background(Stadium.ink, in: RoundedRectangle(cornerRadius: 34))
        .overlay(RoundedRectangle(cornerRadius: 34).stroke(Stadium.line))
    }

    private var resultTitle: String {
        guard let winner = game.winner else { return "EMPATE" }
        if game.bothTeams { return "GANÓ " + team(winner).short.uppercased() }
        return winner == game.human ? "¡GANASTE!" : "GANÓ EL RIVAL"
    }

    private func result(_ report: MatchReport, scale: CGFloat) -> some View {
        ZStack {
            Stadium.ink.opacity(0.85)
            VStack(spacing: 22 * scale) {
                Text("FINAL DEL PARTIDO").tracking(3).font(Stadium.type(17 * scale)).foregroundStyle(Stadium.ice)
                Text(resultTitle)
                    .font(Stadium.headline(63 * scale)).foregroundStyle(Stadium.lime)
                HStack(alignment: .center, spacing: 20 * scale) {
                    resultSide(home, scale: scale)
                    Text("\(report.homeGoals) – \(report.awayGoals)").font(Stadium.headline(94 * scale))
                        .lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("live.finalScore")
                    resultSide(away, scale: scale)
                }
                if let goals = report.penalties {
                    Text("PENALES   \(goals.home) – \(goals.away)").font(Stadium.type(26 * scale))
                        .foregroundStyle(Stadium.ice).accessibilityIdentifier("live.finalPenalties")
                }
                HStack(spacing: 16) {
                    if friendly {
                        Button(action: replay) { Label("REVANCHA", systemImage: "arrow.clockwise") }
                            .buttonStyle(StadiumButton()).accessibilityIdentifier("live.replay")
                    }
                    Button { finish(report) } label: {
                        Label(friendly ? "VOLVER A LA PREVIA" : "VOLVER AL TORNEO", systemImage: "checkmark")
                    }.buttonStyle(StadiumButton(primary: true)).accessibilityIdentifier("live.finish")
                }.padding(.top, 16 * scale)
            }
        }
    }

    private func resultSide(_ team: Team, scale: CGFloat) -> some View {
        VStack(spacing: 14) {
            FootballBadge(crest: team.crest, size: 110 * scale)
            Text(team.name.uppercased()).font(Stadium.type(23 * scale)).lineLimit(1).minimumScaleFactor(0.6)
        }.frame(width: 242 * scale)
    }
}

/// One non-interactive referee signal. The shirt uses the kit and roster
/// number from this match, even when the visitor plays in their home strip.
struct FoulCardView: View {
    let card: LiveCard
    let team: Team
    let kit: MatchKitStyle
    let role: Int
    let scale: CGFloat
    let reduced: Bool
    @State private var appeared = false

    private func signal(yellow: Bool, width: CGFloat) -> some View {
        let color = yellow ? Color.yellow : Color(red: 1, green: 0.22, blue: 0.23)
        return RoundedRectangle(cornerRadius: width * 0.11, style: .continuous)
            .fill(color)
            .overlay {
                Image(systemName: yellow ? "exclamationmark.triangle.fill" : "rectangle.portrait.and.arrow.right")
                    .resizable().scaledToFit().frame(width: width * 0.72)
                    .foregroundStyle(Stadium.ink)
            }
            .frame(width: width, height: width * 1.4)
    }

    var body: some View {
        let number = kit.number(for: role)
        HStack(spacing: 16 * scale) {
            ShirtView(team: team, kit: kit.isHomeKit ? "home" : "away",
                      size: 120 * scale, mode: .color, matchNumber: number)
            if card == .secondYellow {
                HStack(spacing: 8 * scale) {
                    signal(yellow: true, width: 48 * scale)
                    signal(yellow: true, width: 48 * scale)
                }
                Image(systemName: "arrow.right").font(.largeTitle.bold()).foregroundStyle(.white)
            }
            signal(yellow: card == .yellow, width: 112 * scale)
        }
        .padding(24 * scale)
        .background(Stadium.ink.opacity(0.96), in: RoundedRectangle(cornerRadius: 24 * scale))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
        .scaleEffect(appeared || reduced ? 1 : 0.88)
        .onAppear { withAnimation(reduced ? nil : .easeOut(duration: 0.16)) { appeared = true } }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(team.name), número \(number). \(card.description)")
        .accessibilityIdentifier("live.card")
    }
}
