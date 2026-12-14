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
            return PitchPoint(x: goalX, y: Int(shot.minute).isMultiple(of: 2) ? 0.27 : 0.73)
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
