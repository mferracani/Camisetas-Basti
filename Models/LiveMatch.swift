import Foundation

/// Coordinates in metres, x positive to the right and y towards the near touchline.
typealias FieldVector = SIMD2<Double>

extension FieldVector {
    var length: Double { hypot(x, y) }
    var unit: Self { length > 0.00001 ? self / length : .zero }
    func dot(_ v: Self) -> Double { x * v.x + y * v.y }
    func limited(_ limit: Double) -> Self { length > limit ? unit * limit : self }
    func onField(margin: Double = 0) -> Self {
        Self(Swift.max(margin, Swift.min(105 - margin, x)), Swift.max(margin, Swift.min(68 - margin, y)))
    }
    var point: PitchPoint { PitchPoint(x: x / 105, y: y / 68) }
}

extension MatchSide {
    var offset: Int { self == .home ? 0 : 11 }
    var fieldSlots: Range<Int> { (offset + 1)..<(offset + 11) }
    var forward: FieldVector { FieldVector(attackDirection, 0) }
    var targetX: Double { self == .home ? 105 : 0 }
    func depth(_ x: Double) -> Double { self == .home ? x : 105 - x }
}

enum LiveCard: Equatable {
    case yellow, secondYellow, red

    var duration: Double { self == .secondYellow ? 2.2 : 1.65 }
    var description: String {
        switch self {
        case .yellow: return "Amarilla, cuidado"
        case .secondYellow: return "Dos amarillas, roja, sale de la cancha"
        case .red: return "Roja, sale de la cancha"
        }
    }
}

struct CardNotice: Equatable {
    let slot: Int
    let card: LiveCard
}

struct LivePlayer {
    let slot: Int
    var position: FieldVector
    var velocity = FieldVector.zero
    var facing: FieldVector
    var heading: Double
    var stride = 0.0
    var turn = 0.0
    var challenge = 0.0
    var kick = 0.0
    var dive = 0.0
    var diveSign = 1.0
    var sanction: LiveCard?
    var active: Bool { sanction == nil || sanction == .yellow }
    var runUntil = 0.0
    var side: MatchSide { slot < 11 ? .home : .away }
    var role: Int { slot % 11 }
    var keeper: Bool { role == 0 }
    var ref: MatchPlayerRef { MatchPlayerRef(side: side, index: role) }
}

struct LiveBall {
    var position: FieldVector
    var velocity = FieldVector.zero
    var height = 0.0
    var lift = 0.0
    var spin = 0.0
    var owner: Int?
    var lastTouch: Int
    var receiver: Int?
    var shot = false
    var flight = 0.0
}

enum LiveRestart: Equatable {
    case kickoff, touchline, corner, goalKick, freeKick, penalty, indirect
    var pauseDuration: Double {
        switch self {
        case .indirect: return 1.55
        case .freeKick, .penalty: return 1
        default: return 0.72
        }
    }

    var title: String {
        switch self {
        case .freeKick: return "TIRO LIBRE"
        case .penalty: return "PENAL"
        case .indirect: return "OFFSIDE"
        case .kickoff: return "SAQUE DEL MEDIO"
        case .touchline: return "LATERAL"
        case .corner: return "CÓRNER"
        case .goalKick: return "SAQUE DE ARCO"
        }
    }
}

enum LivePhase: Equatable {
    case ready(LiveRestart), playing, out(LiveRestart), goal(MatchSide), penalties, final
}

enum LiveAction: Equatable {
    case pass, through, shoot, tackle, change
}

struct LiveInput {
    var stick = FieldVector.zero
    var sprint = false
    var press = false
}

struct LiveRandom {
    var seed: UInt64
    mutating func fraction() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 11) / 9007199254740992
    }
}

struct LivePenalties {
    enum Zone: Int, CaseIterable { case left = -1, center = 0, right = 1 }
    struct Kick {
        let side: MatchSide
        let aim, keeper: Zone
        var goal: Bool { aim != keeper }
    }

    private(set) var kicks: [Kick] = []
    private(set) var pending: Kick?
    private(set) var animation = 0.0
    private(set) var home = 0
    private(set) var away = 0
    var next: MatchSide { kicks.count.isMultiple(of: 2) ? .home : .away }
    var winner: MatchSide? {
        let n = kicks.count
        if n < 10 {
            if home > away + 5 - n / 2 { return .home }
            if away > home + 5 - (n + 1) / 2 { return .away }
        } else if n.isMultiple(of: 2), home != away {
            return home > away ? .home : .away
        }
        return nil
    }

    mutating func choose(_ zone: Zone, human: MatchSide, opponent: Zone) {
        guard pending == nil, winner == nil else { return }
        pending = Kick(side: next, aim: next == human ? zone : opponent, keeper: next == human ? opponent : zone)
        animation = 0
    }

    /// Return the outcome once, at the same impact as the penalty camera.
    mutating func update(_ dt: Double) -> Bool? {
        guard let kick = pending else { return nil }
        let old = animation
        animation = min(1, animation + dt / 2.35)
        if old < MatchPresentation.shotImpactProgress, animation >= MatchPresentation.shotImpactProgress {
            kicks.append(kick)
            if kick.goal {
                if kick.side == .home { home += 1 } else { away += 1 }
            }
            return kick.goal
        }
        if animation >= 1 { pending = nil }
        return nil
    }
}

/// Deliberately separate from MatchSimulation. No timeline, future result or
/// forced scoring chances exist for a live match.
struct LiveMatch {
    enum Event: Equatable { case kick, stoppage, goal, save, turnover, block, post }
    static let step = 1.0 / 60
    static let center = FieldVector(52.5, 34)
    static let halfGoal = 3.66
    enum Difficulty { case easy, normal }
    let difficulty: Difficulty
    let bothTeams: Bool
    var easy: Bool { difficulty == .easy }
    private(set) var human: MatchSide
    let knockout: Bool
    let duration: Double
    var rng: LiveRandom
    var cardRandom: LiveRandom
    var cardNotice: CardNotice?
    private(set) var changes = MatchChanges()
    struct Booking {
        let side: MatchSide
        let rosterIndex: Int
        let card: LiveCard
    }
    private(set) var bookings = [Booking]()

    func identity(_ slot: Int) -> Int {
        let player = players[slot]
        return changes.history.last { $0.side == player.side && $0.slot == player.role }?.substitute ?? player.role
    }

    mutating func record(_ card: LiveCard, forSlot slot: Int) {
        bookings.append(Booking(side: players[slot].side, rosterIndex: identity(slot), card: card))
        players[slot].sanction = card
        cardNotice = CardNotice(slot: slot, card: card)
    }

    func totals(_ side: MatchSide) -> (yellow: Int, red: Int) {
        var result = (yellow: 0, red: 0)
        for entry in bookings where entry.side == side {
            if entry.card != .red { result.yellow += 1 }
            if entry.card != .yellow { result.red += 1 }
        }
        return result
    }

    // A tactical slot, including its position and ball references, stays put.
    mutating func substitute(_ roster: [MatchFootballer], side: MatchSide, role: Int, reserve: Int) -> Bool {
        let slot = side.offset + role
        guard inPlay, bothTeams || side == human, (0..<11).contains(role),
              roster.count >= 11, players[slot].active,
              changes.replace(roster, side: side, slot: role, substitute: reserve, time: elapsed)
        else { return false }
        players[slot].sanction = nil
        clearControls()
        return true
    }
    var players: [LivePlayer]
    var ball: LiveBall
    var selected: Int
    var input = LiveInput()
    var phase = LivePhase.ready(.kickoff)
    var restartSide: MatchSide
    var restartSpot = center
    var elapsed = 0.0
    var phaseAge = 0.0
    var playTime = 0.0
    var possessionTime = 0.0
    var thinkIn = 0.0
    var cpuTarget = center
    var cpuPresser = 0
    var cpuLane = 0.0
    var pendingAction: (action: LiveAction, power: Double, expiry: Double)?
    var offside: OffsideFrame?
    var offender: Int?
    var indirectTaker: Int?
    var pursuit: (slot: Int, until: Double)?
    var penalties = LivePenalties()
    var goals = [MatchGoalEvent]()
    var homeGoals = 0
    var awayGoals = 0
    var event: Event = .stoppage
    var eventID = 0
    var lastEventTime = -10.0
    var sequence = 0
    var setPieceView: FieldVector?
    var cameraTarget = center
    var cameraLead = 0.0
    var lastScorer: Int?
    private var accumulator = 0.0

    var cpu: MatchSide { human.opponent }
    var minute: Int { min(90, max(1, Int(ceil(90 * elapsed / duration)))) }
    var winner: MatchSide? {
        if homeGoals == awayGoals { return penalties.winner }
        return homeGoals > awayGoals ? .home : .away
    }
    var attacking: Bool {
        if case .ready = phase { return restartSide == human }
        return bothTeams || players[ball.owner ?? ball.lastTouch].side == human
    }
    var inPlay: Bool {
        if case .ready = phase { return true }
        return phase == .playing
    }

    init(human: MatchSide, knockout: Bool, seed: UInt64 = .random(in: 1 ... UInt64.max), duration: Double = 99,
         difficulty: Difficulty = .normal, bothTeams: Bool = false) {
        self.difficulty = difficulty
        self.bothTeams = bothTeams
        self.human = human
        self.knockout = knockout
        self.duration = duration.isFinite ? max(0.5, duration) : 99
        rng = LiveRandom(seed: seed)
        cardRandom = LiveRandom(seed: seed ^ 0xCA4D)
        restartSide = human
        selected = human.offset + 9
        ball = LiveBall(position: Self.center, owner: selected, lastTouch: selected)
        players = (0..<22).map { slot in
            let team: MatchSide = slot < 11 ? .home : .away
            return LivePlayer(slot: slot, position: Self.center, facing: team.forward,
                              heading: team == .home ? 0 : .pi)
        }
        placeForRestart(.kickoff)
    }

    // A deflection changes lastTouch, but only a controlled ball changes hands.
    mutating func followPossession(_ side: MatchSide) {
        guard bothTeams, human != side else { return }
        human = side
        pendingAction = nil
        input.press = false
        cpuPresser = closest(to: ball.position, side: cpu)
    }

    mutating func signal(_ cue: Event) {
        eventID += 1
        event = cue
        lastEventTime = playTime
    }

    mutating func clearControls() {
        pursuit = nil
        sequence += 1
        input = LiveInput()
        pendingAction = nil
        accumulator = 0
    }

    mutating func advance(_ seconds: Double) {
        guard seconds.isFinite, seconds > 0, phase != .final else { return }
        accumulator += min(0.15, seconds)
        while accumulator + 1e-10 >= Self.step {
            accumulator -= Self.step
            tick(Self.step)
        }
    }

    private mutating func tick(_ dt: Double) {
        phaseAge += dt
        switch phase {
        case .final: return
        case .penalties:
            let previous = penalties.animation
            if let goal = penalties.update(dt) { signal(goal ? .goal : .save) }
            else if previous < 0.655, penalties.animation >= 0.655 { signal(.kick) }
            if penalties.pending == nil {
                if penalties.winner != nil { phase = .final }
                else { followPossession(penalties.next) }
            }
            return
        case .goal(let side):
            for i in [0, 11] { players[i].dive = max(0, players[i].dive - dt) }
            if phaseAge >= 1.65 {
                if elapsed >= duration - 0.000001 { endRegulation(); return; }
                restartSide = side.opponent
                restartSpot = Self.center
                placeForRestart(.kickoff)
            }
            return
        case .out(let kind):
            if kind == .touchline || kind == .corner || kind == .goalKick {
                ball.position += ball.velocity * dt
                ball.velocity *= exp(-dt * 5)
                ball.height = max(0, ball.height + ball.lift * dt)
                ball.lift -= dt * 9.81
                cameraTarget += (ball.position - cameraTarget) * (1 - exp(-dt * 5))
            }
            if phaseAge >= (cardNotice?.card.duration ?? kind.pauseDuration) { placeForRestart(kind) }
            return
        case .ready(let kind):
            if restartSide == human {
                if (kind == .kickoff || kind == .goalKick), input.stick.length > 0.05 {
                    beginPlay()
                } else { return }
            } else {
                guard phaseAge > 0.82 else { return }
                beginPlay()
                cpuRestart(kind)
            }
        case .playing: break
        }

        if phaseAge >= 0.3 { setPieceView = nil }
        playTime += dt
        elapsed = min(duration, elapsed + dt)
        possessionTime += dt
        if elapsed >= duration - 0.000001, !ball.shot || ball.flight > 3 {
            endRegulation()
            return
        }
        if let pendingAction {
            if pendingAction.expiry < playTime { self.pendingAction = nil }
            else if ball.owner == selected {
                self.pendingAction = nil
                perform(pendingAction.action, power: pendingAction.power)
            }
        }
        updateTactics(dt)
        movePlayers(dt)
        if let pursuit {
            let d = (players[pursuit.slot].position - ball.position).length
            if ball.owner == nil || playTime >= pursuit.until { self.pursuit = nil }
            else if d <= 2.05 || (players[pursuit.slot].position - players[selected].position).length < 1.62 {
                self.pursuit = nil
                attemptTackle(pursuit.slot, commanded: true)
                if phase != .playing { return }
            }
        }
        moveBall(dt)
        let side = bothTeams ? human : players[ball.owner ?? ball.lastTouch].side
        cameraLead += (side.attackDirection * 3 - cameraLead) * (1 - exp(-dt * 3.6))
        let subject = ball.position + (ball.velocity * 0.15).limited(4.5)
        cameraTarget += (subject - cameraTarget) * (1 - exp(-dt * 6.5))
        if elapsed >= duration - 0.000001, !ball.shot, phase != .goal(.home), phase != .goal(.away) {
            endRegulation()
        }
    }

    mutating func beginPlay() {
        phase = .playing
        phaseAge = 0
        signal(.stoppage)
    }

    mutating func endRegulation() {
        phase = knockout && homeGoals == awayGoals ? .penalties : .final
        if phase == .penalties { followPossession(penalties.next) }
        elapsed = duration
        phaseAge = 0
        clearControls()
        signal(.stoppage)
    }

    mutating func penalty(_ zone: LivePenalties.Zone) {
        guard phase == .penalties, penalties.pending == nil, penalties.winner == nil else { return }
        let randomZone = LivePenalties.Zone.allCases[Int(rng.fraction() * 3)]
        penalties.choose(zone, human: human, opponent: randomZone)
    }

    mutating func chooseDefender(_ slot: Int) {
        guard phase == .playing, !attacking, human.fieldSlots.contains(slot), players[slot].active else { return }
        selected = slot
    }

    mutating func perform(_ action: LiveAction, power: Double = 0) {
        guard inPlay else { return }
        if action == .change {
            guard !attacking else { return }
            let nearest = closest(to: ball.position, side: human, excluding: selected)
            chooseDefender(nearest)
            return
        }
        if action == .tackle {
            if let slot = challenger {
                pursuit = (slot, playTime + 0.85)
                return
            }
            guard !attacking, phase == .playing else { return }
            attemptTackle(selected)
            return
        }
        guard attacking else { return }
        guard ball.owner == selected else {
            if ball.receiver == selected {
                pendingAction = (action, power, playTime + (easy ? 0.6 : 0.28))
            }
            return
        }
        let restart: LiveRestart?
        if case .ready(let kind) = phase {
            restart = kind
            beginPlay()
        } else { restart = nil }
        let direction = input.stick.length > 0.06 ? input.stick.unit : players[selected].facing
        let strength = min(1, max(0, power))
        if restart == .indirect { indirectTaker = selected }
        if restart == .penalty || (action == .shoot && restart != .touchline && restart != .indirect) {
            shoot(selected, aim: direction.y, power: strength)
        } else if restart == .kickoff, action == .pass, input.stick.length <= 0.06 {
            // With no direction at the centre spot, the short restart goes
            // to the player standing alongside the taker. Any stick wins.
            pass(selected, direction: direction, through: false, high: false,
                 restart: restart, requested: available(human, role: 6, excluding: selected))
        } else {
            pass(selected, direction: direction, through: action == .through,
                 high: action == .through && strength >= 0.4, restart: restart)
        }
    }
}
