import Foundation

struct MatchSimulation: Equatable {
    let result: MatchSimulationResult
    let beats: [MatchBeat]
}

struct MatchBeat: Equatable, Identifiable {
    let id: Int
    let startProgress: Double
    let endProgress: Double
    let action: MatchAction
    let possessionBefore: MatchSide
    let possessionAfter: MatchSide
    let ballStart: PitchPoint
    let ballEnd: PitchPoint
    let homeStartPositions: [PitchPoint]
    let homeEndPositions: [PitchPoint]
    let awayStartPositions: [PitchPoint]
    let awayEndPositions: [PitchPoint]
    var setPiece: MatchSetPiece? = nil
    var playPattern: MatchPlayPattern? = nil

    func localProgress(at matchProgress: Double) -> Double {
        guard endProgress > startProgress else { return 1 }
        return min(1, max(0, (matchProgress - startProgress) / (endProgress - startProgress)))
    }

    func playerPositions(
        for side: MatchSide,
        progress: Double,
        protectedIndex: Int?
    ) -> [PitchPoint] {
        let start = side == .home ? homeStartPositions : awayStartPositions
        let end = side == .home ? homeEndPositions : awayEndPositions
        let interpolated = zip(start, end).map {
            $0.interpolated(to: $1, progress: progress)
        }
        return MatchPitchLayout.resolvedPositions(
            interpolated,
            protectedIndex: protectedIndex
        )
    }
}

struct PitchPoint: Equatable {
    let x: Double
    let y: Double

    static let center = PitchPoint(x: 0.5, y: 0.5)

    func interpolated(to other: PitchPoint, progress: Double) -> PitchPoint {
        PitchPoint(
            x: x + (other.x - x) * progress,
            y: y + (other.y - y) * progress
        )
    }

    func moved(x deltaX: Double, y deltaY: Double = 0) -> PitchPoint {
        PitchPoint(x: x + deltaX, y: y + deltaY).clampedToPitch()
    }

    func clampedToPitch() -> PitchPoint {
        PitchPoint(
            x: min(1.04, max(-0.04, x)),
            y: min(0.86, max(0.14, y))
        )
    }

    func distance(to other: PitchPoint) -> Double {
        hypot(other.x - x, other.y - y)
    }
}

enum MatchPitchLayout {
    static let aspectRatio = 1.72
    // The jersey marker is compact, so this keeps a readable separation without
    // forcing players into visibly artificial positions near the touchline.
    static let minimumVisualDistance = 0.038

    static func visualDistance(_ first: PitchPoint, _ second: PitchPoint) -> Double {
        hypot(second.x - first.x, (second.y - first.y) / aspectRatio)
    }

    static func resolvedPositions(
        _ source: [PitchPoint],
        protectedIndex: Int?
    ) -> [PitchPoint] {
        var positions = source.map(clampedPlayerPoint)

        // Interpolated paths can create a brief three-player cluster even when
        // both endpoints are clear. With 11 players, correcting one pair can
        // affect a pair already visited, so let the solver converge instead of
        // cutting it off at the old fixed number of passes.
        for iteration in 0..<max(24, positions.count * positions.count) {
            var adjustedPair = false

            for firstIndex in positions.indices {
                for secondIndex in positions.indices where secondIndex > firstIndex {
                    let first = positions[firstIndex]
                    let second = positions[secondIndex]
                    let deltaX = second.x - first.x
                    let scaledDeltaY = (second.y - first.y) / aspectRatio
                    let distance = hypot(deltaX, scaledDeltaY)
                    guard distance < minimumVisualDistance else { continue }

                    adjustedPair = true
                    let direction: (x: Double, y: Double)
                    if distance > 0.000_001 {
                        direction = (deltaX / distance, scaledDeltaY / distance)
                    } else {
                        let sign = (firstIndex + secondIndex + iteration).isMultiple(of: 2) ? 1.0 : -1.0
                        direction = (0.32 * sign, 0.947)
                    }

                    // Numerical clearance only. A visible 0.0005 kick every time
                    // a pair entered the solver made otherwise smooth runs twitch.
                    let correction = minimumVisualDistance - distance + 0.000_001
                    let firstIsProtected = firstIndex == protectedIndex
                    let secondIsProtected = secondIndex == protectedIndex
                    let firstShare = firstIsProtected ? 0 : (secondIsProtected ? 1 : 0.5)
                    let secondShare = secondIsProtected ? 0 : (firstIsProtected ? 1 : 0.5)

                    positions[firstIndex] = clampedPlayerPoint(
                        PitchPoint(
                            x: first.x - direction.x * correction * firstShare,
                            y: first.y - direction.y * correction * firstShare * aspectRatio
                        )
                    )
                    positions[secondIndex] = clampedPlayerPoint(
                        PitchPoint(
                            x: second.x + direction.x * correction * secondShare,
                            y: second.y + direction.y * correction * secondShare * aspectRatio
                        )
                    )
                }
            }

            if !adjustedPair { break }
        }

        return positions
    }

    private static func clampedPlayerPoint(_ point: PitchPoint) -> PitchPoint {
        PitchPoint(
            x: min(0.96, max(0.04, point.x)),
            y: min(0.84, max(0.16, point.y))
        )
    }
}

struct MatchPlayerRef: Equatable {
    let side: MatchSide
    let index: Int
}

enum MatchShotOutcome: Equatable, Hashable {
    case goal
    case saved
    case wide
    case blocked
}

enum MatchSetPiece: Equatable, Hashable {
    case freeKick
    case penalty
}

/// Intent shared by a short sequence; positions, not this label, realize the play.
enum MatchPlayPattern: CaseIterable {
    case oneTwo, throughBall, switchPlay, wideCross, dribble, counterattack
}

enum MatchRestartReason: Equatable {
    case kickoffAfterGoal
    case goalkeeperPossession
    case goalKick
    case clearance
}

enum MatchAction: Equatable {
    case kickoff(from: MatchPlayerRef, to: MatchPlayerRef)
    case carry(player: MatchPlayerRef)
    case pass(from: MatchPlayerRef, to: MatchPlayerRef)
    case cross(from: MatchPlayerRef, to: MatchPlayerRef)
    case pressure(carrier: MatchPlayerRef, defender: MatchPlayerRef)
    case duel(carrier: MatchPlayerRef, defender: MatchPlayerRef, retained: Bool)
    case interception(passer: MatchPlayerRef, intendedReceiver: MatchPlayerRef, defender: MatchPlayerRef)
    case tackle(carrier: MatchPlayerRef, defender: MatchPlayerRef)
    case foul(carrier: MatchPlayerRef, defender: MatchPlayerRef)
    case setPieceSetup(taker: MatchPlayerRef, kind: MatchSetPiece)
    case shot(shooter: MatchPlayerRef, outcome: MatchShotOutcome)
    case restart(from: MatchPlayerRef, to: MatchPlayerRef, reason: MatchRestartReason)
    case finalWhistle(possession: MatchSide)
}

extension MatchAction {
    var shotOutcome: MatchShotOutcome? {
        guard case let .shot(_, outcome) = self else { return nil }
        return outcome
    }

    var primaryPlayer: MatchPlayerRef? {
        switch self {
        case let .kickoff(from, _), let .pass(from, _), let .cross(from, _), let .restart(from, _, _): return from
        case let .carry(player): return player
        case let .pressure(carrier, _), let .duel(carrier, _, _), let .tackle(carrier, _), let .foul(carrier, _): return carrier
        case let .setPieceSetup(taker, _): return taker
        case let .interception(passer, _, _): return passer
        case let .shot(shooter, _): return shooter
        case .finalWhistle: return nil
        }
    }

    var receiver: MatchPlayerRef? {
        switch self {
        case let .kickoff(_, to), let .pass(_, to), let .cross(_, to), let .restart(_, to, _): return to
        case let .interception(_, intendedReceiver, _): return intendedReceiver
        default: return nil
        }
    }

    var defender: MatchPlayerRef? {
        switch self {
        case let .pressure(_, defender), let .duel(_, defender, _), let .tackle(_, defender), let .foul(_, defender): return defender
        case let .interception(_, _, defender): return defender
        default: return nil
        }
    }

    var isPass: Bool {
        switch self {
        case .pass, .cross: return true
        default: return false
        }
    }

    var isCross: Bool {
        if case .cross = self { return true }
        return false
    }

    var isShot: Bool {
        if case .shot = self { return true }
        return false
    }

    var isRestart: Bool {
        if case .restart = self { return true }
        return false
    }

    var endingBallOwner: MatchPlayerRef? {
        switch self {
        case let .kickoff(_, to), let .pass(_, to), let .cross(_, to), let .restart(_, to, _):
            return to
        case let .carry(player):
            return player
        case let .pressure(carrier, _), let .duel(carrier, _, _), let .foul(carrier, _):
            return carrier
        case let .interception(_, _, defender), let .tackle(_, defender):
            return defender
        case let .shot(shooter, outcome):
            switch outcome {
            case .saved:
                return MatchPlayerRef(side: shooter.side.opponent, index: 0)
            case .blocked:
                return MatchPlayerRef(side: shooter.side.opponent, index: 3)
            case .goal, .wide:
                return nil
            }
        case .setPieceSetup, .finalWhistle:
            return nil
        }
    }

    func ballOwner(at localProgress: Double) -> MatchPlayerRef? {
        switch self {
        case let .kickoff(from, to), let .pass(from, to), let .cross(from, to):
            if localProgress < 0.22 { return from }
            if localProgress > 0.84 { return to }
            return nil
        case let .carry(player):
            return player
        case let .pressure(carrier, _), let .duel(carrier, _, _), let .foul(carrier, _):
            return carrier
        case let .interception(passer, _, defender), let .tackle(passer, defender):
            if localProgress < 0.28 { return passer }
            if localProgress > 0.70 { return defender }
            return nil
        case let .shot(shooter, _):
            return localProgress < 0.30 ? shooter : nil
        case let .restart(from, to, _):
            if localProgress >= 0.42 && localProgress < 0.82 { return from }
            if localProgress > 0.88 { return to }
            return nil
        case .setPieceSetup, .finalWhistle:
            return nil
        }
    }

    var restartOrigin: PitchPoint? {
        guard case let .restart(from, _, reason) = self else { return nil }
        switch reason {
        case .kickoffAfterGoal:
            return .center
        case .goalkeeperPossession, .goalKick, .clearance:
            return MatchFormation.basePosition(for: from)
        }
    }
}

extension MatchSimulationFactory {
    static func makeSimulation(home: Team, away: Team) -> MatchSimulation {
        var rng = SystemRandomNumberGenerator()
        return makeSimulation(home: home, away: away, rng: &rng)
    }

    static func makeSimulation<R: RandomNumberGenerator>(
        home: Team,
        away: Team,
        rng: inout R
    ) -> MatchSimulation {
        let result = makeResult(home: home, away: away, rng: &rng)
        var builder = MatchTimelineBuilder(result: result, rng: rng)
        let beats = builder.build()
        rng = builder.rng
        return MatchSimulation(result: result, beats: beats)
    }
}

private struct MatchTimelineBuilder<R: RandomNumberGenerator> {
    var rng: R

    private let result: MatchSimulationResult
    private var possession: MatchSide = .home
    private var carrier = MatchPlayerRef(side: .home, index: 6)
    private var ball = PitchPoint.center
    private var homePositions = MatchFormation.positions(for: .home, possession: .home, ball: .center)
    private var awayPositions = MatchFormation.positions(for: .away, possession: .home, ball: .center)
    private var drafts: [DraftBeat] = []
    private var passIndex = 0
    private var recoveryIndex = 0
    private var playPattern: MatchPlayPattern? = nil
    private var patterns: [MatchPlayPattern] = []

    init(result: MatchSimulationResult, rng: R) {
        self.result = result
        self.rng = rng
    }

    mutating func build() -> [MatchBeat] {
        // Let either side start and either flank open. Derive the variation from
        // the draw we already have, keeping the result and the RNG stream intact.
        patterns = [.oneTwo, .wideCross].shuffled(using: &rng)
            + [.throughBall, .switchPlay, .dribble].shuffled(using: &rng)
        let plans = shotPlans()
        let side = plans.first?.side ?? .home
        let route = result.chanceEvents.first?.minute ?? 0
        addKickoff(side: side, route: route)
        addThirdPlayerCombination(side: side, route: route)
        let press = (route / 4).isMultiple(of: 2)
        addRecovery(winner: side.opponent, kind: press ? .interception : .tackle)
        addRecovery(winner: side, kind: press ? .tackle : .interception)

        for (index, shot) in plans.enumerated() {
            if possession != shot.side {
                addRecovery(
                    winner: shot.side,
                    kind: index.isMultiple(of: 2) ? .interception : .tackle
                )
            }
            let shooter: MatchPlayerRef
            if let kind = shot.setPiece {
                shooter = addSetPieceAttack(for: shot.side, kind: kind, sequenceIndex: index)
            } else {
                shooter = addAttackBuildUp(for: shot.side, sequenceIndex: index, shot: shot)
            }
            addShot(shot, preferredShooter: shooter)
            addRestart(after: shot)

            // The next attack already supplies its own build-up and recovery.
            // Extra filler exchanges consumed the same 90–110 second budget,
            // squeezing every purposeful run into an unnaturally short slot.
        }

        // A final short exchange prevents the animation from ending on a frozen restart.
        playPattern = nil
        addPassSequence(side: possession, count: 2, destination: nil)
        addFinalWhistle()
        return normalizedBeats()
    }

    private mutating func shotPlans() -> [ShotPlan] {
        var plans = result.chanceEvents.map { chance in
            ShotPlan(
                minute: Double(chance.minute),
                side: chance.side,
                outcome: shotOutcome(for: chance.outcome)
            )
        }

        if !plans.contains(where: { $0.outcome == .wide }) {
            plans.append(randomExtraShot(outcome: .wide, minuteRange: 14...76))
        }
        if !plans.contains(where: { $0.outcome == .saved }) {
            plans.append(randomExtraShot(outcome: .saved, minuteRange: 20...82))
        }
        plans.append(randomExtraShot(outcome: .blocked, minuteRange: 10...84))
        plans.sort { $0.minute < $1.minute }
        // Dress existing chances as set pieces: never create another goal or
        // change the already-decided score. Keep the second attack as a cross.
        let eligible = plans.indices.filter { $0 > 1 }
        if let freeKickIndex = eligible.randomElement(using: &rng) {
            plans[freeKickIndex].setPiece = .freeKick
        }
        let penaltyCandidates = eligible.filter {
            plans[$0].setPiece == nil && plans[$0].outcome != .blocked
        }
        if Double.random(in: 0..<1, using: &rng) < 0.35,
           let penaltyIndex = penaltyCandidates.randomElement(using: &rng) {
            plans[penaltyIndex].setPiece = .penalty
        }
        return plans
    }

    private mutating func randomExtraShot(outcome: MatchShotOutcome, minuteRange: ClosedRange<Int>) -> ShotPlan {
        ShotPlan(
            minute: Double(Int.random(in: minuteRange, using: &rng)),
            side: Bool.random(using: &rng) ? .home : .away,
            outcome: outcome
        )
    }

    private func shotOutcome(for chanceOutcome: MatchChanceOutcome) -> MatchShotOutcome {
        switch chanceOutcome {
        case .goal: return .goal
        case .save: return .saved
        case .wide: return .wide
        }
    }

    private mutating func addKickoff(side: MatchSide, route: Int) {
        possession = side
        homePositions = MatchFormation.kickoffPositions(for: .home, taking: side)
        awayPositions = MatchFormation.kickoffPositions(for: .away, taking: side)
        let from = MatchPlayerRef(side: side, index: 9)
        let top = route.isMultiple(of: 2)
        let to = MatchPlayerRef(side: side, index: top ? 6 : 7)
        let destination = ball.moved(x: -side.attackDirection * 0.065, y: top ? -0.115 : 0.115)
        addBeat(action: .kickoff(from: from, to: to), weight: 0.85,
                ballEnd: destination, possessionAfter: side)
        carrier = to
    }

    private mutating func addThirdPlayerCombination(side: MatchSide, route: Int) {
        // The pivot receives a vertical pass. The third player has already
        // accelerated into the adjacent lane when the pivot lays it off.
        let top = carrier.index == 6
        let wing = (route / 2).isMultiple(of: 2)
        let pivot = MatchPlayerRef(side: side, index: wing ? (top ? 8 : 10) : 9)
        let runner = MatchPlayerRef(side: side, index: wing ? 9 : 5)
        let direction = side.attackDirection
        let lateral = top ? -1.0 : 1.0
        let target = position(of: pivot).moved(x: direction * 0.075, y: lateral * (wing ? -0.045 : 0.06))
        let run = position(of: runner).moved(x: direction * 0.043, y: lateral * (wing ? 0.045 : -0.02))
        addBeat(action: .pass(from: carrier, to: pivot), weight: 0.85,
                ballEnd: target, possessionAfter: side, runs: [(runner, run)])
        carrier = pivot
        let space = position(of: runner).moved(x: direction * 0.055, y: lateral * (wing ? 0.05 : -0.035))
        pass(to: runner, at: space, weight: 0.65)
    }

    private mutating func addPassSequence(side: MatchSide, count: Int, destination: PitchPoint?) {
        guard possession == side else { return }
        for step in 0..<count {
            let targetIndex = nextPassingTarget(after: carrier.index, step: step)
            var receiver = MatchPlayerRef(side: side, index: targetIndex)
            let end: PitchPoint
            if let destination {
                let remaining = Double(max(1, count - step))
                let target = ball.interpolated(to: destination, progress: 1 / remaining)
                // Pass to an available teammate. The old route sent a centre-back
                // sprinting to a scripted forward waypoint in a single short beat.
                let positions = side == .home ? homePositions : awayPositions
                let index = (1..<11).filter { $0 != carrier.index }.min {
                    MatchPitchLayout.visualDistance(positions[$0], target)
                        < MatchPitchLayout.visualDistance(positions[$1], target)
                } ?? targetIndex
                receiver = MatchPlayerRef(side: side, index: index)
                end = receivingPoint(for: receiver, toward: target)
            } else {
                end = naturalPassDestination(for: receiver, side: side)
            }
            addBeat(
                action: .pass(from: carrier, to: receiver),
                weight: ball.distance(to: end) > 0.20 ? 1.04 : 0.76,
                ballEnd: end,
                possessionAfter: side
            )
            carrier = receiver
            passIndex += 1

            if step < count - 1 && (passIndex + step).isMultiple(of: 3) {
                addCarry(side: side)
            }
        }
    }

    private mutating func addCarry(side: MatchSide, distance: Double = 0.085) {
        let direction = side.attackDirection
        let laneNudge = (carrier.index + passIndex).isMultiple(of: 2) ? 0.035 : -0.035
        let end = ball.moved(x: direction * distance, y: laneNudge)
        addBeat(
            action: .carry(player: carrier),
            weight: 0.66,
            ballEnd: end,
            possessionAfter: side
        )
    }

    private mutating func addAttackBuildUp(
        for side: MatchSide,
        sequenceIndex: Int,
        shot: ShotPlan
    ) -> MatchPlayerRef {
        if patterns.isEmpty {
            patterns = [.oneTwo, .throughBall, .switchPlay, .wideCross, .dribble].shuffled(using: &rng)
        }
        let pattern = patterns.removeFirst()
        playPattern = pattern
        switch pattern {
        case .wideCross:
            return addWideCrossAttack(for: side, sequenceIndex: sequenceIndex, shot: shot)
        case .oneTwo:
            addGiveAndGo(side: side)
        case .throughBall:
            let receiver = attackingOutlet(on: side, toward: ball.moved(x: side.attackDirection * 0.22))
            let run = position(of: receiver).moved(x: side.attackDirection * 0.09,
                                                  y: ball.y < 0.5 ? 0.045 : -0.045)
            pass(to: receiver, at: run, weight: 0.95)
            addCarry(side: side, distance: 0.08)
        case .switchPlay:
            // Escape the crowded flank, then attack diagonally into the box.
            let receiver = MatchPlayerRef(side: side, index: ball.y < 0.5 ? 10 : 8)
            if receiver != carrier {
                let run = position(of: receiver).moved(x: side.attackDirection * 0.055)
                pass(to: receiver, at: run, weight: 1.15)
            }
            addCarry(side: side, distance: 0.10)
        case .dribble:
            addCarry(side: side, distance: 0.10)
            let defender = nearestOutfieldPlayer(on: side.opponent, to: ball)
            addBeat(action: .pressure(carrier: carrier, defender: defender), weight: 0.55,
                    ballEnd: ball.moved(x: side.attackDirection * 0.012), possessionAfter: side)
            // A successful take-on has a lateral escape around the pressing player.
            addBeat(action: .duel(carrier: carrier, defender: defender, retained: true), weight: 0.80,
                    ballEnd: ball.moved(x: side.attackDirection * 0.07, y: ball.y < 0.5 ? -0.05 : 0.05),
                    possessionAfter: side)
        case .counterattack:
            addCounterattack(side: side)
        }

        // At the byline, look back into the box for a teammate arriving
        // face-on. A winger should rarely shoot parallel to the goal line.
        let depth = attackingDepth(ball, side: side)
        if carrier.index < 5 || depth < 0.65 || depth > 0.90 || abs(ball.y - 0.50) > 0.20 {
            let zone = PitchPoint(x: side == .home ? 0.79 : 0.21, y: 0.50)
            let outlet = (5...10).filter { $0 != carrier.index }
                .map { MatchPlayerRef(side: side, index: $0) }
                .min { MatchPitchLayout.visualDistance(position(of: $0), zone)
                     < MatchPitchLayout.visualDistance(position(of: $1), zone) }
            if let outlet {
                pass(to: outlet, at: receivingPoint(for: outlet, toward: zone, lead: 0.082), weight: 0.85)
            }
        }
        return carrier
    }

    private mutating func addGiveAndGo(side: MatchSide) {
        let runner = carrier
        let origin = ball
        let partner = attackingOutlet(on: side, toward: ball.moved(x: side.attackDirection * 0.11,
                                                                  y: ball.y < 0.5 ? 0.13 : -0.13))
        let firstRun = origin.moved(x: side.attackDirection * 0.055, y: origin.y < 0.5 ? -0.028 : 0.028)
        let target = receivingPoint(for: partner, toward: origin.moved(x: side.attackDirection * 0.12))
        addBeat(action: .pass(from: runner, to: partner), weight: 0.80, ballEnd: target,
                possessionAfter: side, runs: [(runner, firstRun)])
        carrier = partner
        let returnPoint = firstRun.moved(x: side.attackDirection * 0.06, y: origin.y < 0.5 ? 0.04 : -0.04)
        pass(to: runner, at: returnPoint, weight: 0.80)
    }

    private mutating func pass(to receiver: MatchPlayerRef, at point: PitchPoint, weight: Double) {
        guard receiver != carrier else { return }
        addBeat(action: .pass(from: carrier, to: receiver), weight: weight,
                ballEnd: point, possessionAfter: receiver.side)
        carrier = receiver
        passIndex += 1
    }

    private mutating func addCounterattack(side: MatchSide) {
        playPattern = .counterattack
        addCarry(side: side, distance: 0.10)
        let receiver = attackingOutlet(on: side, toward: ball.moved(x: side.attackDirection * 0.20))
        let depth = attackingDepth(position(of: receiver), side: side)
        let target = position(of: receiver).moved(x: side.attackDirection * min(0.065, 0.76 - depth))
        pass(to: receiver, at: target, weight: 0.90)
    }

    private mutating func addWideCrossAttack(
        for side: MatchSide,
        sequenceIndex: Int,
        shot: ShotPlan
    ) -> MatchPlayerRef {
        let winger = MatchPlayerRef(side: side, index: sequenceIndex.isMultiple(of: 2) ? 8 : 10)
        let striker = MatchPlayerRef(side: side, index: 9)
        let wingY = winger.index == 8 ? 0.20 : 0.80
        let wideReceivingPoint = receivingPoint(for: winger, toward: PitchPoint(
            x: side == .home ? 0.80 : 0.20, y: wingY))

        if carrier != winger {
            addBeat(
                action: .pass(from: carrier, to: winger),
                weight: 0.92,
                ballEnd: wideReceivingPoint,
                possessionAfter: side
            )
            carrier = winger
        }
        let bylinePoint = ball.moved(x: side.attackDirection * 0.11,
                                     y: winger.index == 8 ? -0.055 : 0.055)

        addBeat(
            action: .carry(player: winger),
            weight: 0.72,
            ballEnd: bylinePoint,
            possessionAfter: side
        )

        let arrival = receivingPoint(for: striker, toward: shotOrigin(for: shot), lead: 0.09)
        addBeat(
            action: .cross(from: winger, to: striker),
            weight: 1.14,
            ballEnd: arrival,
            possessionAfter: side
        )
        carrier = striker

        return striker
    }

    private mutating func addRecovery(winner: MatchSide, kind: RecoveryKind) {
        guard possession != winner else { return }
        playPattern = nil
        let loser = possession
        let oldCarrier = carrier
        let defender = nearestOutfieldPlayer(on: winner, to: ball)
        let pressureEnd = ball.moved(
            x: loser.attackDirection * 0.012,
            y: recoveryIndex.isMultiple(of: 2) ? 0.012 : -0.012
        )
        addBeat(
            action: .pressure(carrier: oldCarrier, defender: defender),
            weight: 0.42,
            ballEnd: pressureEnd,
            possessionAfter: loser
        )

        var end = pressureEnd.moved(
            x: winner.attackDirection * 0.045,
            y: recoveryIndex.isMultiple(of: 2) ? 0.028 : -0.028
        )
        let action: MatchAction
        var recoveringPlayer = defender
        var runs: [(MatchPlayerRef, PitchPoint)] = []
        switch kind {
        case .interception:
            let lane = interceptedLane(passer: oldCarrier, defendingSide: winner)
            end = lane.cut
            recoveringPlayer = lane.defender
            runs = [(lane.receiver, lane.target)]
            action = .interception(passer: oldCarrier, intendedReceiver: lane.receiver, defender: lane.defender)
        case .tackle:
            addBeat(action: .duel(carrier: oldCarrier, defender: defender, retained: false),
                    weight: 0.48, ballEnd: pressureEnd, possessionAfter: loser)
            action = .tackle(carrier: oldCarrier, defender: defender)
        }
        addBeat(
            action: action,
            weight: 0.68,
            ballEnd: end,
            possessionAfter: winner,
            runs: runs
        )
        possession = winner
        carrier = recoveringPlayer
        recoveryIndex += 1
        addCounterattack(side: winner)
    }

    private mutating func addSetPieceAttack(
        for side: MatchSide,
        kind: MatchSetPiece,
        sequenceIndex: Int
    ) -> MatchPlayerRef {
        playPattern = nil
        let taker = MatchPlayerRef(side: side, index: 9)
        let attackX = kind == .penalty ? 0.89 : 0.69
        let spot = PitchPoint(
            x: side == .home ? attackX : 1 - attackX,
            y: kind == .penalty ? 0.5 : (sequenceIndex.isMultiple(of: 2) ? 0.40 : 0.60)
        )
        addPassSequence(side: side, count: 2, destination: spot)
        if carrier != taker {
            addBeat(action: .pass(from: carrier, to: taker), weight: 0.64,
                    ballEnd: spot, possessionAfter: side)
            carrier = taker
        } else if ball.distance(to: spot) > 0.00001 {
            addBeat(action: .carry(player: taker), weight: 0.72,
                    ballEnd: spot, possessionAfter: side)
        }
        let defender = nearestOutfieldPlayer(on: side.opponent, to: spot)
        addBeat(action: .pressure(carrier: taker, defender: defender), weight: 0.42,
                ballEnd: spot, possessionAfter: side)
        addBeat(action: .foul(carrier: taker, defender: defender), weight: 0.72,
                ballEnd: spot, possessionAfter: side, setPiece: kind)
        addBeat(action: .setPieceSetup(taker: taker, kind: kind), weight: 1.90,
                ballEnd: spot, possessionAfter: side, setPiece: kind)
        return taker
    }

    private mutating func addShot(_ shot: ShotPlan, preferredShooter: MatchPlayerRef) {
        let shooter = preferredShooter
        if carrier != shooter {
            addBeat(
                action: .pass(from: carrier, to: shooter),
                weight: 0.64,
                ballEnd: receivingPoint(for: shooter, toward: shotOrigin(for: shot)),
                possessionAfter: shot.side
            )
            carrier = shooter
        }

        // A deep recovery can leave even the most advanced outlet near halfway.
        // Carry diagonally into shooting range instead of shooting from our half.
        let depth = attackingDepth(ball, side: shot.side)
        if shot.setPiece == nil && depth < 0.60 {
            let forward = ball.moved(x: shot.side.attackDirection * (0.65 - depth),
                                     y: (0.5 - ball.y) * 0.35)
            addBeat(action: .carry(player: shooter), weight: 0.80,
                    ballEnd: forward, possessionAfter: shot.side)
        }

        let end = shotTarget(for: shot)
        addBeat(
            action: .shot(shooter: shooter, outcome: shot.outcome),
            weight: shot.outcome == .goal ? 1.32 : 0.92,
            ballEnd: end,
            possessionAfter: shot.side.opponent,
            setPiece: shot.setPiece
        )
        possession = shot.side.opponent
        carrier = MatchPlayerRef(side: possession, index: 0)
    }

    private mutating func addRestart(after shot: ShotPlan) {
        playPattern = nil
        let side = shot.side.opponent
        let from: MatchPlayerRef
        let to: MatchPlayerRef
        let reason: MatchRestartReason
        let destination: PitchPoint

        switch shot.outcome {
        case .goal:
            from = nearestOutfieldPlayer(on: side, to: .center)
            let positions = side == .home ? homePositions : awayPositions
            let receiver = (1..<11).filter { $0 != from.index }.min {
                positions[$0].distance(to: .center) < positions[$1].distance(to: .center)
            } ?? 6
            to = MatchPlayerRef(side: side, index: receiver)
            reason = .kickoffAfterGoal
            destination = receivingPoint(for: to, toward: PitchPoint(x: side == .home ? 0.54 : 0.46, y: 0.5))
        case .saved:
            from = MatchPlayerRef(side: side, index: 0)
            to = MatchPlayerRef(side: side, index: 3)
            reason = .goalkeeperPossession
            destination = receivingPoint(for: to, toward: MatchFormation.basePosition(for: to))
        case .wide:
            from = MatchPlayerRef(side: side, index: 0)
            to = MatchPlayerRef(side: side, index: 2)
            reason = .goalKick
            destination = receivingPoint(for: to, toward: MatchFormation.basePosition(for: to))
        case .blocked:
            from = MatchPlayerRef(side: side, index: 3)
            to = MatchPlayerRef(side: side, index: 5)
            reason = .clearance
            destination = receivingPoint(for: to, toward: MatchFormation.basePosition(for: to))
        }

        addBeat(
            action: .restart(from: from, to: to, reason: reason),
            weight: shot.outcome == .goal ? 1.05 : 0.78,
            ballEnd: destination,
            possessionAfter: side
        )
        carrier = to
    }

    private mutating func addFinalWhistle() {
        addBeat(
            action: .finalWhistle(possession: possession),
            weight: 0.72,
            ballEnd: ball,
            possessionAfter: possession
        )
    }

    private mutating func addBeat(
        action: MatchAction,
        weight: Double,
        ballEnd: PitchPoint,
        possessionAfter: MatchSide,
        setPiece: MatchSetPiece? = nil,
        runs: [(MatchPlayerRef, PitchPoint)] = []
    ) {
        let ballEnd = action.endingBallOwner != nil && !action.isShot
            ? PitchPoint(x: min(0.96, max(0.04, ballEnd.x)), y: min(0.84, max(0.16, ballEnd.y))) : ballEnd
        let startHome = homePositions
        let startAway = awayPositions
        var endHome = MatchFormation.advancedPositions(
            from: homePositions,
            for: .home,
            possession: possessionAfter,
            ball: ballEnd,
            opponents: awayPositions,
            action: action,
            pattern: playPattern
        )
        var endAway = MatchFormation.advancedPositions(
            from: awayPositions,
            for: .away,
            possession: possessionAfter,
            ball: ballEnd,
            opponents: homePositions,
            action: action,
            pattern: playPattern
        )
        if case let .setPieceSetup(taker, kind) = action {
            endHome = setPiecePositions(for: .home, taker: taker, kind: kind, spot: ballEnd)
            endAway = setPiecePositions(for: .away, taker: taker, kind: kind, spot: ballEnd)
        } else if action.isShot {
            // A shot is a reaction, not a team-wide formation reset. Supporting
            // players make a small follow-through run; a set-piece wall waits.
            let followThrough = setPiece == nil ? 0.20 : 0.0
            endHome = zip(homePositions, endHome).map { $0.interpolated(to: $1, progress: followThrough) }
            endAway = zip(awayPositions, endAway).map { $0.interpolated(to: $1, progress: followThrough) }
        }
        applyActionPositions(
            action: action,
            ballStart: ball,
            ballEnd: ballEnd,
            home: &endHome,
            away: &endAway
        )
        for (runner, point) in runs {
            setPosition(runner, point: point, home: &endHome, away: &endAway)
        }
        let endingOwner = action.endingBallOwner
        endHome = MatchPitchLayout.resolvedPositions(
            endHome,
            protectedIndex: endingOwner?.side == .home ? endingOwner?.index : nil
        )
        endAway = MatchPitchLayout.resolvedPositions(
            endAway,
            protectedIndex: endingOwner?.side == .away ? endingOwner?.index : nil
        )

        drafts.append(
            DraftBeat(
                weight: weight,
                action: action,
                possessionBefore: possession,
                possessionAfter: possessionAfter,
                ballStart: ball,
                ballEnd: ballEnd,
                homeStartPositions: startHome,
                homeEndPositions: endHome,
                awayStartPositions: startAway,
                awayEndPositions: endAway,
                setPiece: setPiece,
                playPattern: playPattern
            )
        )
        ball = ballEnd
        homePositions = endHome
        awayPositions = endAway
        possession = possessionAfter
    }

    private func applyActionPositions(
        action: MatchAction,
        ballStart: PitchPoint,
        ballEnd: PitchPoint,
        home: inout [PitchPoint],
        away: inout [PitchPoint]
    ) {
        switch action {
        case let .kickoff(from, to):
            setPosition(from, point: ballStart, home: &home, away: &away)
            setPosition(to, point: ballEnd, home: &home, away: &away)
        case let .pass(_, to), let .cross(_, to):
            // The passer keeps their support run after contact instead of freezing.
            setPosition(to, point: ballEnd, home: &home, away: &away)
        case let .carry(player):
            setPosition(player, point: ballEnd, home: &home, away: &away)
        case let .pressure(carrier, defender):
            setPosition(carrier, point: ballEnd, home: &home, away: &away)
            setPosition(
                defender,
                point: ballEnd.moved(x: carrier.side.attackDirection * 0.034, y: 0.026),
                home: &home,
                away: &away
            )
        case let .duel(carrier, defender, _), let .foul(carrier, defender):
            setPosition(carrier, point: ballEnd, home: &home, away: &away)
            setPosition(
                defender,
                point: ballEnd.moved(x: carrier.side.attackDirection * 0.020, y: 0.020),
                home: &home,
                away: &away
            )
        case let .interception(passer, _, defender):
            setPosition(passer, point: ballStart, home: &home, away: &away)
            // The pass is cut out before reaching its intended receiver. That
            // receiver keeps their supporting run, not a dash to the interceptor.
            setPosition(defender, point: ballEnd, home: &home, away: &away)
        case let .tackle(carrier, defender):
            setPosition(
                carrier,
                point: ballEnd.moved(x: carrier.side.attackDirection * 0.025, y: -0.022),
                home: &home,
                away: &away
            )
            setPosition(defender, point: ballEnd, home: &home, away: &away)
        case let .shot(shooter, outcome):
            setPosition(shooter, point: ballStart, home: &home, away: &away)
            let goalkeeper = MatchPlayerRef(side: shooter.side.opponent, index: 0)
            switch outcome {
            case .saved:
                setPosition(goalkeeper, point: ballEnd, home: &home, away: &away)
            case .blocked:
                let blocker = MatchPlayerRef(side: shooter.side.opponent, index: 3)
                setPosition(blocker, point: ballEnd, home: &home, away: &away)
            case .goal, .wide:
                let diveDirection = ballEnd.y >= 0.5 ? 1.0 : -1.0
                setPosition(
                    goalkeeper,
                    point: MatchFormation.basePosition(for: goalkeeper).moved(x: 0, y: diveDirection * 0.075),
                    home: &home,
                    away: &away
                )
            }
        case let .restart(from, to, reason):
            setPosition(
                from,
                point: reason == .clearance ? ballStart : (action.restartOrigin ?? MatchFormation.basePosition(for: from)),
                home: &home,
                away: &away
            )
            setPosition(to, point: ballEnd, home: &home, away: &away)
        case .setPieceSetup, .finalWhistle:
            break
        }
    }

    private func setPiecePositions(
        for side: MatchSide,
        taker: MatchPlayerRef,
        kind: MatchSetPiece,
        spot: PitchPoint
    ) -> [PitchPoint] {
        let spotX = taker.side == .home ? spot.x : 1 - spot.x
        let attacking = side == taker.side
        var points: [PitchPoint]
        if kind == .penalty {
            // All outfield non-takers are outside the box, behind the spot and
            // outside the 9.15 m exclusion radius in the same pitch aspect ratio.
            points = attacking ? [
                PitchPoint(x: 0.07, y: 0.50), PitchPoint(x: 0.32, y: 0.22),
                PitchPoint(x: 0.40, y: 0.40), PitchPoint(x: 0.40, y: 0.60),
                PitchPoint(x: 0.32, y: 0.78), PitchPoint(x: 0.59, y: 0.31),
                PitchPoint(x: 0.59, y: 0.69), PitchPoint(x: 0.70, y: 0.23),
                PitchPoint(x: 0.76, y: 0.37), PitchPoint(x: spotX - 0.045, y: spot.y),
                PitchPoint(x: 0.76, y: 0.63)
            ] : [
                PitchPoint(x: 0.96, y: 0.50), PitchPoint(x: 0.78, y: 0.23),
                PitchPoint(x: 0.78, y: 0.77), PitchPoint(x: 0.71, y: 0.33),
                PitchPoint(x: 0.71, y: 0.67), PitchPoint(x: 0.64, y: 0.43),
                PitchPoint(x: 0.64, y: 0.57), PitchPoint(x: 0.54, y: 0.20),
                PitchPoint(x: 0.54, y: 0.80), PitchPoint(x: 0.45, y: 0.30),
                PitchPoint(x: 0.45, y: 0.70)
            ]
        } else {
            let wallY = spot.y + (0.5 - spot.y) * 0.35
            points = attacking ? [
                PitchPoint(x: 0.07, y: 0.50), PitchPoint(x: 0.25, y: 0.22),
                PitchPoint(x: 0.34, y: 0.40), PitchPoint(x: 0.34, y: 0.60),
                PitchPoint(x: 0.25, y: 0.78), PitchPoint(x: 0.52, y: 0.50),
                PitchPoint(x: 0.57, y: 0.23), PitchPoint(x: 0.57, y: 0.77),
                PitchPoint(x: 0.85, y: 0.24), PitchPoint(x: spotX - 0.045, y: spot.y),
                PitchPoint(x: 0.85, y: 0.76)
            ] : [
                PitchPoint(x: 0.96, y: 0.50),
                PitchPoint(x: spotX + 0.105, y: wallY - 0.092),
                PitchPoint(x: spotX + 0.105, y: wallY),
                PitchPoint(x: spotX + 0.105, y: wallY + 0.092),
                PitchPoint(x: 0.93, y: 0.20), PitchPoint(x: 0.93, y: 0.80),
                PitchPoint(x: 0.93, y: 0.64), PitchPoint(x: 0.65, y: 0.22),
                PitchPoint(x: 0.65, y: 0.78), PitchPoint(x: 0.55, y: 0.46),
                PitchPoint(x: 0.45, y: 0.56)
            ]
        }
        if taker.side == .away {
            points = points.map { PitchPoint(x: 1 - $0.x, y: $0.y) }
        }
        // Use the nearest suitable players to form up. Avoid making a player
        // run across the whole field when a teammate is already in that lane.
        // Keep the keeper, taker and the three wall slots in their roles.
        let start = side == .home ? homePositions : awayPositions
        let indices = (1..<11).filter { !(attacking && $0 == taker.index) }
        func cost(_ player: Int, _ point: PitchPoint) -> Double {
            let d = MatchPitchLayout.visualDistance(start[player], point)
            return d * d
        }
        for _ in indices {
            var improved = false
            for i in indices {
                for j in indices where j > i {
                    if !attacking && kind == .freeKick && (i <= 3) != (j <= 3) { continue }
                    let current = cost(i, points[i]) + cost(j, points[j])
                    let exchanged = cost(i, points[j]) + cost(j, points[i])
                    if exchanged + 0.00001 < current {
                        points.swapAt(i, j)
                        improved = true
                    }
                }
            }
            if !improved { break }
        }
        return points
    }

    private func setPosition(
        _ player: MatchPlayerRef,
        point: PitchPoint,
        home: inout [PitchPoint],
        away: inout [PitchPoint]
    ) {
        guard (0..<MatchFormation.playerCount).contains(player.index) else { return }
        if player.side == .home {
            home[player.index] = point.clampedToPitch()
        } else {
            away[player.index] = point.clampedToPitch()
        }
    }

    private func naturalPassDestination(for receiver: MatchPlayerRef, side: MatchSide) -> PitchPoint {
        let tacticalTarget = MatchFormation.position(
            for: receiver,
            possession: side,
            ball: ball
        )
        let distance = ball.distance(to: tacticalTarget)
        guard distance >= 0.075 else {
            return receivingPoint(for: receiver, toward: tacticalTarget.moved(
                x: side.attackDirection * 0.055,
                y: tacticalTarget.y < 0.5 ? -0.025 : 0.025
            ))
        }
        return receivingPoint(for: receiver, toward: tacticalTarget)
    }

    private func receivingPoint(for receiver: MatchPlayerRef, toward target: PitchPoint, lead: Double = 0.055) -> PitchPoint {
        let current = (receiver.side == .home ? homePositions : awayPositions)[receiver.index]
        let distance = MatchPitchLayout.visualDistance(current, target)
        return current.interpolated(to: target, progress: min(1, lead / max(0.00001, distance)))
    }

    private func position(of player: MatchPlayerRef) -> PitchPoint {
        (player.side == .home ? homePositions : awayPositions)[player.index]
    }

    private func attackingDepth(_ point: PitchPoint, side: MatchSide) -> Double {
        side == .home ? point.x : 1 - point.x
    }

    private func attackingOutlet(on side: MatchSide, toward target: PitchPoint) -> MatchPlayerRef {
        let candidates = (1..<11).filter { $0 != carrier.index }
        let opponents = side == .home ? awayPositions : homePositions
        let index = candidates.max { first, second in
            func score(_ index: Int) -> Double {
                let point = position(of: MatchPlayerRef(side: side, index: index))
                let space = opponents.dropFirst().map { MatchPitchLayout.visualDistance($0, point) }.min() ?? 0
                let advancement = (point.x - ball.x) * side.attackDirection
                let lane = opponents.dropFirst().map { distanceToSegment($0, from: ball, to: point) }.min() ?? 0
                return -MatchPitchLayout.visualDistance(point, target) * 1.5
                    + min(0.15, space) * 1.4 + min(0.08, lane)
                    + min(0.20, advancement) * 0.5
                    - (advancement < -0.04 ? 0.25 : 0)
            }
            return score(first) < score(second)
        } ?? (carrier.index == 6 ? 7 : 6)
        return MatchPlayerRef(side: side, index: index)
    }

    private func distanceToSegment(_ point: PitchPoint, from: PitchPoint, to: PitchPoint) -> Double {
        let dx = to.x - from.x, dy = (to.y - from.y) / MatchPitchLayout.aspectRatio
        let t = min(0.92, max(0.08, ((point.x - from.x) * dx
            + (point.y - from.y) / MatchPitchLayout.aspectRatio * dy) / max(0.00001, dx * dx + dy * dy)))
        return MatchPitchLayout.visualDistance(point, from.interpolated(to: to, progress: t))
    }

    private func interceptedLane(passer: MatchPlayerRef, defendingSide: MatchSide)
        -> (receiver: MatchPlayerRef, target: PitchPoint, defender: MatchPlayerRef, cut: PitchPoint) {
        let defenders = defendingSide == .home ? homePositions : awayPositions
        var best: (receiver: MatchPlayerRef, target: PitchPoint, defender: MatchPlayerRef, cut: PitchPoint)?
        var bestCost = Double.greatestFiniteMagnitude
        for index in 1..<11 where index != passer.index {
            let receiver = MatchPlayerRef(side: passer.side, index: index)
            let target = position(of: receiver)
            let dx = target.x - ball.x, dy = (target.y - ball.y) / MatchPitchLayout.aspectRatio
            let length = hypot(dx, dy)
            guard length > 0.12 else { continue }
            for defenderIndex in 1..<11 {
                let point = defenders[defenderIndex]
                let t = min(0.80, max(0.22, ((point.x - ball.x) * dx
                    + (point.y - ball.y) / MatchPitchLayout.aspectRatio * dy) / (length * length)))
                let cut = ball.interpolated(to: target, progress: t)
                let cost = MatchPitchLayout.visualDistance(point, cut) + length * 0.09
                if cost < bestCost {
                    bestCost = cost
                    best = (receiver, target, MatchPlayerRef(side: defendingSide, index: defenderIndex), cut)
                }
            }
        }
        if let best { return best }
        let receiver = MatchPlayerRef(side: passer.side, index: passer.index == 6 ? 7 : 6)
        let target = position(of: receiver)
        let cut = ball.interpolated(to: target, progress: 0.50)
        return (receiver, target, nearestOutfieldPlayer(on: defendingSide, to: cut), cut)
    }

    private func nextPassingTarget(after current: Int, step: Int) -> Int {
        let connections: [Int: [Int]] = [
            0: [2, 3, 5],
            1: [5, 6, 8],
            2: [5, 6, 1],
            3: [5, 7, 4],
            4: [5, 7, 10],
            5: [6, 7, 2, 3],
            6: [8, 9, 5, 1],
            7: [10, 9, 5, 4],
            8: [9, 6, 5],
            9: [8, 10, 6, 7],
            10: [9, 7, 5]
        ]
        let candidates = connections[current] ?? [5, 6, 7]
        return candidates[(passIndex + step) % candidates.count]
    }

    private func nearestOutfieldPlayer(on side: MatchSide, to point: PitchPoint) -> MatchPlayerRef {
        let positions = side == .home ? homePositions : awayPositions
        let index = positions.indices.dropFirst().min { first, second in
            positions[first].distance(to: point) < positions[second].distance(to: point)
        } ?? 1
        return MatchPlayerRef(side: side, index: index)
    }

    private func shotOrigin(for shot: ShotPlan) -> PitchPoint {
        PitchPoint(
            x: shot.side == .home ? 0.80 : 0.20,
            y: min(0.68, max(0.32, ball.y))
        )
    }

    private func shotTarget(for shot: ShotPlan) -> PitchPoint {
        let goalX = shot.side == .home ? 0.985 : 0.015
        let keeperX = shot.side == .home ? 0.94 : 0.06
        let laneOffset = Double((Int(shot.minute) % 5) - 2) * 0.035
        switch shot.outcome {
        case .goal:
            // A goal finishes behind the line; player positions remain clamped.
            return PitchPoint(x: shot.side == .home ? 1.018 : -0.018, y: 0.50 + laneOffset)
        case .saved:
            return PitchPoint(x: keeperX, y: 0.50 + laneOffset)
        case .wide:
            // The whole ball must clear the chalk, beyond either post.
            return PitchPoint(x: shot.side == .home ? 1.012 : -0.012,
                              y: Int(shot.minute).isMultiple(of: 2) ? 0.30 : 0.70)
        case .blocked:
            let blocker = position(of: MatchPlayerRef(side: shot.side.opponent, index: 3))
            if shot.setPiece == .freeKick { return blocker }
            // Meet the shot along its actual path. A fixed block spot could
            // send the defender across the box or even behind the shooter.
            let goal = PitchPoint(x: goalX, y: 0.50 + laneOffset)
            let dx = goal.x - ball.x
            let dy = (goal.y - ball.y) / MatchPitchLayout.aspectRatio
            let dot = (blocker.x - ball.x) * dx + (blocker.y - ball.y) / MatchPitchLayout.aspectRatio * dy
            let fraction = dot / max(0.00001, dx * dx + dy * dy)
            return ball.interpolated(to: goal, progress: min(0.76, max(0.34, fraction)))
        }
    }

    private func normalizedBeats() -> [MatchBeat] {
        // Allocate screen time to the distance that actually has to be covered,
        // including a planted run-up. A long run cannot share a tiny pass slot.
        var weights = drafts.map { draft -> Double in
            var travel = 0.0
            for side in [MatchSide.home, .away] {
                let start = side == .home ? draft.homeStartPositions : draft.awayStartPositions
                let end = side == .home ? draft.homeEndPositions : draft.awayEndPositions
                for index in 1..<11 {
                    let player = MatchPlayerRef(side: side, index: index)
                    let window: Double
                    if case .setPieceSetup = draft.action { window = 0.72 }
                    else if draft.setPiece != nil, draft.action.isShot {
                        window = draft.action.primaryPlayer == player ? 0.26 : 0.52
                    } else if case let .restart(from, _, _) = draft.action, from == player { window = 0.5 }
                    else { window = 1 }
                    var detour = 0.0
                    for teammate in 0..<11 where teammate != index {
                        let dx = start[index].x - start[teammate].x
                        let dy = (start[index].y - start[teammate].y) / MatchPitchLayout.aspectRatio
                        let vx = end[index].x - end[teammate].x - dx
                        let vy = (end[index].y - end[teammate].y) / MatchPitchLayout.aspectRatio - dy
                        let t = min(1, max(0, -(dx * vx + dy * vy) / max(0.000001, vx * vx + vy * vy)))
                        let clearance = hypot(dx + vx * t, dy + vy * t)
                        detour = max(detour, max(0, MatchPitchLayout.minimumVisualDistance - clearance) * 2)
                    }
                    // An avoidance run is longer than its endpoint chord. Give
                    // crowded exchanges time for that sidestep before normalizing.
                    travel = max(travel, (MatchPitchLayout.visualDistance(start[index], end[index]) + detour) / window)
                }
            }
            return max(0.72, draft.weight * 0.80, travel * 1.65 / 0.085)
        }
        // Give the kickoff a little breathing room only when it fits the
        // opening budget. Never shorten the running time required by a player.
        if let firstShot = drafts.firstIndex(where: { $0.action.isShot }), firstShot > 0,
           case .kickoff = drafts[0].action {
            let padding = weights[0] * 0.25
            if weights[..<firstShot].reduce(0, +) + padding < 0.30 * (weights.reduce(0, +) + padding) {
                weights[0] += padding
            }
        }
        // Reserve screen time for the exit and the keeper's restart. Keep
        // the match length, event order and scoring clock unchanged.
        let unit = weights.reduce(0, +) / MatchMotionTimeline.broadcastDuration
        for (i, draft) in drafts.enumerated() {
            if draft.action.shotOutcome == .wide { weights[i] = max(weights[i], 1.20 * unit) }
            if case .restart(_, _, .goalKick) = draft.action { weights[i] = max(weights[i], 1.52 * unit) }
        }
        let totalWeight = weights.reduce(0, +)
        guard totalWeight > 0 else { return [] }
        var cursor = 0.0
        return drafts.enumerated().map { index, draft in
            let start = cursor / totalWeight
            cursor += weights[index]
            let end = index == drafts.count - 1 ? 1 : cursor / totalWeight
            return MatchBeat(
                id: index,
                startProgress: start,
                endProgress: end,
                action: draft.action,
                possessionBefore: draft.possessionBefore,
                possessionAfter: draft.possessionAfter,
                ballStart: draft.ballStart,
                ballEnd: draft.ballEnd,
                homeStartPositions: draft.homeStartPositions,
                homeEndPositions: draft.homeEndPositions,
                awayStartPositions: draft.awayStartPositions,
                awayEndPositions: draft.awayEndPositions,
                setPiece: draft.setPiece,
                playPattern: draft.playPattern
            )
        }
    }
}

private struct ShotPlan {
    let minute: Double
    let side: MatchSide
    let outcome: MatchShotOutcome
    var setPiece: MatchSetPiece? = nil
}

private enum RecoveryKind {
    case interception
    case tackle
}

private struct DraftBeat {
    let weight: Double
    let action: MatchAction
    let possessionBefore: MatchSide
    let possessionAfter: MatchSide
    let ballStart: PitchPoint
    let ballEnd: PitchPoint
    let homeStartPositions: [PitchPoint]
    let homeEndPositions: [PitchPoint]
    let awayStartPositions: [PitchPoint]
    let awayEndPositions: [PitchPoint]
    let setPiece: MatchSetPiece?
    let playPattern: MatchPlayPattern?
}

private enum MatchFormation {
    static let playerCount = 11

    private static let homeBase: [PitchPoint] = [
        PitchPoint(x: 0.07, y: 0.50),
        PitchPoint(x: 0.22, y: 0.20),
        PitchPoint(x: 0.18, y: 0.39),
        PitchPoint(x: 0.18, y: 0.61),
        PitchPoint(x: 0.22, y: 0.80),
        PitchPoint(x: 0.40, y: 0.50),
        PitchPoint(x: 0.44, y: 0.31),
        PitchPoint(x: 0.44, y: 0.69),
        PitchPoint(x: 0.70, y: 0.21),
        PitchPoint(x: 0.78, y: 0.50),
        PitchPoint(x: 0.70, y: 0.79)
    ]

    static func kickoffPositions(for side: MatchSide, taking: MatchSide) -> [PitchPoint] {
        // Both teams behind halfway. The defending forwards leave the circle free.
        var points = homeBase
        points[8] = PitchPoint(x: 0.485, y: 0.21)
        points[10] = PitchPoint(x: 0.485, y: 0.79)
        if side == taking {
            points[9] = .center
        } else {
            points[9] = PitchPoint(x: 0.405, y: 0.50)
            points[5] = PitchPoint(x: 0.325, y: 0.50)
        }
        return side == .home ? points : points.map { PitchPoint(x: 1 - $0.x, y: $0.y) }
    }

    static func positions(for side: MatchSide, possession: MatchSide, ball: PitchPoint) -> [PitchPoint] {
        let base = side == .home
            ? homeBase
            : homeBase.map { PitchPoint(x: 1 - $0.x, y: $0.y) }
        let isAttacking = side == possession
        let horizontalShift = (ball.x - 0.5) * (isAttacking ? 0.38 : 0.28)
        let verticalCenter = 0.5 + (ball.y - 0.5) * (isAttacking ? 0.22 : 0.16)
        let verticalSpread = isAttacking ? 0.96 : 0.84

        return base.enumerated().map { index, point in
            if index == 0 {
                return point.moved(
                    x: horizontalShift * 0.28,
                    y: (ball.y - 0.5) * 0.08
                )
            }
            return PitchPoint(
                x: point.x + horizontalShift,
                y: verticalCenter + (point.y - 0.5) * verticalSpread
            ).clampedToPitch()
        }
    }

    static func position(for player: MatchPlayerRef, possession: MatchSide, ball: PitchPoint) -> PitchPoint {
        let positions = positions(for: player.side, possession: possession, ball: ball)
        guard positions.indices.contains(player.index) else { return .center }
        return positions[player.index]
    }

    static func advancedPositions(
        from current: [PitchPoint],
        for side: MatchSide,
        possession: MatchSide,
        ball: PitchPoint,
        opponents: [PitchPoint],
        action: MatchAction,
        pattern: MatchPlayPattern?
    ) -> [PitchPoint] {
        // On saves/restarts, offer outlets outside the goalkeeper's area. Using
        // the goal line as the team's anchor packed midfielders around the keeper.
        let depth = side == .home ? ball.x : 1 - ball.x
        let anchorDepth = min(0.82, max(0.28, depth))
        let ball = PitchPoint(x: side == .home ? anchorDepth : 1 - anchorDepth, y: ball.y)
        var target = positions(for: side, possession: possession, ball: ball)
        let direction = side.attackDirection
        let attacking = side == possession
        let breaking = pattern == .counterattack
        let nearFlank = ball.y < 0.5 ? 1 : 4
        let nearMidfield = ball.y < 0.5 ? 6 : 7
        let farMidfield = nearMidfield == 6 ? 7 : 6

        if attacking {
            // A short option, a diagonal option and width on the far side form
            // actual passing triangles. Centre-backs protect against a turnover.
            target[5] = ball.moved(x: direction * (depth < 0.5 ? 0.12 : -0.14), y: (0.5 - ball.y) * 0.45)
            target[nearMidfield] = ball.moved(x: direction * 0.09, y: ball.y < 0.5 ? 0.16 : -0.16)
            target[farMidfield] = ball.moved(x: -direction * 0.04, y: ball.y < 0.5 ? 0.28 : -0.28)
            target[nearFlank] = ball.moved(x: direction * (pattern == .wideCross ? 0.12 : -0.07),
                                          y: ball.y < 0.5 ? -0.18 : 0.18)
            let otherFlank = nearFlank == 1 ? 4 : 1
            target[otherFlank] = PitchPoint(x: ball.x - direction * 0.20, y: nearFlank == 1 ? 0.78 : 0.22)
            target[8] = PitchPoint(x: ball.x + direction * 0.20, y: 0.21)
            target[10] = PitchPoint(x: ball.x + direction * 0.20, y: 0.79)
            // Alternate which shoulder the striker attacks, without random jitter.
            target[9] = PitchPoint(x: ball.x + direction * 0.25,
                                  y: ball.y < 0.5 ? 0.43 : 0.57)
            if breaking {
                // Wide runners go immediately; the ball winner is not left alone.
                for index in [6, 7, 8, 9, 10] {
                    target[index] = current[index].moved(x: direction * 0.10,
                                                         y: (target[index].y - current[index].y) * 0.3)
                }
            }
            if action.isPass, let passer = action.primaryPlayer, passer.side == side {
                let start = current[passer.index]
                if MatchPitchLayout.visualDistance(start, ball) < 0.10 {
                    // A short pass needs a lateral release: running straight
                    // through its receiver makes both players swap shoulders.
                    target[passer.index] = start.moved(x: -direction * 0.015,
                        y: start.y < ball.y ? -0.065 : 0.065)
                } else {
                    target[passer.index] = start.moved(x: direction * 0.055,
                        y: start.y < 0.5 ? 0.035 : -0.035)
                }
            }
        } else {
            // One presses, one covers. Other defenders pick distinct threats and
            // stay goal-side instead of following the ball in a synchronized block.
            let pressing = action.defender?.side == side ? action.defender?.index
                : (1..<11).min { current[$0].distance(to: ball) < current[$1].distance(to: ball) }
            var assigned = Set<Int>()
            if let pressing {
                assigned.insert(pressing)
                target[pressing] = ball.moved(x: -direction * 0.045,
                                             y: current[pressing].y < ball.y ? -0.025 : 0.025)
                if let cover = (1..<8).filter({ !assigned.contains($0) }).min(by: {
                    current[$0].distance(to: ball) < current[$1].distance(to: ball)
                }) {
                    assigned.insert(cover)
                    target[cover] = ball.moved(x: -direction * 0.13, y: (0.5 - ball.y) * 0.45)
                }
            }
            let threats = (5..<11).sorted {
                opponents[$0].x * direction < opponents[$1].x * direction
            }
            for attacker in threats {
                guard let marker = (1..<11).filter({ !assigned.contains($0) }).min(by: {
                    current[$0].distance(to: opponents[attacker]) < current[$1].distance(to: opponents[attacker])
                }) else { break }
                assigned.insert(marker)
                let goalSide = opponents[attacker].moved(x: -direction * 0.075,
                    y: (0.5 - opponents[attacker].y) * 0.16)
                target[marker] = target[marker].interpolated(to: goalSide, progress: 0.65)
            }
        }
        return zip(current, target).enumerated().map { index, pair in
            // Different roles have different effort. The clock still allocates
            // enough time for the longest run, preserving the accepted fluency.
            let effort = [0.4, 0.88, 0.55, 0.58, 0.90, 0.78, 1.0, 0.96, 1.05, 1.08, 1.02][index]
            let maxTravel = index == 0 ? 0.012 : (breaking ? 0.068 : 0.040) * effort
            let ownDepth = side == .home ? pair.1.x : 1 - pair.1.x
            let destination = index == 0 ? pair.1 : PitchPoint(
                // Support outside the six-yard box; only the actual receiver
                // attacks the goal line. Otherwise all forwards pile up there.
                x: side == .home ? min(0.86, max(0.14, ownDepth)) : 1 - min(0.86, max(0.14, ownDepth)),
                y: pair.1.y)
            return move(pair.0, toward: destination, maximumDistance: maxTravel)
        }
    }

    private static func move(
        _ source: PitchPoint,
        toward destination: PitchPoint,
        maximumDistance: Double
    ) -> PitchPoint {
        let deltaX = destination.x - source.x
        let deltaY = destination.y - source.y
        let distance = hypot(deltaX, deltaY)
        guard distance > maximumDistance, distance > 0.000_001 else { return destination }
        return source.moved(
            x: deltaX / distance * maximumDistance,
            y: deltaY / distance * maximumDistance
        )
    }

    static func basePosition(for player: MatchPlayerRef) -> PitchPoint {
        let points = player.side == .home
            ? homeBase
            : homeBase.map { PitchPoint(x: 1 - $0.x, y: $0.y) }
        guard points.indices.contains(player.index) else { return .center }
        return points[player.index]
    }
}

extension MatchSide {
    var opponent: MatchSide {
        self == .home ? .away : .home
    }

    var attackDirection: Double {
        self == .home ? 1 : -1
    }
}

/// Shirt numbers are identities, not formation slots. The simulator tracks
/// slots, so a replacement inherits the run but never the previous shirt.
struct MatchFootballer: Equatable {
    let number: Int
    let name: String
}

enum MatchRoster {
    static let squads: [String: [MatchFootballer]] = {
        var result = [String: [MatchFootballer]]()
        for source in [countries, clubs1, clubs2, clubs3] {
            for (id, line) in source {
                result[id] = line.split(separator: "|").compactMap { entry in
                    let fields = entry.split(separator: " ", maxSplits: 1)
                    guard fields.count == 2, let n = Int(fields[0]) else { return nil }
                    return MatchFootballer(number: n, name: String(fields[1]).uppercased())
                }
            }
        }
        return result
    }()
}

struct MatchChanges {
    struct Change {
        let side: MatchSide
        let slot: Int
        let substitute: Int
        let time: Double
    }
    private(set) var history = [Change]()

    func field(_ roster: [MatchFootballer], side: MatchSide, at time: Double) -> [MatchFootballer] {
        var active = Array(roster.prefix(11))
        for c in history where c.side == side && c.time <= time {
            if active.indices.contains(c.slot), roster.indices.contains(c.substitute) {
                active[c.slot] = roster[c.substitute]
            }
        }
        return active
    }

    func bench(_ roster: [MatchFootballer], side: MatchSide) -> [Int] {
        let used = history.filter { $0.side == side }.map(\.substitute)
        return used.count >= 5 ? [] : roster.indices.dropFirst(11).filter { !used.contains($0) }
    }

    @discardableResult
    mutating func replace(_ roster: [MatchFootballer], side: MatchSide, slot: Int, substitute: Int, time: Double) -> Bool {
        guard (0..<11).contains(slot), (slot == 0) == (substitute == 11),
              time.isFinite, time >= (history.last?.time ?? 0),
              bench(roster, side: side).contains(substitute) else { return false }
        history.append(Change(side: side, slot: slot, substitute: substitute, time: time))
        return true
    }
}

extension MatchRoster {
    static let countries: [String: String] = [
        "sel_algeria": "23 ZIDANE|17 BELGHALI|2 MANDI|21 BENSEBAINI|15 AÏT-NOURI|6 ZERROUKI|14 BOUDAOUI|22 MAZA|7 MAHREZ|9 GOUIRI|18 AMOURA|16 BENBOT|4 TOUGAI|19 BENTALEB|11 HADJ MOUSSA|20 BOULBINA",
        "sel_argentina": "23 DIBU MARTÍNEZ|26 MOLINA|13 ROMERO|19 OTAMENDI|3 TAGLIAFICO|7 DE PAUL|24 ENZO FERNÁNDEZ|20 MAC ALLISTER|9 JULIÁN ÁLVAREZ|10 MESSI|16 ALMADA|12 RULLI|6 LISANDRO MARTÍNEZ|5 PAREDES|22 LAUTARO MARTÍNEZ|18 NICO PAZ",
        "sel_australia": "1 RYAN|2 DEGENEK|19 SOUTTAR|3 CIRCATI|5 BOS|22 IRVINE|8 METCALFE|13 O'NEILL|17 IRANKUNDA|9 TOURÉ|11 MABIL|18 BEACH|16 BEHICH|24 OKON-ENGSTLER|7 LECKIE|10 HRUSTIC",
        "sel_austria": "1 SCHLAGER|5 POSCH|3 DANSO|15 LIENHART|8 ALABA|20 LAIMER|6 SEIWALD|9 SABITZER|21 WIMMER|7 ARNAUTOVIĆ|11 GREGORITSCH|13 PENTZ|16 MWENE|10 GRILLITSCH|14 KALAJDŽIĆ|18 SCHMID",
        "sel_belgium": "1 COURTOIS|21 CASTAGNE|2 DEBAST|3 THEATE|5 DE CUYPER|24 ONANA|8 TIELEMANS|7 DE BRUYNE|11 DOKU|9 LUKAKU|10 TROSSARD|12 LAMMENS|15 MEUNIER|6 WITSEL|17 DE KETELAERE|14 LUKEBAKIO",
        "sel_bolivia": "1 LAMPE|3 MEDINA|2 ARROYO|5 MORALES|17 FERNÁNDEZ|14 MATHEUS|15 VILLAMÍL|16 VACA|7 TERCEROS|11 ALGARAÑAZ|18 CHÁVEZ|23 VISCARRA|21 SAGREDO|6 CUÉLLAR|9 MONTEIRO|10 SOTOMAYOR",
        "sel_bosnia": "1 VASILJ|7 DEDIĆ|3 HADŽIKADUNIĆ|4 MUHAREMOVIĆ|5 KOLAŠINAC|16 HADŽIAHMETOVIĆ|6 TAHIROVIĆ|8 GIGOVIĆ|20 BAJRAKTAREVIĆ|11 DŽEKO|19 ALAJBEGOVIĆ|22 ZLOMISLIĆ|18 KATIĆ|17 BURNIĆ|10 DEMIROVIĆ|9 BAŽDAR",
        "sel_brazil": "1 ALISSON|13 DANILO|4 MARQUINHOS|3 GABRIEL|6 ALEX SANDRO|5 CASEMIRO|8 BRUNO G.|20 PAQUETÁ|11 RAPHINHA|10 NEYMAR JR|7 VINI JR.|23 EDERSON|14 BREMER|17 FABINHO|9 CUNHA|19 ENDRICK",
        "sel_cameroon": "16 EPASSY|2 TCHAMADEU|4 WOOH|22 BOYOMO|5 TOLO|24 BALEBA|8 ONANA|20 KEMEN|10 MBEUMO|21 ETTA EYONG|11 BASSOGOG|1 OMOSSOLA|17 KOTTO|15 AVOM|7 NKOUDOU|26 KOFANE",
        "sel_canada": "1 ST. CLAIR|2 JOHNSTON|15 BOMBITO|13 CORNELIUS|19 DAVIES|7 EUSTÁQUIO|8 KONÉ|21 OSORIO|17 BUCHANAN|10 DAVID|9 LARIN|16 CRÉPEAU|22 LARYEA|11 MILLAR|12 OLUWASEYI|20 AHMED",
        "sel_cape_verde": "1 VOZINHA|22 MOREIRA|4 LOPES|5 COSTA|2 STOPIRA|6 KEVIN L.|10 MONTEIRO|8 JOÃO PAULO|20 RYAN|9 BENCHIMOL|19 LIVRAMENTO|12 MÁRCIO|3 BORGES|14 DUARTE|11 RODRIGUES|7 JOVANE",
        "sel_chile": "23 CORTÉS|2 HORMAZÁBAL|13 KUSCEVIC|16 LICHNOVSKY|17 SUAZO|5 LOYOLA|18 ECHEVERRÍA|22 ASSADI|14 OSORIO|10 SÁNCHEZ|20 CEPEDA|1 CASTELLÓN|4 SIERRALTA|7 NÚÑEZ|9 GUERRERO|11 DÁVILA",
        "sel_colombia": "12 VARGAS|2 MUÑOZ|23 SÁNCHEZ|3 LUCUMÍ|17 MOJICA|16 LERMA|6 RÍOS|10 JAMES|21 CAMPAZ|9 CÓRDOBA|7 LUIS DÍAZ|1 OSPINA|13 MINA|20 QUINTERO|25 SUÁREZ|19 HERNÁNDEZ",
        "sel_croatia": "1 LIVAKOVIĆ|2 STANIŠIĆ|6 ŠUTALO|5 ĆALETA-CAR|4 GVARDIOL|10 MODRIĆ|8 KOVAČIĆ|15 PAŠALIĆ|9 KRAMARIĆ|11 BUDIMIR|14 PERIŠIĆ|23 KOTARSKI|3 PONGRAČIĆ|13 VLAŠIĆ|26 MUSA|24 M. PAŠALIĆ",
        "sel_curacao": "1 ROOM|20 BRENET|3 GAARI|4 VAN EIJMA|5 FLORANUS|10 L. BACUNA|7 J. BACUNA|6 ROEMERATOE|17 KUWAS|19 KASTANEER|14 GORRÉ|26 DOORNBUSCH|2 SAMBO|8 COMENENCIA|11 ANTONISSE|9 LOCADIA",
        "sel_czechia": "1 KOVÁŘ|5 COUFAL|3 HOLEŠ|7 KREJČÍ|20 ZELENÝ|22 SOUČEK|8 DARIDA|17 PROVOD|15 ŠULC|10 SCHICK|9 HLOŽEK|16 STANĚK|2 ZIMA|18 SADÍLEK|11 KUCHTA|19 CHORÝ",
        "sel_denmark": "16 HERMANSEN|18 BAH|2 ANDERSEN|3 NELSSON|5 MÆHLE|21 HJULMAND|23 HØJBJERG|10 ERIKSEN|8 ISAKSEN|9 HØJLUND|14 DAMSGAARD|22 RØNNOW|4 HØGSBERG|12 FROHOLDT|11 OSULA|20 DREYER",
        "sel_dr_congo": "1 MPASI|2 WAN-BISSAKA|22 MBEMBA|4 TUANZEBE|26 MASUAKU|8 MOUTOUSSAMY|18 PICKEL|10 BONGONDA|13 MESCHACK|17 BAKAMBU|20 WISSA|16 FAYULU|24 KALULU|25 KAYEMBE|19 MAYELE|11 KAKUTA",
        "sel_ecuador": "1 GALÍNDEZ|17 PRECIADO|6 PACHO|3 HINCAPIÉ|7 ESTUPIÑÁN|23 M. CAICEDO|21 FRANCO|10 KENDRY|19 PLATA|13 VALENCIA|9 YEBOAH ZAMORA|12 RAMÍREZ|2 TORRES|15 VITE|11 RODRÍGUEZ|16 J. CAICEDO",
        "sel_egypt": "1 ELSHENAWY|3 HANY|5 RABIA|6 ABDELMONEIM|13 FATOUH|14 FATHY|19 ATTIA|8 ASHOUR|10 SALAH|22 MARMOUSH|7 TREZEGUET|23 SHOUBIR|2 YASSER|17 LASHIN|25 ZIZO|20 ADEL",
        "sel_england": "1 PICKFORD|24 JAMES|5 STONES|6 GUÉHI|3 O'REILLY|4 RICE|8 ANDERSON|10 BELLINGHAM|7 SAKA|9 KANE|11 RASHFORD|13 HENDERSON|2 KONSA|16 MAINOO|18 GORDON|19 WATKINS",
        "sel_france": "16 MAIGNAN|5 KOUNDÉ|4 UPAMECANO|17 SALIBA|19 HERNANDEZ|8 TCHOUAMÉNI|13 KANTÉ|24 CHERKI|11 OLISE|10 MBAPPÉ|7 DEMBÉLÉ|1 SAMBA|15 KONATÉ|14 RABIOT|9 THURAM|12 BARCOLA",
        "sel_germany": "1 NEUER|6 KIMMICH|2 RÜDIGER|4 TAH|22 RAUM|8 GORETZKA|17 WIRTZ|10 MUSIALA|19 SANÉ|7 HAVERTZ|14 BEIER|12 BAUMANN|15 SCHLOTTERBECK|5 PAVLOVIĆ|26 UNDAV|11 WOLTEMADE",
        "sel_ghana": "16 ASARE|2 SEIDU|4 ADJETEY|18 OPOKU|14 MENSAH|5 PARTEY|15 OWUSU|11 SEMENYO|7 FATAWU|9 AYEW|22 KAMALDEEN|1 ZIGI|17 BABA|3 YIRENKYI|19 WILLIAMS|24 NUAMAH",
        "sel_greece": "1 VLACHODIMOS|15 ROTA|5 RETSOS|17 HATZIDIAKOS|21 TSIMIKAS|23 SIOPIS|16 ZAFEIRIS|20 MANTALOS|7 MASOURAS|11 TETTEH|10 TZOLIS|12 TZOLAKIS|3 KOULIERAKIS|8 MOUZAKITIS|9 KOSTOULAS|19 KARETSAS",
        "sel_haiti": "1 PLACIDE|2 ARCUS|4 ADÉ|5 DELCROIX|8 EXPÉRIENCE|17 JEAN-JACQUES|6 SAINTE|10 BELLEGARDE|11 LOUICIUS|9 NAZON|7 ÉTIENNE JR|12 PIERRE|22 DUVERNE|25 SIMON|20 PIERROT|18 ISIDOR",
        "sel_iran": "1 BEIRANVAND|23 RAMIN|13 KANANI|4 SHOJA|5 MOHAMMADI|6 EZATOLAHI|14 GHODDOS|7 JAHANBAKHSH|18 AMIRHOSSEIN|9 TAREMI|10 GHAYEDI|12 PAYAM|3 HAJISAFI|8 MOHEBBI|20 SHAHRIYAR|11 ALIPOUR",
        "sel_iraq": "12 JALAL|3 HUSSEIN|2 REBIN|4 ZAID T.|23 DOSKI|8 IBRAHIM|16 AL-AMMARI|14 IQBAL|21 MARKO|18 AYMEN|17 ALI J.|1 FAHAD|6 MUNAF|7 YOUSSEF|10 MOHANAD|9 AL-HAMADI",
        "sel_ireland": "1 KELLEHER|2 COLEMAN|4 O'SHEA|22 COLLINS|3 MANNING|6 MOLUMBY|14 TAYLOR|8 AZAZ|20 OGBENE|7 PARROTT|21 SZMODICS|23 TRAVERS|5 O'BRIEN|17 KNIGHT|10 IDAH|9 KENNY",
        "sel_italy": "1 DONNARUMMA|23 MANCINI|21 BASTONI|13 CALAFIORI|3 DIMARCO|8 TONALI|5 LOCATELLI|18 BARELLA|7 POLITANO|9 RETEGUI|11 KEAN|12 CARNESECCHI|4 SPINAZZOLA|17 FRATTESI|10 RASPADORI|15 ESPOSITO",
        "sel_ivory_coast": "1 Y. FOFANA|17 DOUÉ|7 KOSSOUNOU|21 NDICKA|3 KONAN|8 KESSIÉ|18 SANGARÉ|6 FOFANA|15 AMAD|22 GUESSAND|10 ADINGRA|23 LAFONT|5 SINGO|4 SERI|19 PÉPÉ|14 DIAKITÉ",
        "sel_japan": "1 SUZUKI|2 SUGAWARA|22 TOMIYASU|4 ITAKURA|21 H. ITO|7 TANAKA|15 KAMADA|10 DOAN|8 KUBO|18 UEDA|11 MAEDA|12 OSAKO|5 NAGATOMO|14 ITO|19 OGAWA|6 MACHINO",
        "sel_jordan": "1 YAZEED|23 EHSAN|5 ALARAB|3 NASIB|2 ABU HASHEESH|14 RAJA'EI|8 ALRAWABDEH|21 NIZAR|10 ALTAMARI|9 OLWAN|13 ALMARDI|22 ALFAKHORI|19 SA'ED|15 SA'DEH|7 ABU ZRAIQ|11 ODEH",
        "sel_mali": "16 D. DIARRA|2 TRAORÉ|15 FOFANA|6 NIAKATÉ|3 DANTÉ|10 BISSOUMA|4 HAIDARA|19 DOUMBIA|7 NENE|9 TOURÉ|17 SINAYOKO|1 DIAWARA|13 DOUCOURÉ|23 DIENG|14 CAMARA|21 G. DIARRA",
        "sel_mexico": "1 RANGEL|2 SÁNCHEZ|3 MONTES|5 VÁSQUEZ|23 GALLARDO|7 ROMO|17 ORBELÍN|24 CHÁVEZ|25 ALVARADO|9 RAÚL|10 VEGA|13 OCHOA|4 ÁLVAREZ|19 MORA|11 GIMÉNEZ|16 QUIÑONES",
        "sel_morocco": "1 BONO|2 HAKIMI|5 SAADANE|18 RIAD|3 MAZRAOUI|4 AMRABAT|8 OUNAHI|23 EL KHANNOUSS|10 BRAHIM|20 EL KAABI|9 RAHIMI|12 EL KAJOUI|19 BELAMMARI|11 SAIBARI|21 AMAIMOUNI|17 SBAI",
        "sel_netherlands": "1 VERBRUGGEN|22 DUMFRIES|4 VAN DIJK|15 VAN DE VEN|5 AKÉ|21 DE JONG|8 GRAVENBERCH|14 REIJNDERS|18 MALEN|10 MEMPHIS|11 GAKPO|23 FLEKKEN|6 VAN HECKE|20 KOOPMEINERS|9 WEGHORST|17 LANG",
        "sel_new_zealand": "1 CROCOMBE|2 PAYNE|5 BOXALL|4 BINDON|13 CACACE|6 BELL|8 STAMENIC|11 JUST|17 BARBAROUSES|9 WOOD|7 ROGERSON|12 PAULSEN|26 SMITH|10 SINGH|18 WAINE|21 RANDALL",
        "sel_nigeria": "23 NWABALI|2 OSAYI-SAMUEL|6 AJAYI|21 BASSEY|3 SANUSI|4 NDIDI|8 ONYEKA|17 IWOBI|11 CHUKWUEZE|9 OSIMHEN|7 LOOKMAN|1 UZOHO|13 ONYEMAECHI|18 ONYEDIKA|15 SIMON|22 ADAMS",
        "sel_norway": "1 NYLAND|16 HOLMGREN|3 AJER|4 ØSTIGÅRD|5 MØLLER WOLFE|8 BERGE|6 BERG|10 ØDEGAARD|7 SØRLOTH|9 HAALAND|20 NUSA|13 SELVIK|15 BJØRKAN|22 BOBB|11 STRAND LARSEN|26 RYERSON",
        "sel_panama": "22 MOSQUERA|23 MURILLO|4 ESCOBAR|16 ANDRADE|15 DAVIS|20 GODOY|8 CARRASQUILLA|11 BÁRCENAS|9 RODRÍGUEZ|17 FAJARDO|24 LONDOÑO|1 MEJÍA|3 CÓRDOBA|19 QUINTERO|18 WATERMAN|10 ISMAEL",
        "sel_paraguay": "1 FERNÁNDEZ|4 CÁCERES|15 GÓMEZ|3 ALDERETE|6 ALONSO|14 CUBAS|16 BOBADILLA|10 ALMIRÓN|17 R. GAMARRA|9 SANABRIA|19 ENCISO|12 GILL|5 BALBUENA|7 SOSA|21 ÁVALOS|18 ARCE",
        "sel_peru": "1 GALLESE|17 ADVÍNCULA|5 ZAMBRANO|15 GARCÉS|4 LÓPEZ|13 TAPIA|23 AQUINO|18 CARRILLO|7 POLO|9 GUERRERO|11 REYNA|12 CÁCEDA|2 ABRAM|10 PEÑA|14 LAPADULA|20 FLORES",
        "sel_poland": "1 GRABARA|2 CASH|3 WIŚNIEWSKI|5 BEDNAREK|14 KIWIOR|10 ZIELIŃSKI|8 MODER|20 SZYMAŃSKI|13 KAMIŃSKI|9 LEWANDOWSKI|21 ZALEWSKI|22 DRĄGOWSKI|4 KĘDZIORA|6 SLISZ|7 ŚWIDERSKI|23 PIĄTEK",
        "sel_portugal": "1 COSTA|20 CANCELO|3 DIAS|14 INÁCIO|25 MENDES|23 VITINHA|8 FERNANDES|10 BERNARDO|18 NETO|7 RONALDO|17 LEÃO|12 SÁ|5 DALOT|15 NEVES|11 FÉLIX|9 RAMOS",
        "sel_qatar": "22 BARSHAM|2 PEDRO|16 KHOUKHI|3 L.MENDES|14 HOMAM|6 A. AZIZ|12 KARIM|23 MADIBO|10 ALHAYDOS|19 ALMOEZ|11 AFIF|21 SALAH|5 JASSEM|20 FATHY|7 ALAAELDIN|9 MUNTARI",
        "sel_saudi_arabia": "21 ALOWAIS|12 SAUD|5 ALTAMBAKTI|4 ALAMRI|13 NAWAF|23 KANNO|6 NASSER|7 MUSAB|8 AIMAN|9 FERAS|10 SALEM|1 ALAQIDI|3 LAJAMI|15 ALKHAIBARI|11 ALSHEHRI|19 ALHAMDDAN",
        "sel_scotland": "1 GUNN|2 HICKEY|5 HANLEY|6 TIERNEY|3 ROBERTSON|7 MCGINN|4 MCTOMINAY|11 CHRISTIE|17 DOAK|9 DYKES|10 ADAMS|21 GORDON|26 MCKENNA|23 MCLEAN|20 SHANKLAND|18 HIRST",
        "sel_senegal": "16 MENDY|15 DIATTA|3 KOULIBALY|19 NIAKHATÉ|14 JAKOBS|5 GANA|8 LAMINE|26 GUEYE|18 ISMAÏLA|11 JACKSON|10 MANÉ|23 DIAW|4 SECK|17 SARR|13 NDIAYE|9 BAMBA",
        "sel_serbia": "1 RAJKOVIĆ|16 ERAKOVIĆ|4 MILENKOVIĆ|3 PAVLOVIĆ|22 TERZIĆ|5 GRUJIĆ|10 LUKIĆ|20 SAMARDŽIĆ|14 ŽIVKOVIĆ|8 JOVIĆ|11 KOSTIĆ|21 PETROVIĆ|13 VELJKOVIĆ|6 GUDELJ|7 RADONJIĆ|9 RATKOV",
        "sel_slovenia": "1 VEKIĆ|2 KARNIČNIK|6 BIJOL|21 DRKUŠIĆ|13 JANŽA|10 ELŠNIK|22 GNEZDA ČERIN|11 SEŠLAR|15 ŠTURM|9 ŠPORAR|7 VERBIČ|16 TURK|3 BALKOVEC|8 LOVRIĆ|17 MLAKAR|18 VIPOTNIK",
        "sel_south_africa": "1 WILLIAMS|20 MUDAU|19 SIBISI|14 MBOKAZI|6 MODIBA|4 MOKOENA|13 SITHOLE|11 ZWANE|10 MOFOKENG|9 FOSTER|7 APPOLLIS|22 GOSS|21 OKON|5 MBATHA|17 MAKGOPA|15 RAYNERS",
        "sel_south_korea": "1 KIM SEUNGGYU|22 SEOL YOUNGWOO|4 KIM MINJAE|15 KIM MOONHWAN|13 LEE TAESEOK|6 HWANG INBEOM|10 LEE JAESUNG|19 LEE KANGIN|11 HWANG HEECHAN|9 CHO GUESUNG|7 SON HEUNGMIN|21 JO HYEONWOO|16 PARK JINSEOB|8 PAIK SEUNGHO|18 OH HYEONGYU|20 YANG HYUNJUN",
        "sel_spain": "23 UNAI SIMÓN|12 PORRO|22 CUBARSÍ|14 LAPORTE|24 CUCURELLA|16 RODRIGO|8 FABIÁN|20 PEDRI|19 LAMINE YAMAL|21 OYARZABAL|17 WILLIAMS JR.|1 RAYA|5 LLORENTE|9 GAVI|7 FERRAN|10 OLMO",
        "sel_sweden": "23 NORDFELDT|8 SVENSSON|3 LINDELÖF|4 HIEN|5 GUDMUNDSSON|19 SVANBERG|16 KARLSTRÖM|18 AYARI|11 ELANGA|17 GYÖKERES|9 ISAK|12 JOHANSSON|15 STARFELT|7 BERGVALL|25 NILSSON|26 ALI",
        "sel_switzerland": "1 KOBEL|3 WIDMER|5 AKANJI|4 ELVEDI|13 RODRÍGUEZ|10 XHAKA|8 FREULER|6 ZAKARIA|11 NDOYE|7 EMBOLO|17 VARGAS|12 MVOGO|18 CÖMERT|22 RIEDER|23 AMDOUNI|19 OKAFOR",
        "sel_tunisia": "16 DAHMEN|20 VALERY|3 TALBI|6 BRONN|2 ABDI|17 SKHIRI|10 HANNIBAL|25 SLIMANE|8 SAAD|19 CHAOUAT|7 ACHOURI|1 CHAMAKH|12 BEN OUANES|11 GHARBI|9 MASTOURI|18 ELLOUMI",
        "sel_turkiye": "23 UĞURCAN|2 ÇELİK|3 DEMİRAL|4 ÇAĞLAR|20 KADIOĞLU|10 ÇALHANOĞLU|6 KÖKÇÜ|16 İSMAİL|8 ARDA GÜLER|21 BARIŞ|11 YILDIZ|1 MERT|18 MÜLDÜR|22 KAAN|7 AKTÜRKOĞLU|17 KAHVECİ",
        "sel_ukraine": "12 TRUBIN|22 TYMCHYK|13 ZABARNYI|5 BONDAR|16 MYKOLENKO|21 KALIUZHNYI|18 YARMOLIUK|17 SUDAKOV|15 TSYGANKOV|19 VANAT|20 ZUBKOV|1 NESHCHERET|4 SVATOK|10 SHAPARENKO|9 YAREMCHUK|11 PONOMARENKO",
        "sel_uruguay": "1 ROCHET|13 VARELA|4 ARAÚJO|2 GIMÉNEZ|16 OLIVERA|6 BENTANCUR|8 VALVERDE|10 DE ARRASCAETA|11 PELLISTRI|9 NÚÑEZ|18 RODRÍGUEZ|23 MUSLERA|17 VIÑA|5 UGARTE|21 VIÑAS|19 AGUIRRE",
        "sel_usa": "1 TURNER|2 DEST|3 RICHARDS|13 REAM|5 ROBINSON|4 ADAMS|8 MCKENNIE|7 REYNA|21 WEAH|20 BALOGUN|10 PULISIC|24 FREESE|22 MCKENZIE|17 TILLMAN|9 PEPI|11 AARONSON",
        "sel_uzbekistan": "1 YUSUPOV|3 ALIJONOV|2 KHUSANOV|5 ASHURMATOV|4 SAYFIEV|7 SHUKUROV|9 XAMROBEKOV|8 ISKANDEROV|22 FAYZULLAEV|14 SHOMURODOV|11 URUNOV|12 NEMATOV|13 NASRULLAEV|17 KHAMDAMOV|21 SERGEEV|20 AMONOV",
        "sel_venezuela": "22 ROMO|14 ARAMBURU|2 FERRARESI|3 ÁNGEL|21 GONZÁLEZ|6 HERRERA|13 JOSÉ MARTÍNEZ|7 SAVARINO|17 JOSEF MARTÍNEZ|23 RONDÓN|10 SOTELDO|1 FARÍÑEZ|4 MEJÍAS|8 RINCÓN|9 CÁDIZ|20 BELLO",
        "sel_wales": "1 DARLOW|3 WILLIAMS|4 LAWLOR|6 RODON|2 DASILVA|5 AMPADU|17 J. JAMES|8 WILSON|7 BROOKS|11 JOHNSON|20 D. JAMES|12 WARD|13 CABANGO|22 SHEEHAN|9 KOUMAS|10 CULLEN",
    ]
}
extension MatchRoster {
    static let clubs1: [String: String] = [
        "boca": "1 MONTERO|3 BLANCO|32 COSTA|2 DI LOLLO|17 LOZANO|25 ASCACÍBAR|5 PAREDES|10 ARANDA|16 MERENTIEL|28 BAREIRO|11 ROMERO|12 BREY|4 FIGAL|8 BELMONTE|9 GIMÉNEZ|30 VALENCIA",
        "river": "41 S. BELTRÁN|21 ACUÑA|30 OTAMENDI|28 MARTÍNEZ QUARTA|29 MONTIEL|6 MORENO|8 ARAMBARRI|23 ALMADA|10 CORREA|9 DRIUSSI|18 L. BELTRÁN|33 CENTURIÓN|13 RIVERO|15 VERA|19 BORRÉ|32 RUBERTO",
        "racing": "25 CAMBESES|18 ESPINO|3 DI CÉSARE|23 COLOMBO|14 BARINAGA|5 KRANEVITTER|11 ZARACHO|10 MILJEVIĆ|17 CONECHNY|9 MARTÍNEZ|7 VERGARA|30 TAGLIAMONTE|4 CANNAVO|8 FORNERIS|21 CARBONI|22 TORRES",
        "inde": "33 REY|22 ZABALA|36 VALDEZ|2 CALDERÓN|4 ARIAS|23 MARCONE|14 MILLÁN|10 CABRAL|19 ABALDO|6 ÁVILA|7 MONTIEL|77 MELE|29 GODOY|40 MALCORRA|11 MACHUCA|9 MORALES",
        "sanlo": "20 ALTAMIRANO|6 DE RITIS|23 HERNÁNDEZ|16 CORUJO|30 ARIAS|5 PERRUZZI|24 TRIPICHIO|38 FARÍAS|11 REALI|9 CUELLO|7 CERUTTI|25 DEVECCHI|2 ARBOLEDA|8 INSAURRALDE|18 HERAZO|28 BARRIOS",
        "velez": "1 MARCHIORI|3 GÓMEZ|16 MAGALLÁN|2 MAMMANA|4 GARCÍA|5 BAEZA|8 ROBERTONE|10 VALDÉS|11 PELLEGRINI|77 MARTÍNEZ|17 VERÓN|25 SANGUINETTI|32 SILVERO|22 LANZINI|15 GODOY|37 POLICELLA",
        "estu": "1 IACOVICH|13 BENEDETTI|26 FUNES MORI|14 GONZÁLEZ PÍREZ|20 MEZA|21 PIOVI|8 NEVES|7 SOSA|18 CETRÉ|9 CARRILLO|10 PALACIOS|12 BORZONE|4 NÚÑEZ|22 CASTRO|27 ALARIO|32 CORREA",
        "rosa": "23 LEDESMA|3 SÁNDEZ|13 ÁVILA|15 MALLO|32 CORONEL|5 IBARRA|20 PIZARRO|28 FERNÁNDEZ|8 CAMPAZ|9 RUBEN|11 DI MARÍA|1 WERNER|6 KOMAR|31 NAVARRO|22 COPETTI|10 CERVI",
        "newells": "21 ARIAS|3 LUCIANO|2 GLAVINOVICH|17 GIANNETTI|24 ESCOBAR|5 REGIARDO|8 SOTELO|10 ACUÑA|32 SOLARI|9 CÓCCARO|7 MAZZANTTI|30 REINATTI|4 MONTERO|15 SOÑORA|18 GARCÍA|99 RAMÍREZ",
        "hura": "1 GALÍNDEZ|25 IBÁÑEZ|6 PEREYRA|21 NERVO|2 BLONDEL|5 FERNÁNDEZ CEDRÉS|8 GIL|10 ROMERO|7 CORTÉS|9 CAICEDO|23 PUSSETTO|32 MEZA|4 VERA|15 WALLER|33 BARTICCIOTTO|17 BISANZ",
        "argentinos": "25 CORTÉS|20 PRIETO|16 ÁLVAREZ|4 GODOY|14 CORONEL|5 CARRIZO|8 LÓPEZ MUÑOZ|11 OROZ|29 VIVEROS|27 MOLINA|9 VERÓN|1 MANGIAUT|26 BRAVO|10 FLORENTÍN|19 GIMÉNEZ|7 PORCEL",
        "banfield": "25 SANTILLI|19 CANO|6 MERIANO|14 PAZ|4 ALFARO|8 RÍOS|10 GÓMEZ|11 ÁLVAREZ|7 PIÑERO|9 BALBOA|22 MACHADO|50 RODRÍGUEZ|29 IRIBARREN|20 ADORYÁN|28 HERNÁNDEZ|30 ANSELMO",
        "platense": "30 COZZANI|3 SILVA|31 CUESTA|13 VÁZQUEZ|4 LAGOS|5 GÓMEZ|24 BARRIOS|10 ZAPIOLA|16 TOGNI|9 NASIF|7 MAINERO|1 BUSTOS|25 SABORIDO|23 HEREDIA|21 LOTTI|20 GIMÉNEZ",
        "lanus": "26 LOSADA|6 MARCICH|13 CANALE|24 IZQUIERDOZ|3 MORGANTINI|5 PEÑA BIAFORE|30 CARDOZO|10 MORENO|77 BESOZZI|19 VALOIS|11 SALVIO|1 PETROLI|33 GUIDARA|8 WATSON|18 CHAVERO|37 DE MARTIS",
        "belgrano": "25 CARDOZO|3 SPÖRLE|16 RICCA|14 MORALES|26 BENÍTEZ|5 LONGO|20 VÁZQUEZ|10 ZELARAYÁN|22 FERNÁNDEZ|9 PASSERINI|24 RIGONI|23 VICENTINI|2 MALDONADO|21 SÁNCHEZ|29 MELANO|37 GUTIÉRREZ",
        "talleres": "32 UNSAIN|23 BÁEZ|3 MAIDANA|4 CATALÁN|20 SCHOTT|8 FATTORI|5 GALARZA|19 CRISTALDO|11 DEPIETRI|17 ÁLVAREZ|7 VALOYES|1 BARBI|2 CHAMORRO|15 SFORZA|37 RICK|49 DÁVILA",
        "aldosivi": "23 CHICCO|13 CUFRÉ|2 SIGALI|25 BREITENBRUCH|14 LÓPEZ|5 LINARES|19 CASTRO|10 GAITÁN|7 GUZMÁN|9 CORDERO|21 GODOY|42 ACOSTA|4 GONZÁLEZ|8 GARCÍA|16 DADÍN|29 VOMBERGAR",
        "atletico_tucuman": "25 DURSO|32 INFANTE|20 SUSO|6 FERRARI|24 DI PLÁCIDO|8 HAM|11 TESURI|28 COMPAGNUCCI|14 CANELO|9 DÍAZ|7 BENÍTEZ|1 INGOLOTTI|33 GONZÁLEZ|23 LAMÉNDOLA|35 ABELDAÑO|15 GRANILLO",
        "barracas_central": "1 ESPÍNOLA|6 INSÚA|32 TOBIO|2 CAPRARO|4 MARTÍNEZ|5 MILOC|19 ARCE|10 TAPIA|11 BRIASCO|9 MORALES|21 GAMBA|30 MIÑO|14 JAPPERT|33 MARONI|20 CANDIA|77 BRUERA",
        "central_cordoba": "1 AGUERRE|3 MARCHI|6 MANSILLA|2 MACIEL|13 GÓMEZ|5 CRAVERO|8 JUÁREZ|10 IACOBELLIS|28 SEQUEIRA|9 VARALDO|7 BARRERA|25 VALLEJOS|23 CÁCERES|22 VERA|19 NAYA|27 SANTOS",
        "defensa_justicia": "1 BORGOGNO|3 ROMÁN|21 MARTÍNEZ|29 D. FERNÁNDEZ|33 SOUTO|5 LÓPEZ|8 PÉREZ|10 MOLINAS|25 ALTAMIRA|9 L. FERNÁNDEZ|17 HAUSCH|36 AMADÉ|6 BURDÍN|26 LUCCO|11 PERROTTA|24 GUTIÉRREZ",
        "riestra": "1 ARCE|13 GALLO|6 GARIGLIO|2 QUINTANA|15 SANSOTRE|14 MONJE|8 CÉLIZ|10 SÁNCHEZ|11 DÍAZ|9 BENEGAS|7 ALONSO|12 LÓPEZ|3 TOVO|16 WATSON|32 FLORES|29 GRANEROS",
        "estudiantes_rc": "1 BRUERA|28 COBOS|2 MAFFINI|6 ANTONINI|4 FENOGLIO|5 CABRERA|8 ROSANÉ|19 TALPONE|32 BAJAMICH|50 ÁBILA|11 GARNERONE|43 LASTRA|30 OJEDA|40 LO CELSO|9 FERREIRA|77 HESAR",
        "gimnasia_lp": "23 INSFRÁN|22 MELLUSO|4 GIAMPAOLI|13 CONTI|31 BARROS SCHELOTTO|5 MIRAMÓN|8 FERNÁNDEZ|18 SEOANE|17 JANSON|29 AUZMENDI|7 PANARO|15 CASTILLO|25 STEIMBACH|16 MAX|11 MERLO|32 TORRES",
        "gimnasia_mendoza": "23 RIGAMONTI|3 RECALDE|6 GONZÁLEZ|2 MONDINO|22 FRANCO|5 BARBOZA|21 ANTONINI|28 O'CONNOR|11 RODRÍGUEZ|29 MÓDICA|7 CINGOLANI|31 PETRUCHI|4 MUÑOZ|8 VARGAS|27 ARMOA|35 SIMONI",
        "independiente_rivadavia": "12 MACAGNO|3 ELORDI|40 VILLALBA|2 COSTA|28 VIGO|5 BOTTARI|8 BUCCA|10 FERNÁNDEZ|17 SALAS|9 ARCE|7 RAMIS|30 BOLCATO|42 STUDER|25 FLORENTÍN|19 ATENCIO|43 SARTORI",
        "instituto": "29 LEDESMA|3 SOSA|6 ALARCÓN|26 MOSEVICH|2 DE LA FUENTE|5 MOYANO|13 MÉNDEZ|10 LUNA|8 ACEVEDO|9 SUÁREZ|7 GUERRA|35 SITTARO|30 GALVÁN|14 VIERA|11 FONSECA|17 TISSERA",
        "sarmiento": "1 ARBOLEDA|77 PASQUINI|2 INSAURRALDE|6 ARTURIA|4 CABRERA|5 GARCÍA|14 MARTÍNEZ|8 SALLE|22 GONZÁLEZ|9 CHURÍN|10 RENTERÍA|12 AYALA|44 ORIHUELA|15 ZABALA|7 MAGNÍN|24 HERRERA",
        "tigre": "12 ZENOBIO|24 ÁLVAREZ|2 LASO|20 BARRIONUEVO|4 MORENO|5 LEYES|7 RIVERO|10 SARALEGUI|22 LÓPEZ|29 RUSSO|18 FERNÁNDEZ|26 MORALES|17 SOTO|28 MARTÍNEZ|19 OVIEDO|33 MÉNDEZ",
        "union": "21 MANSILLA|11 DEL BLANCO|3 CORVALÁN|2 RODRÍGUEZ|35 VARGAS|5 MENOSSI|30 PITTÓN|20 PALACIOS|7 FRAGAPANE|25 TARRAGONA|10 GONZÁLEZ|28 GOMES GERTH|32 PAZ|27 ROLDÁN|19 ESTIGARRIBIA|31 AGUIRRE",
        "mci": "1 DONNARUMMA|21 AÏT-NOURI|24 GVARDIOL|3 DIAS|6 GUÉHI|5 ANDERSON|17 FERNÁNDEZ|47 FODEN|11 DOKU|9 HAALAND|42 SEMENYO|28 RULLI|27 NUNES|10 CHERKI|7 NDIAYE|37 ALLAN",
        "mun": "1 LAMMENS|23 SHAW|6 MARTÍNEZ|4 DE LIGT|2 DALOT|20 BALEBA|37 MAINOO|8 FERNANDES|9 RASHFORD|30 ŠEŠKO|19 MBEUMO|22 HEATON|15 YORO|25 UGARTE|10 CUNHA|16 AMAD",
        "liv": "1 ALISSON|6 KERKEZ|4 VAN DIJK|2 GOMEZ|30 FRIMPONG|38 GRAVENBERCH|10 MAC ALLISTER|8 SZOBOSZLAI|18 GAKPO|9 ISAK|29 BARCOLA|25 MAMARDASHVILI|12 BRADLEY|7 WIRTZ|14 CHIESA|22 EKITIKE",
        "ars": "1 RAYA|33 CALAFIORI|6 GABRIEL|2 SALIBA|12 TIMBER|41 RICE|36 ZUBIMENDI|8 ØDEGAARD|20 MADUEKE|14 GYÖKERES|7 SAKA|13 KEPA|4 WHITE|10 EZE|17 TZOLIS|29 HAVERTZ",
        "che": "1 MARTÍNEZ|21 HATO|6 COLWILL|3 FOFANA|24 JAMES|25 CAICEDO|4 BARCO|10 PALMER|11 GITTENS|9 JOÃO PEDRO|7 PEDRO NETO|39 PENDERS|27 GUSTO|45 LAVIA|22 EMEGHA|41 ESTÊVÃO",
        "tot": "31 KINSKÝ|13 UDOGIE|37 VAN DE VEN|5 SENESI|23 PEDRO PORRO|16 TONALI|8 GALLAGHER|10 MADDISON|22 MARMOUSH|19 SOLANKE|20 KUDUS|39 DÚBRAVKA|3 ROBERTSON|30 BENTANCUR|11 TEL|21 KULUSEVSKI",
        "new": "1 POPE|3 HALL|4 BOTMAN|5 SCHÄR|2 LIVRAMENTO|6 GONZÁLEZ|41 RAMSEY|67 MILEY|11 BARNES|9 WISSA|19 ELANGA|21 HORNÍČEK|33 BURN|28 WILLOCK|17 TOURÉ|10 OSULA",
        "avl": "1 SUZUKI|22 MAATSEN|14 TORRES|5 MINGS|2 CASH|8 KAMARA|24 ONANA|7 MCGINN|17 GARNACHO|11 JACKSON|10 BUENDÍA|40 BIZOT|13 RUGGERI|27 GORETZKA|18 ABRAHAM|19 MBAYE",
        "whu": "1 HERMANSEN|18 BOIRO|3 KILMAN|15 MAVROPANOS|2 WALKER-PETERS|4 ÁLVAREZ|28 SOUČEK|7 ENGELS|10 SOLOMON|11 CASTELLANOS|20 BOWEN|23 AREOLA|5 MORATO|27 MAGASSA|9 PIROE|22 CORNET",
        "eve": "1 PICKFORD|16 MYKOLENKO|4 BRANTHWAITE|6 TARKOWSKI|2 MAITLAND-NILES|37 GARNER|23 NØRGAARD|8 DEWSBURY-HALL|10 GREALISH|11 BARRY|22 JOHNSON|12 TRAVERS|5 KEANE|24 ALCARAZ|19 GEORGE|20 DIBLING",
        "bou": "1 PETROVIĆ|3 TRUFFERT|14 SILVA|18 DIAKITÉ|15 SMITH|4 COOK|8 SCOTT|10 CHRISTIE|19 KLUIVERT|9 EVANILSON|11 GANNON-DOAK|20 DI GREGORIO|6 SOLER|12 ADAMS|22 KROUPI|37 RAYAN",
        "bre": "1 KELLEHER|3 HENRY|4 VAN DEN BERG|22 COLLINS|33 KAYODE|27 JANELT|8 JENSEN|24 DAMSGAARD|7 SCHADE|9 THIAGO|11 OUATTARA|12 VALDIMARSSON|20 AJER|18 SANGARÉ|13 WILSON|19 ANTHONY",
        "cry": "1 HENDERSON|3 MITCHELL|26 RICHARDS|5 DISASI|17 TOMIYASU|8 LERMA|20 WHARTON|18 KAMADA|7 SARR|14 MATETA|24 OSORIO|44 BENÍTEZ|4 RIAD|19 HUGHES|9 NKETIAH|22 STRAND LARSEN",
        "ful": "1 LENO|33 ROBINSON|3 BASSEY|5 ANDERSEN|2 TETE|16 BERGE|17 IWOBI|32 SMITH ROWE|11 KEVIN|9 MUNIZ|14 BOBB|23 LECOMTE|21 CASTAGNE|10 CAIRNEY|7 GARCÍA|18 KUSI-ASARE",
        "lei": "1 STOLARCZYK|33 THOMAS|4 NELSON|5 OKOLI|26 COULIBALY|6 LUNDSTRAM|25 PAGE|8 CHAPLIN|23 WATSON|17 RIIS|14 DE CORDOVA-REID|21 RAVIZZOLI|15 SOUTTAR|36 BRAYBROOKE|9 BRISTRIĆ|11 CULLEN",
        "nfo": "26 SELS|3 WILLIAMS|5 MURILLO|31 MILENKOVIĆ|34 AINA|6 SANGARÉ|8 DOMÍNGUEZ|10 GIBBS-WHITE|7 HUDSON-ODOI|9 WOOD|14 NDOYE|12 JOHN VICTOR|27 MUÑOZ|22 YATES|11 IGOR JESUS|19 DELAP",
        "sou": "1 PERETZ|3 MANNING|5 STEPHENS|15 WOOD|2 ROERSLEV|4 DOWNES|8 JANDER|10 AZAZ|23 EDOZIE|9 LARIN|18 FELLOWS|32 RAMSDALE|14 BREE|30 WARD-PROWSE|11 DOBBIN|28 MUBAMA",
        "wol": "1 SÁ|3 BUENO|24 TOTI|15 MOSQUERA|2 TRIPPIER|7 ANDRÉ|5 MUNETSI|20 DOYLE|11 TRAORÉ|9 JIMÉNEZ|10 ARMSTRONG|13 VIRGÍNIA|34 DJIGA|27 BELLEGARDE|19 SAÏD|21 GOMES",
    ]
}
extension MatchRoster {
    static let clubs2: [String:String] = [
        "rma": "1 COURTOIS|2 CARVAJAL|3 MILITÃO|22 RÜDIGER|18 CARRERAS|8 VALVERDE|14 TCHOUAMÉNI|5 BELLINGHAM|11 RODRYGO|10 MBAPPÉ|7 VINI JR.|13 LUNIN|24 HUIJSEN|30 MASTANTUONO|16 GONZALO|21 BRAHIM",
        "fcb": "13 JOAN GARCÍA|23 KOUNDÉ|4 ARAÚJO|5 CUBARSÍ|3 BALDE|8 PEDRI|21 DE JONG|20 DANI OLMO|10 LAMINE YAMAL|9 LEWANDOWSKI|11 RAPHINHA|25 SZCZĘSNY|24 ERIC GARCÍA|6 GAVI|7 FERRAN|14 RASHFORD",
        "atm": "13 OBLAK|16 MOLINA|2 GIMÉNEZ|17 HANCKO|3 RUGGERI|14 LLORENTE|6 KOKE|8 BARRIOS|7 GRIEZMANN|19 J. ÁLVAREZ|22 LOOKMAN|1 MUSSO|24 LE NORMAND|11 ALMADA|9 SØRLOTH|20 SIMEONE",
        "ath": "1 UNAI SIMÓN|12 ARESO|3 VIVIAN|14 LAPORTE|17 YURI|18 JAUREGIZAR|16 GALARRETA|8 SANCET|9 I. WILLIAMS|11 GURUZETA|10 N. WILLIAMS|27 PADILLA|4 PAREDES|24 PRADOS|21 SANNADI|22 SERRANO",
        "rso": "1 REMIRO|2 ARAMBURU|5 ZUBELDIA|31 JON MARTÍN|3 MUÑOZ|23 BRAIS MÉNDEZ|4 GORROTXATEGI|18 SOLER|14 KUBO|10 OYARZABAL|7 BARRENETXEA|13 MARRERO|16 ĆALETA-CAR|8 TURRIENTES|9 ÓSKARSSON|11 GUEDES",
        "sev": "1 VLACHODIMOS|2 CARMONA|3 AZPILICUETA|4 KIKE SALAS|12 SUAZO|18 AGOUMÉ|19 MENDY|20 SOW|7 ISAAC|9 ADAMS|10 ALEXIS|13 NYLAND|6 GUDELJ|8 JORDÁN|17 MAUPAY|21 EJUKE",
        "val": "25 AGIRREZABALA|12 CORREIA|5 TÁRREGA|4 NÚÑEZ|14 GAYÀ|8 JAVI GUERRA|18 PEPELU|10 ALMEIDA|16 DIEGO LÓPEZ|9 HUGO DURO|7 DANJUMA|1 DIMITRIEVSKI|3 COPETE|2 RODRÍGUEZ|15 BELTRÁN|6 SADIQ",
        "vil": "1 LUIZ JÚNIOR|8 FOYTH|15 MOURIÑO|12 VEIGA|23 CARDONA|10 PAREJO|18 GUEYE|14 COMESAÑA|19 PÉPÉ|9 MIKAUTADZE|7 GERARD|13 CONDE|4 MARÍN|20 MOLEIRO|22 AYOZE|21 OLUWASEYI",
        "bet": "1 VALLES|2 BELLERÍN|5 BARTRA|4 NATAN|23 FIRPO|20 LO CELSO|21 ROCA|22 ISCO|7 ANTONY|19 CUCHO|10 ABDE|25 PAU LÓPEZ|16 GÓMEZ|8 FORNALS|9 ÁVILA|11 BAKAMBU",
        "gir": "13 GAZZANIGA|2 RINCÓN|4 ARNAU|12 VITOR REIS|24 ÁLEX MORENO|23 IVÁN MARTÍN|20 WITSEL|14 ECHEVERRI|3 JOEL ROCA|19 VANAT|21 BRYAN GIL|22 TER STEGEN|17 BLIND|11 LEMAR|7 STUANI|9 ABEL RUIZ",
        "ray": "13 BATALLA|2 RAȚIU|24 LEJEUNE|5 LUIZ FELIPE|3 CHAVARRÍA|7 ISI|6 CISS|23 Ó. VALENTÍN|12 ILIAS|10 CAMELLO|19 DE FRUTOS|1 CÁRDENAS|22 ESPINO|17 UNAI LÓPEZ|9 ALEMÃO|14 CARLOS MARTÍN",
        "psg": "39 SAFONOV|2 HAKIMI|5 MARQUINHOS|51 PACHO|25 NUNO MENDES|87 JOÃO NEVES|17 VITINHA|8 FABIÁN|14 DOUÉ|10 DEMBÉLÉ|7 KVARATSKHELIA|30 CHEVALIER|21 HERNÁNDEZ|33 ZAÏRE-EMERY|9 G. RAMOS|29 BARCOLA",
        "mar": "1 RULLI|28 PAVARD|5 BALERDI|21 AGUERD|33 EMERSON|27 TIMBER|23 HØJBJERG|19 KONDOGBIA|10 GREENWOOD|17 AUBAMEYANG|14 PAIXÃO|12 DE LANGE|32 MEDINA|18 VERMEEREN|9 GOUIRI|22 WEAH",
        "lyo": "1 GREIF|98 MAITLAND-NILES|22 MATA|19 NIAKHATÉ|3 TAGLIAFICO|6 TESSMANN|23 MORTON|8 TOLISSO|17 MOREIRA|9 ENDRICK|11 FOFANA|40 DESCAMPS|21 KLUIVERT|10 ŠULC|77 YAREMCHUK|37 NUAMAH",
        "mon": "1 HRÁDECKÝ|2 VANDERSON|5 KEHRER|3 DIER|12 CAIO HENRIQUE|15 CAMARA|6 ZAKARIA|10 GOLOVIN|24 ADINGRA|9 BALOGUN|31 ANSU FATI|16 KÖHN|22 SALISU|8 POGBA|14 BIERETH|29 BRUNNER",
        "lil": "1 ÖZER|12 MEUNIER|2 MANDI|4 ALEXSANDRO|15 PERRAUD|32 BOUADDI|21 ANDRÉ|10 HARALDSSON|7 FERNANDEZ-PARDO|9 GIROUD|28 PERRIN|16 BODART|18 MBEMBA|8 E. MBAPPÉ|29 IGAMANE|20 EDJOUMA",
        "ren": "30 SAMBA|95 FRANKOWSKI|97 JACQUET|3 BRASSIER|26 MERLIN|45 CAMARA|21 RONGIER|10 BLAS|11 AL-TAAMARI|9 LEPAUL|7 EMBOLO|50 SILISTRIE|24 ROUAULT|6 CISSÉ|70 NORDIN|77 ZABIRI",
        "len": "40 RISSER|2 AGUILAR|24 GRADIT|6 BAIDOO|14 UDOL|8 SANGARÉ|21 HAIDARA|28 THOMASSON|10 THAUVIN|11 ÉDOUARD|22 SAÏD|1 GURTNER|20 SARR|5 BULATOVIĆ|9 SAINT-MAXIMIN|19 SIMA",
        "nic": "80 DIOUF|92 CLAUSS|4 DANTE|64 BOMBITO|26 BARD|6 BOUDAOUI|24 VANHOUTTE|8 SANSON|25 CHO|11 WAHI|47 GOUVEIA|31 DUPÉ|2 ABDI|10 DIOP|90 KEVIN CARLOS|32 BOUDACHE",
        "nan": "1 LOPES|18 CENTONZE|6 AWAZIEM|3 COZZA|27 MACHADO|8 LEPENANT|21 KABA|20 CABELLA|37 GANAGO|19 EL ARABI|10 ABLINE|30 CARLGREN|24 GUILBERT|28 SISSOKO|31 MOHAMED|11 GUIRASSY",
        "str": "39 PENDERS|22 DOUÉ|6 DOUKOURÉ|5 ANSELMINO|32 BARCO|18 MWANGA|29 EL MOURABET|11 NANASI|19 ENCISO|9 PANICHELLI|25 YASSINE|1 JOHNSSON|3 CHILWELL|17 AMOUGOU|10 EMEGHA|15 FOFANA",
    ]
}
extension MatchRoster {
    static let clubs3: [String:String] = [
        "juv": "16 DI GREGORIO|27 CAMBIASO|3 BREMER|4 GATTI|15 KALULU|19 THURAM|5 LOCATELLI|22 MCKENNIE|10 YILDIZ|9 VLAHOVIĆ|7 CONCEIÇÃO|1 PERIN|6 KELLY|8 KOOPMEINERS|30 DAVID|20 OPENDA",
        "int": "1 SOMMER|32 DIMARCO|95 BASTONI|25 AKANJI|2 DUMFRIES|22 MKHITARYAN|20 ÇALHANOĞLU|23 BARELLA|9 THURAM|10 LAUTARO|11 LUIS HENRIQUE|13 MARTÍNEZ|6 DE VRIJ|7 ZIELIŃSKI|94 ESPOSITO|14 BONNY",
        "mil": "16 MAIGNAN|2 ESTUPIÑÁN|31 PAVLOVIĆ|46 GABBIA|23 TOMORI|12 RABIOT|14 MODRIĆ|19 FOFANA|10 LEÃO|7 GIMÉNEZ|11 PULISIC|1 TERRACCIANO|5 DE WINTER|4 RICCI|18 NKUNKU|9 FÜLLKRUG",
        "nap": "32 MILINKOVIĆ-SAVIĆ|17 OLIVERA|4 BUONGIORNO|13 RRAHMANI|22 DI LORENZO|8 MCTOMINAY|68 LOBOTKA|11 DE BRUYNE|7 NERES|19 HØJLUND|21 POLITANO|1 MERET|37 SPINAZZOLA|99 ANGUISSA|9 LUKAKU|27 ALISSON SANTOS",
        "rom": "99 SVILAR|3 ANGELIÑO|5 NDICKA|23 MANCINI|43 WESLEY|7 PELLEGRINI|4 CRISTANTE|17 KONÉ|21 DYBALA|9 DOVBYK|18 SOULÉ|95 GOLLINI|22 HERMOSO|61 PISILLI|11 FERGUSON|92 EL SHAARAWY",
        "laz": "94 PROVEDEL|17 TAVARES|13 ROMAGNOLI|34 GILA|77 MARUŠIĆ|10 ZACCAGNI|6 ROVELLA|32 CATALDI|9 PEDRO|19 DIA|18 ISAKSEN|40 MOTTA|3 PELLEGRINI|24 TAYLOR|22 CANCELLIERI|27 MALDINI",
        "ata": "29 CARNESECCHI|77 ZAPPACOSTA|4 HIEN|19 DJIMSITI|16 BELLANOVA|8 PAŠALIĆ|15 DE ROON|13 ÉDERSON|18 RASPADORI|9 SCAMACCA|17 DE KETELAERE|57 SPORTIELLO|42 SCALVINI|10 SAMARDŽIĆ|90 KRSTOVIĆ|7 SULEMANA",
        "fio": "43 DE GEA|21 GOSENS|6 RANIERI|5 PONGRAČIĆ|2 DODÔ|8 MANDRAGORA|44 FAGIOLI|80 FABBIAN|10 GUÐMUNDSSON|20 KEAN|91 PICCOLI|53 CHRISTENSEN|15 COMUZZO|27 NDOUR|11 SABIRI|61 BRASCHI",
        "tor": "1 PALEARI|34 BIRAGHI|13 MARIPÁN|44 ISMAJLI|16 PEDERSEN|10 VLAŠIĆ|8 ILIĆ|22 CASADEI|7 ABOUKHLAL|18 SIMEONE|19 ADAMS|81 ISRAEL|23 COCO|4 PRATI|91 ZAPATA|17 KULENOVIĆ",
        "bol": "1 SKORUPSKI|33 MIRANDA|26 LUCUMÍ|14 HEGGEM|20 ZORTEA|19 FERGUSON|8 FREULER|4 POBEGA|11 ROWE|9 CASTRO|7 ORSOLINI|13 RAVAGLIA|41 VITÍK|6 MORO|10 BERNARDESCHI|30 DOMÍNGUEZ",
        "bay": "1 NEUER|19 DAVIES|4 TAH|2 UPAMECANO|44 STANIŠIĆ|10 MUSIALA|6 KIMMICH|45 PAVLOVIĆ|14 DÍAZ|9 KANE|17 OLISE|40 URBIG|3 KIM|8 GORETZKA|7 GNABRY|11 JACKSON",
        "bvb": "1 KOBEL|24 SVENSSON|4 SCHLOTTERBECK|3 ANTON|26 RYERSON|10 BRANDT|8 NMECHA|20 SABITZER|14 BEIER|9 GUIRASSY|27 ADEYEMI|33 MEYER|25 SÜLE|7 BELLINGHAM|21 FÁBIO SILVA|40 INÁCIO",
        "lev": "1 FLEKKEN|20 GRIMALDO|12 TAPSOBA|5 BADÉ|4 QUANSAH|25 PALACIOS|8 ANDRICH|24 GARCÍA|19 POKU|14 SCHICK|23 TELLA|28 BLASWICH|13 ARTHUR|6 FERNÁNDEZ|11 TERRIER|35 KOFANE",
        "rbl": "1 GULÁCSI|22 RAUM|23 LUKEBA|4 ORBÁN|17 BAKU|14 BAUMGARTNER|13 SEIWALD|24 SCHLAGER|49 DIOMANDE|40 RÔMULO|9 BAKAYOKO|26 VANDEVOORDT|16 KLOSTERMANN|7 NUSA|11 HARDER|27 GOMIS",
        "stu": "33 NÜBEL|7 MITTELSTÄDT|24 CHABOT|29 JELTSCH|4 VAGNOMAN|10 FÜHRICH|6 STILLER|11 EL KHANNOUSS|26 UNDAV|9 DEMIROVIĆ|18 LEWELING|1 BREDLOW|3 HENDRIKS|28 NARTEY|8 TIAGO TOMÁS|25 ARÉVALO",
        "sge": "23 ZETTERER|21 BROWN|3 THEATE|4 KOCH|13 KRISTENSEN|27 GÖTZE|15 SKHIRI|16 LARSSON|7 KNAUFF|9 BURKARDT|20 DOAN|40 KAUÃ SANTOS|34 COLLINS|8 CHAÏBI|42 UZUN|25 KALIMUENDO",
        "bmg": "33 NICOLAS|26 ULLRICH|30 ELVEDI|4 DIKS|29 SCALLY|27 REITZ|6 ENGELHARDT|10 NEUHAUS|18 MACHINO|11 KLEINDIENST|15 TABAKOVIĆ|21 SIPPEL|5 FRIEDRICH|7 STÖGER|8 SARCO|40 URBICH",
        "wob": "1 GRABARA|21 MÆHLE|4 KOULIERAKIS|15 JENZ|26 KUMBEDI|24 ERIKSEN|27 ARNOLD|10 MAJER|9 AMOURA|23 WIND|11 DAGHIM|12 PERVAN|2 FISCHER|32 SVANBERG|17 PEJČINOVIĆ|7 SHIOGAI",
        "scf": "1 ATUBOLU|30 GÜNTER|3 LIENHART|28 GINTER|17 KÜBLER|32 GRIFO|8 EGGESTEIN|44 MANZAMBI|7 SCHERHANT|31 MATANOVIĆ|9 HÖLER|21 MÜLLER|37 ROSENFELDER|14 SUZUKI|22 IRIÉ|26 PHILIPP",
        "wer": "30 BACKHAUS|27 AGU|32 FRIEDL|4 STARK|3 SUGAWARA|20 SCHMID|14 LYNEN|6 STAGE|7 MBANGULA|9 TOPP|11 NJINMAH|13 HEIN|22 MALATINI|10 BITTENCOURT|17 GRÜLL|44 BONIFACE",
    ]
}
