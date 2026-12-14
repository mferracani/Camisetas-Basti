import Foundation

struct MatchPresentationFrame {
    let beat: MatchBeat
    let localProgress: Double
    let homePositions: [PitchPoint]
    let awayPositions: [PitchPoint]
    let ball: PitchPoint
    let strikeAnchor: PitchPoint?
    let ballOwner: MatchPlayerRef?
    let ballHeight: Double
    let ballOpacity: Double
    let trail: [PitchPoint]
    let trailHeights: [Double]
    let homeMotion: [MatchPlayerMotion]
    let awayMotion: [MatchPlayerMotion]
    let ballRotation: Double

    var isWide: Bool {
        if case .restart(_, _, .goalKick) = beat.action { return localProgress < MatchPresentation.restartCut }
        return beat.action.shotOutcome == .wide && localProgress >= MatchPresentation.shotImpactProgress
    }
}

/// Pure visual sampling: playback, the ball trail and tests share the same path.
/// This never changes a generated event, its timing or its result.
enum MatchPresentation {
    static let restartCut = 0.42
    static let shotImpactProgress = 0.78

    /// Long set-piece beats include a run-up. Spend that time approaching the
    /// ball, keeping the score and the physical impact on the original clock.
    static func releaseTime(_ beat: MatchBeat, duration: Double) -> Double? {
        guard beat.action.isShot, let kind = beat.setPiece else { return MatchMotionTimeline.contact(beat.action) }
        let span = max(0.001, (beat.endProgress - beat.startProgress) * duration)
        let flight = kind == .penalty ? 0.61 : 1.02
        return max(0.26, shotImpactProgress - flight / span)
    }

    static func shotClock(_ beat: MatchBeat, local: Double, duration: Double) -> Double {
        guard beat.setPiece != nil, beat.action.isShot, local < shotImpactProgress,
              let kick = releaseTime(beat, duration: duration), kick > 0.26 else { return local }
        if local < kick { return 0.26 * local / kick }
        return 0.26 + (local - kick) * (shotImpactProgress - 0.26) / (shotImpactProgress - kick)
    }

    // A short pass should not hang in the air while the slowest defender
    // finishes a long recovery run. Leave the receiver time to take a touch.
    static func reception(_ beat: MatchBeat) -> Double? {
        switch beat.action {
        case .pass:
            let span = (beat.endProgress - beat.startProgress) * MatchMotionTimeline.broadcastDuration
            let distance = MatchPitchLayout.visualDistance(beat.ballStart, beat.ballEnd) * 105
            let flight = 0.20 + distance / (beat.playPattern == .switchPlay ? 24 : 30)
            return min(0.84, max(0.58, 0.22 + flight / max(0.001, span)))
        case .kickoff, .cross: return 0.84
        case .tackle, .interception: return 0.70
        case .restart: return 0.90
        default: return nil
        }
    }

    static func frame(
        beats: [MatchBeat],
        progress: Double,
        reducedMotion: Bool = false,
        motion suppliedMotion: MatchMotionTimeline? = nil,
        duration: Double = 100, broadcast: Bool = false
    ) -> MatchPresentationFrame? {
        guard !beats.isEmpty else { return nil }
        let index = beats.firstIndex(where: {
            progress >= $0.startProgress && progress < $0.endProgress
        }) ?? (progress < beats[0].startProgress ? 0 : beats.count - 1)
        let beat = beats[index]
        let motion = suppliedMotion ?? MatchMotionTimeline(beats: beats)
        let sampledLocal = beat.localProgress(at: progress)
        let rawLocal = sampledLocal < 0.000_000_001 ? 0 : (sampledLocal > 0.999_999_999 ? 1 : sampledLocal)
        let clock = broadcast ? shotClock(beat, local: rawLocal, duration: duration) : rawLocal
        let local = reducedMotion ? discreteProgress(rawLocal, action: beat.action) : clock
        let seconds = max(0.001, (beat.endProgress - beat.startProgress) * duration)
        let home = motion.positions(beatIndex: index, side: .home, local: local)
        let away = motion.positions(beatIndex: index, side: .away, local: local)
        let live = broadcast && !reducedMotion
        let owner = ballOwner(beat, local: local, live: live)
        // Resolve the same point both before and after release. A planted
        // foot must not chase the ball once it has left the instep.
        let needsStance = live && MatchMotionTimeline.contact(beat.action) != nil
        let path = owner == nil || needsStance ? flightPath(beat, motion: motion, index: index) : nil
        let flight = owner == nil ? path : nil
        let net = netResponse(beat, local: local, seconds: seconds)
        let outside = live ? runOut(beats: beats, index: index, local: local, duration: duration) : nil
        let ball: PitchPoint
        if let owner {
            let base = (owner.side == .home ? home : away)[owner.index]
            ball = position(owner, motion: motion, index: index, local: local, resolved: base)
        } else if let outside {
            ball = outside.point
        } else if let net {
            ball = net.point
        } else if beat.action.isRestart && local < restartCut {
            ball = beat.ballStart
        } else {
            ball = flight?.point(at: local) ?? beat.ballStart
        }

        let trail = reducedMotion ? [] : trailSamples(beat, local: local, flight: flight, seconds: seconds)
        return MatchPresentationFrame(
            beat: beat,
            localProgress: local,
            homePositions: home,
            awayPositions: away,
            ball: ball,
            strikeAnchor: needsStance ? path?.start : nil,
            ballOwner: owner,
            ballHeight: reducedMotion ? 0 : (outside?.height ?? net?.height ?? ballHeight(beat, local: local)),
            ballOpacity: ballOpacity(beat.action, local: local, live: live),
            trail: trail.map(\.point),
            trailHeights: trail.map(\.height),
            homeMotion: (0..<11).map { motion.player(MatchPlayerRef(side: .home, index: $0), beatIndex: index, local: local, duration: duration) },
            awayMotion: (0..<11).map { motion.player(MatchPlayerRef(side: .away, index: $0), beatIndex: index, local: local, duration: duration) },
            ballRotation: reducedMotion ? 0 : ball.x * 98 + ball.y * 57
        )
    }

    private static func position(_ player: MatchPlayerRef, motion: MatchMotionTimeline, index: Int, local: Double, resolved: PitchPoint? = nil) -> PitchPoint {
        let base = resolved ?? motion.positions(beatIndex: index, side: player.side, local: local)[player.index]
        let pose = motion.player(player, beatIndex: index, local: local, duration: 100)
        // Preserve the same contact point across uninterrupted possession. A foul
        // or restart settles the ball onto its explicit stationary timeline anchor.
        let previousOwner = index > 0 ? motion.beats[index - 1].action.endingBallOwner : nil
        let nextOwner = index + 1 < motion.beats.count ? ballOwner(motion.beats[index + 1], local: 0) : nil
        let from = previousOwner == player && ballOwner(motion.beats[index], local: 0) == player
            ? 1 : MatchMotionTimeline.smooth(local / 0.14)
        let to = nextOwner == player && motion.beats[index].action.endingBallOwner == player
            ? 1 : MatchMotionTimeline.smooth((1 - local) / 0.14)
        // Push the ball beyond the toe as the leg extends, then let the
        // next stride catch it. A small lag avoids rigid foot attachment.
        let drive = MatchMotionTimeline.smooth(pose.speed / 0.055)
        let stride = cos(pose.gaitPhase - 0.68)
        let touch = (0.0115 + (0.002 + 0.0075 * drive) * stride * stride) * from * to
        let inside = 0.0028 * drive * sin(pose.gaitPhase) * from * to
        // A player is drawn upright from the boots. Foreshorten touches towards
        // the far touchline and open the stance a little so the ball stays below
        // the number. Flight endpoints use this same continuous projection.
        let vertical = sin(pose.heading)
        let upfield = max(0, -vertical)
        let lateral = cos(pose.heading) * (1 + 0.45 * upfield * upfield)
        let depth = vertical / (1 + 11 * upfield)
        let aspect = MatchPitchLayout.aspectRatio
        let dribble = PitchPoint(x: base.x + lateral * touch - vertical * inside,
                                 y: base.y + max(-0.00135, depth * touch + cos(pose.heading) * inside) * aspect)
        // Meet a pass on the near boot, then cushion it in the direction of
        // the next stride. The flight uses this exact same contact point.
        let beat = motion.beats[index]
        guard beat.action.endingBallOwner == player else { return dribble }
        guard let arrival = reception(beat), local >= arrival else { return dribble }
        let dx = beat.ballStart.x - beat.ballEnd.x
        let dy = (beat.ballStart.y - beat.ballEnd.y) / aspect
        let length = max(0.01, hypot(dx, dy))
        let reach = min(0.0085, length * 0.18)
        let receivingFoot = PitchPoint(x: base.x + reach * dx / length,
                                       y: base.y + max(-0.0013, reach * dy / length) * aspect)
        // Soften the first touch, then roll onto the instep instead of
        // snapping across the player's centre when turning with a pass.
        let span = (beat.endProgress - beat.startProgress) * MatchMotionTimeline.broadcastDuration
        let t = phase(local, from: arrival, to: min(1, arrival + 0.24 / max(0.001, span)))
        let roll = t * (1 + t * (1 - t))
        let contact = receivingFoot.interpolated(to: dribble, progress: roll)
        let arc = 4 * t * (1 - t) * reach * 0.64
        return PitchPoint(x: contact.x - arc * dy / length,
                          y: contact.y + arc * abs(dx) / length * aspect)
    }

    private static func ballOwner(_ beat: MatchBeat, local: Double, live: Bool = false) -> MatchPlayerRef? {
        let action = beat.action
        switch action {
        case let .kickoff(from, to), let .pass(from, to):
            return local < 0.22 ? from : (local >= (reception(beat) ?? 0.84) ? to : nil)
        case let .cross(from, to):
            return local < 0.16 ? from : (local >= 0.84 ? to : nil)
        case let .carry(player), let .pressure(player, _), let .duel(player, _, _), let .foul(player, _):
            return player
        case let .tackle(from, defender), let .interception(from, _, defender):
            return local < 0.28 ? from : (local >= 0.70 ? defender : nil)
        case let .shot(shooter, _):
            if beat.setPiece != nil {
                return local >= shotImpactProgress ? action.endingBallOwner : nil
            }
            if local < 0.26 { return shooter }
            return local >= shotImpactProgress ? action.endingBallOwner : nil
        case let .restart(from, to, reason):
            if live && (reason == .goalkeeperPossession || reason == .clearance) && local < restartCut {
                return from
            }
            if local >= 0.90 { return to }
            return local >= restartCut && local < 0.58 ? from : nil
        case .setPieceSetup, .finalWhistle:
            return nil
        }
    }

    private static func flightPath(_ beat: MatchBeat, motion: MatchMotionTimeline, index: Int) -> FlightPath? {
        switch beat.action {
        case let .kickoff(from, to), let .pass(from, to):
            return flight(beat, motion: motion, index: index, from: from, to: to, release: 0.22, arrival: reception(beat) ?? 0.84)
        case let .cross(from, to):
            return flight(beat, motion: motion, index: index, from: from, to: to, release: 0.16, arrival: 0.84)
        case let .tackle(from, defender), let .interception(from, _, defender):
            return flight(beat, motion: motion, index: index, from: from, to: defender, release: 0.28, arrival: 0.70)
        case let .shot(shooter, _):
            let start = beat.setPiece == nil ? position(shooter, motion: motion, index: index, local: 0.26) : beat.ballStart
            let end = beat.action.endingBallOwner.map {
                position($0, motion: motion, index: index, local: shotImpactProgress)
            } ?? beat.ballEnd
            let length = MatchPitchLayout.visualDistance(start, end)
            let curl: Double
            let drag: Double
            switch beat.setPiece {
            case .freeKick:
                // A curled strike bends around the wall and dips toward the post.
                curl = min(0.037, length * 0.125) * (start.y < 0.5 ? -1 : 1) * shooter.side.attackDirection
                drag = 0.16
            case .penalty:
                curl = 0
                drag = 0.065
            case nil:
                curl = min(0.009, length * 0.035) * (end.y < 0.5 ? 1 : -1) * shooter.side.attackDirection
                drag = 0.12 + min(0.07, length * 0.18)
            }
            return FlightPath(start: start, end: end, release: 0.26,
                              arrival: shotImpactProgress, curl: curl, drag: drag)
        case let .restart(from, to, _):
            return flight(beat, motion: motion, index: index, from: from, to: to, release: 0.58, arrival: 0.90)
        case .carry, .pressure, .duel, .foul, .setPieceSetup, .finalWhistle:
            return nil
        }
    }

    private static func flight(
        _ beat: MatchBeat,
        motion: MatchMotionTimeline,
        index: Int,
        from: MatchPlayerRef,
        to: MatchPlayerRef,
        release: Double,
        arrival: Double
    ) -> FlightPath {
        let start = position(from, motion: motion, index: index, local: release)
        let end = position(to, motion: motion, index: index, local: arrival)
        let length = MatchPitchLayout.visualDistance(start, end)
        let curl: Double
        let drag: Double
        switch beat.action {
        case .cross:
            // An inswinging cross bows towards goal without overshooting a
            // short cutback. The sign follows the wing as well as the team.
            curl = min(0.036, length * 0.135) * (start.y > end.y ? 1 : -1) * from.side.attackDirection
            drag = 0.19
        case .pass, .interception:
            let width = beat.playPattern == .switchPlay ? 0.055 : 0.036
            let bend = min(0.015, max(0, length - 0.045) * width)
            curl = bend * (start.y < 0.5 ? -1 : 1) * from.side.attackDirection
            // Firm ground passes have more rolling resistance than a switch.
            drag = beat.playPattern == .switchPlay ? 0.25 : 0.46 - min(0.15, length * 0.45)
        default:
            curl = 0
            drag = 0.24
        }
        return FlightPath(start: start, end: end, release: release, arrival: arrival, curl: curl, drag: drag)
    }

    private static func ballHeight(_ beat: MatchBeat, local: Double) -> Double {
        let length = MatchPitchLayout.visualDistance(beat.ballStart, beat.ballEnd)
        let t: Double
        let peak: Double
        switch beat.action {
        case .cross:
            t = phase(local, from: 0.16, to: 0.84)
            peak = 0.42 + 0.62 * MatchMotionTimeline.smooth((length - 0.055) / 0.255)
        case .pass:
            t = phase(local, from: 0.22, to: reception(beat) ?? 0.84)
            let loft = beat.playPattern == .switchPlay ? 0.48 : 0.18
            peak = loft * MatchMotionTimeline.smooth((length - 0.145) / 0.21)
        case .shot:
            t = phase(local, from: 0.26, to: shotImpactProgress)
            switch beat.setPiece {
            case .freeKick: peak = min(0.99, 0.74 + 0.80 * length)
            case .penalty: peak = 0.095 + min(0.10, abs(beat.ballEnd.y - 0.5) * 1.4)
            case nil: peak = 0.10 + min(0.28, length * 0.85)
            }
        default:
            return 0
        }
        // Time drives gravity separately from horizontal drag. A low pass
        // stays on the grass, while a lofted ball has a finite landing speed.
        guard t > 0, t < 1 else { return 0 }
        if case .pass = beat.action, peak > 0 {
            // The first bounce precedes the receiving boot. On a short,
            // flat pass peak is zero and the ball never leaves the turf.
            let first = 0.81
            let u = t < first ? t / first : (t - first) / (1 - first)
            return 4 * u * (1 - u) * peak * (t < first ? 1 : 0.085)
        }
        return 4 * t * (1 - t) * peak
    }

    private struct BallSample {
        let point: PitchPoint
        let height: Double
    }

    private static func netResponse(_ beat: MatchBeat, local: Double, seconds: Double) -> BallSample? {
        guard case let .shot(shooter, .goal) = beat.action, local >= shotImpactProgress else { return nil }
        // The mesh oscillates at 25 rad/s. Follow its first stretch, rebound
        // softly, and finish at the exact anchor used by the following kickoff.
        let age = (local - shotImpactProgress) * seconds
        let t = phase(age, from: 0, to: min(0.40, (1 - shotImpactProgress) * seconds))
        guard t > 0, t < 1 else { return BallSample(point: beat.ballEnd, height: 0) }
        let envelope = (1 - t) * (1 - t)
        let stretch = sin(age * 25) * envelope
        let bounce = t < 0.64 ? t / 0.64 : (t - 0.64) / 0.36
        let height = (t < 0.64 ? 0.135 : 0.032) * 4 * bounce * (1 - bounce)
        let point = PitchPoint(x: beat.ballEnd.x + shooter.side.attackDirection * 0.010 * stretch,
                               y: beat.ballEnd.y + (beat.ballEnd.y - beat.ballStart.y) * 0.015 * stretch)
        return BallSample(point: point, height: height)
    }

    // Continue along the shot across the beat boundary. Both sides sample
    // the same impact time, including when seeking backwards in a replay.
    private static func runOut(beats: [MatchBeat], index: Int, local: Double, duration: Double) -> BallSample? {
        let beat = beats[index]
        let shot: MatchBeat
        if beat.action.shotOutcome == .wide, local >= shotImpactProgress {
            shot = beat
        } else if case .restart(_, _, .goalKick) = beat.action, local < restartCut, index > 0,
                  beats[index - 1].action.shotOutcome == .wide {
            shot = beats[index - 1]
        } else { return nil }
        let impact = shot.startProgress + (shot.endProgress - shot.startProgress) * shotImpactProgress
        let age = max(0, (beat.startProgress + (beat.endProgress - beat.startProgress) * local - impact) * duration)
        let end = shot.ballEnd
        let dx = end.x - shot.ballStart.x
        let dy = end.y - shot.ballStart.y
        let t = min(1, age / 0.54)
        let roll = 1 - pow(1 - t, 3)
        let side = dx < 0 ? -1.0 : 1.0
        let drift = max(-0.068, min(0.068, dy * 0.042 / max(0.06, abs(dx))))
        let point = PitchPoint(x: end.x + side * 0.042 * roll, y: end.y + drift * roll)
        let bounce = age < 0.24 ? age / 0.24 : min(1, (age - 0.24) / 0.14)
        return BallSample(point: point, height: (age < 0.24 ? 0.145 : 0.035) * 4 * bounce * (1 - bounce))
    }

    private static func ballOpacity(_ action: MatchAction, local: Double, live: Bool) -> Double {
        if live, case let .restart(_, _, reason) = action, reason != .kickoffAfterGoal { return 1 }
        guard action.isRestart else { return 1 }
        // Hide only the reset. The ball is already visible under the boot
        // when the next pass leaves, even on a long restart.
        if local < 0.42 { return 1 - MatchMotionTimeline.smooth(local / 0.42) }
        return MatchMotionTimeline.smooth(phase(local, from: 0.51, to: 0.58))
    }

    private static func trailSamples(_ beat: MatchBeat, local: Double, flight: FlightPath?, seconds: Double) -> [BallSample] {
        guard let flight, local > flight.release, local < flight.arrival else { return [] }
        switch beat.action {
        case .pass where beat.ballStart.distance(to: beat.ballEnd) > 0.13, .cross, .shot:
            break
        default:
            return []
        }
        // Use real time for the wake and shorten it as the receiver traps
        // the ball. Each sample projects both coordinates from the same time.
        let window = min(0.12, 0.105 / seconds)
        let fade = MatchMotionTimeline.smooth((flight.arrival - local) / (window * 0.55))
        let start = max(flight.release, local - window * fade)
        return (0..<7).map { index in
            let time = index == 6 ? local : start + (local - start) * Double(index) / 6
            return BallSample(point: flight.point(at: time), height: ballHeight(beat, local: time))
        }
    }

    private static func discreteProgress(_ local: Double, action: MatchAction) -> Double {
        if action.isShot {
            if local < 0.26 { return 0 }
            return local + 0.000_000_001 < shotImpactProgress ? 0.52 : 1
        }
        if action.isRestart {
            if local < 0.42 { return 0 }
            return local < 0.74 ? 0.50 : 1
        }
        if local < 0.34 { return 0 }
        return local < 0.84 ? 0.55 : 1
    }

    private static func phase(_ value: Double, from start: Double, to end: Double) -> Double {
        min(1, max(0, (value - start) / (end - start)))
    }

    private struct FlightPath {
        let start: PitchPoint
        let end: PitchPoint
        let release: Double
        let arrival: Double
        let curl: Double
        let drag: Double

        func point(at local: Double) -> PitchPoint {
            let t = MatchPresentation.phase(local, from: release, to: arrival)
            guard t > 0 else { return start }
            guard t < 1 else { return end }
            // Forward velocity peaks at contact and decreases throughout.
            // Apply sidespin normal to the path in screen-space pitch units.
            let travel = t + drag * t * (1 - t)
            let straight = start.interpolated(to: end, progress: travel)
            guard curl != 0 else { return straight }
            let aspect = MatchPitchLayout.aspectRatio
            let dx = end.x - start.x, dy = (end.y - start.y) / aspect
            let bend = 4 * travel * (1 - travel) * curl / max(0.001, hypot(dx, dy))
            return PitchPoint(x: straight.x - dy * bend, y: straight.y + dx * bend * aspect)
        }
    }
}
