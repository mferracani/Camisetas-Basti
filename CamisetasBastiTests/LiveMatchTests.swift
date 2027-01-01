import SwiftUI
import XCTest
@testable import Camisetas_Basti

final class LiveMatchTests: XCTestCase {
    private func match(_ side: MatchSide = .home, knockout: Bool = false) -> LiveMatch {
        LiveMatch(human: side, knockout: knockout, seed: 2701)
    }

    private func advance(_ game: inout LiveMatch, frames: Int) {
        for _ in 0..<frames { game.advance(LiveMatch.step) }
    }

    private func flight(from: FieldVector, velocity: FieldVector, last: Int, height: Double = 0) -> LiveMatch {
        var game = match()
        game.beginPlay()
        for i in game.players.indices { game.players[i].position = .init(52, 57) }
        game.ball = LiveBall(position: from, velocity: velocity, height: height, lastTouch: last, shot: true)
        return game
    }

    func testKickoffWaitsForThePlayerOnEitherSide() {
        for side in [MatchSide.home, .away] {
            var game = match(side)
            advance(&game, frames: 360)
            XCTAssertEqual(game.elapsed, 0)
            XCTAssertEqual(game.ball.position, LiveMatch.center)
            XCTAssertEqual(game.ball.owner, side.offset + 9)
            XCTAssertEqual(game.duration, 99)
            XCTAssertEqual(game.phase, .ready(.kickoff))
            XCTAssertEqual(game.players.count, 22)
            XCTAssertNil(game.winner)
            XCTAssertTrue(game.goals.isEmpty)
        }
    }

    func testNeutralKickoffFindsPartnerButStickOverridesItOnBothSides() {
        for side in [MatchSide.home, .away] {
            var short = match(side)
            var directed = short
            short.perform(.pass)
            XCTAssertEqual(short.selected, side.offset + 6)
            XCTAssertEqual(short.ball.receiver, short.selected)
            XCTAssertLessThan(short.ball.velocity.y, 0)
            advance(&short, frames: 35)
            XCTAssertEqual(short.ball.owner, side.offset + 6)
            directed.input.stick = FieldVector(0, 1)
            directed.perform(.pass)
            XCTAssertGreaterThan(directed.ball.velocity.y, 0)
            XCTAssertNotEqual(directed.ball.receiver, side.offset + 6)
        }
    }

    func testOnlyIntendedReceiverCanPlayTheQueuedFirstTimeShot() {
        var intended = match()
        intended.perform(.pass)
        intended.perform(.shoot, power: 0.5)
        XCTAssertNotNil(intended.pendingAction)
        var other = intended
        other.takeBall(7)
        XCTAssertNil(other.pendingAction)
        advance(&other, frames: 1)
        XCTAssertFalse(other.ball.shot)
        intended.takeBall(intended.selected)
        advance(&intended, frames: 1)
        XCTAssertTrue(intended.ball.shot)
        XCTAssertNil(intended.pendingAction)
    }

    func testSameKickoffCanBacktrackCutOrShoot() {
        let initial = match()
        var reverse = initial, diagonal = initial, shot = initial
        reverse.input.stick = FieldVector(-1,0)
        diagonal.input.stick = FieldVector(0.6,0.8)
        shot.perform(.shoot, power: 0.6)
        for _ in 0..<23 {
            reverse.advance(LiveMatch.step)
            diagonal.advance(LiveMatch.step)
            shot.advance(LiveMatch.step)
        }
        XCTAssertLessThan(reverse.ball.position.x, 50.2)
        XCTAssertGreaterThan(diagonal.ball.position.y, 35)
        XCTAssertGreaterThan(diagonal.ball.position.x, 53)
        XCTAssertGreaterThan(shot.ball.position.x, diagonal.ball.position.x + 4)
        XCTAssertEqual(reverse.selected, initial.selected)
        reverse.input.stick = FieldVector(0,-1)
        advance(&reverse, frames: 17)
        XCTAssertLessThan(reverse.ball.position.y, 33)
        reverse.input.stick = .zero
        advance(&reverse, frames: 12)
        XCTAssertEqual(reverse.players[initial.selected].velocity.length, 0, accuracy: 0.0001)
    }

    func testSprintAnalogSpeedAndFixedTimeStep() {
        var sprint = match(), run = match(), walk = match(), grouped = match()
        sprint.input = LiveInput(stick: .init(0,1), sprint: true)
        run.input.stick = .init(0,1)
        grouped.input = run.input
        walk.input.stick = .init(0,0.25)
        advance(&sprint, frames: 30)
        advance(&run, frames: 30)
        advance(&walk, frames: 30)
        for _ in 0..<5 { grouped.advance(0.1) }
        XCTAssertGreaterThan(sprint.ball.position.y, run.ball.position.y)
        XCTAssertGreaterThan(run.ball.position.y, walk.ball.position.y)
        XCTAssertEqual(run.ball.position, grouped.ball.position)
        XCTAssertEqual(run.elapsed, 0.5, accuracy: 1e-6)
        grouped.advance(.nan)
        grouped.advance(-3)
        XCTAssertEqual(run.elapsed, grouped.elapsed)
    }

    func testFootPassFollowsStickIntoMarkedLaneAndCanBeIntercepted() {
        var game = match()
        game.players[5].position = .init(36,34)
        game.players[16].position = .init(44,34)
        game.input.stick = .init(-1,0)
        game.perform(.pass)
        XCTAssertEqual(game.selected, 5)
        XCTAssertEqual(game.ball.receiver, 5)
        XCTAssertLessThan(game.ball.velocity.x, 0)
        XCTAssertNil(game.ball.owner)
        game.perform(.shoot)
        XCTAssertNotNil(game.pendingAction)
        for _ in 0..<40 where game.ball.owner == nil { game.moveBall(LiveMatch.step) }
        XCTAssertEqual(game.ball.owner, 16)
        XCTAssertFalse(game.attacking)
        XCTAssertNil(game.pendingAction)
        XCTAssertFalse(game.ball.shot)
    }

    func testShortThroughBallAndCrossDifferAndReceiverCanRun() {
        var cross = match()
        cross.players[8].position = FieldVector(66,34)
        var through = cross, foot = cross
        through.perform(.through)
        cross.perform(.through, power: 0.8)
        foot.perform(.pass)
        XCTAssertEqual(through.selected, 8)
        XCTAssertGreaterThan(through.ball.velocity.length, foot.ball.velocity.length)
        XCTAssertEqual(through.ball.lift, 0)
        XCTAssertGreaterThan(cross.ball.lift, 3)
        through.input.stick = FieldVector(0,1)
        advance(&through, frames: 12)
        XCTAssertGreaterThan(through.players[8].position.y, 34.4)
        XCTAssertNotEqual(through.players[9].position, foot.players[9].position)
    }

    func testPowerAndFarPostDependOnPlayerInput() {
        var short = match(.away), long = short
        short.input.stick = FieldVector(-1,-0.6)
        long.input.stick = FieldVector(-1,0.6)
        short.perform(.shoot)
        long.perform(.shoot, power: 1)
        XCTAssertLessThan(long.ball.velocity.x, short.ball.velocity.x)
        XCTAssertLessThan(short.ball.velocity.y, long.ball.velocity.y)
        XCTAssertGreaterThan(long.ball.lift, short.ball.lift)
        XCTAssertEqual(short.ball.position, long.ball.position)
        XCTAssertEqual(short.awayGoals, 0)
        XCTAssertNil(short.winner)
    }

    func testChangeAndManualSelectionRemainStableWhileDefending() {
        var game = match()
        game.beginPlay()
        game.takeBall(20)
        game.chooseDefender(2)
        game.chooseDefender(17)
        XCTAssertEqual(game.selected, 2)
        game.input.stick = FieldVector(-1,0)
        advance(&game, frames: 10)
        XCTAssertEqual(game.selected, 2)
        XCTAssertLessThan(game.players[2].velocity.x, 0)
        game.perform(.change)
        XCTAssertNotEqual(game.selected, 2)
        XCTAssertTrue(game.human.fieldSlots.contains(game.selected))
    }

    func testTackleNeedsProximityRecoveryAndCooldown() {
        var game = match()
        game.beginPlay()
        game.takeBall(20)
        game.possessionTime = 1
        game.chooseDefender(4)
        game.perform(.tackle)
        XCTAssertEqual(game.ball.owner, 20)
        XCTAssertGreaterThan(game.players[4].challenge, 0.3)
        game.players[4].position = game.ball.position + FieldVector(0.8,0)
        game.perform(.tackle)
        XCTAssertEqual(game.ball.owner, 20)
        game.players[4].challenge = 0
        game.perform(.tackle)
        XCTAssertEqual(game.ball.owner, 4)
        XCTAssertTrue(game.attacking)
        XCTAssertEqual(game.event, .turnover)
    }

}

extension LiveMatchTests {
    func testCrossingIsRequiredAndFrameAndHighShotsDoNotScore() {
        var goal = flight(from: .init(104.55,34), velocity: .init(19,0), last: 9)
        goal.moveBall(LiveMatch.step)
        XCTAssertEqual(goal.homeGoals, 0)
        goal.moveBall(LiveMatch.step)
        XCTAssertEqual(goal.homeGoals, 1)
        XCTAssertEqual(goal.goals.count, 1)
        XCTAssertEqual(goal.phase, .goal(.home))
        advance(&goal, frames: 102)
        XCTAssertEqual(goal.phase, .ready(.kickoff))
        XCTAssertEqual(goal.restartSide, .away)

        var post = flight(from: .init(0.1,37.66), velocity: .init(-25,0), last: 20)
        post.moveBall(LiveMatch.step)
        XCTAssertEqual(post.event, .post)
        XCTAssertGreaterThan(post.ball.velocity.x, 0)
        XCTAssertEqual(post.awayGoals, 0)
        var bar = flight(from: .init(0.1,34), velocity: .init(-25,0), last: 20, height: 2.45)
        bar.moveBall(LiveMatch.step)
        XCTAssertEqual(bar.event, .post)
        var high = flight(from: .init(0.1,34), velocity: .init(-25,0), last: 20, height: 3.0)
        high.moveBall(LiveMatch.step)
        XCTAssertEqual(high.phase, .out(.goalKick))
        XCTAssertEqual(high.restartSide, .home)
        XCTAssertTrue(high.goals.isEmpty)
    }

    func testAWeakeningGroundShotCanBeTrappedByEitherSide() {
        for slot in [7, 16] {
            var game = flight(from: .init(75, 28), velocity: .init(11, 0), last: 0)
            game.ball.flight = 3.5
            game.moveBall(LiveMatch.step)
            XCTAssertFalse(game.ball.shot)
            XCTAssertNil(game.ball.owner)
            game.players[slot].position = game.ball.position + FieldVector(0.6, 0)
            game.moveBall(LiveMatch.step)
            XCTAssertEqual(game.ball.owner, slot)
            XCTAssertEqual(game.ball.velocity, .zero)
        }
    }

    func testShotsFromEitherGoalKickAreContestedBeforeTheyStall() {
        for side in [MatchSide.home, .away] {
            for power in [0.0, 0.45, 1.0] {
                for y in [-2.0, 0.0, 2.0] {
                    var game = match(side)
                    game.restartSpot = FieldVector(side.depth(5.5), 28)
                    game.placeForRestart(.goalKick)
                    game.input.stick = FieldVector(side.attackDirection, y).unit
                    game.perform(.shoot, power: power)
                    XCTAssertTrue(game.ball.shot)
                    var slowFrames = 0
                    for _ in 0..<360 {
                        guard game.ball.owner == nil, game.phase == .playing else { break }
                        game.advance(LiveMatch.step)
                        if game.ball.velocity.length < 3 { slowFrames += 1 }
                    }
                    XCTAssertLessThanOrEqual(slowFrames, 30)
                    XCTAssertTrue(game.ball.owner != nil || game.phase != .playing)
                }
            }
        }
    }

    func testKeeperClaimsSlowReboundAndProtectsTheGoalLine() {
        var game = flight(from: .init(97, 39), velocity: .zero, last: 9)
        game.ball.shot = false
        game.players[11].position = .init(101, 34)
        for _ in 0..<90 {
            if game.ball.owner != nil { break }
            game.advance(LiveMatch.step)
        }
        XCTAssertEqual(game.ball.owner, 11)
        XCTAssertEqual(game.event, .save)

        var line = flight(from: .init(0.23, 34), velocity: .init(-2, 0), last: 19)
        line.players[0].position = .init(0.4, 34)
        line.players[0].velocity = .init(-5.2, 0)
        line.players[0].facing = .init(-1, 0)
        line.takeBall(0)
        advance(&line, frames: 24)
        XCTAssertEqual(line.phase, .playing)
        XCTAssertEqual(line.ball.owner, 0)
        XCTAssertGreaterThan(line.ball.position.x, line.players[0].position.x)
        XCTAssertEqual(line.awayGoals, 0)
    }

    func testTeammateCanWinLooseBallWithoutMovingTheSelectedPlayer() {
        var game = flight(from: .init(22, 23), velocity: .zero, last: 20)
        game.ball.shot = false
        let manual = game.selected
        let origin = FieldVector(45, 36)
        game.players[manual].position = origin
        game.players[7].position = .init(17, 23)
        for _ in 0..<72 {
            if game.ball.owner != nil { break }
            XCTAssertEqual(game.selected, manual)
            game.advance(LiveMatch.step)
        }
        XCTAssertEqual(game.players[manual].position, origin)
        XCTAssertEqual(game.ball.owner, 7)
        XCTAssertEqual(game.selected, 7)
    }

    func testLastSecondShotFinishesBeforeFullTime() {
        var game = flight(from: .init(0.6,34), velocity: .init(-22,0), last: 20)
        game.elapsed = 98.999
        game.advance(LiveMatch.step)
        XCTAssertEqual(game.phase, .playing)
        game.advance(LiveMatch.step)
        XCTAssertEqual(game.phase, .goal(.away))
        advance(&game, frames: 120)
        XCTAssertEqual(game.phase, .final)
        XCTAssertEqual(game.awayGoals, 1)
        XCTAssertEqual(game.goals.first?.minute, 90)
        XCTAssertEqual(game.winner, .away)
    }

    func testBlockedShotReboundsOrKeeperCatches() {
        var game = flight(from: .init(99,34), velocity: .init(32,0), last: 9)
        game.players[13].position = .init(100,34.25)
        game.moveBall(LiveMatch.step)
        XCTAssertEqual(game.event, .block)
        XCTAssertEqual(game.ball.lastTouch, 13)
        XCTAssertNil(game.ball.owner)
        XCTAssertFalse(game.ball.shot)
        XCTAssertNotEqual(game.ball.velocity, .zero)

        var saved = flight(from: .init(99,34), velocity: .init(32,0), last: 9)
        saved.players[11].position = .init(100,34)
        saved.moveBall(LiveMatch.step)
        XCTAssertEqual(saved.event, .save)
        XCTAssertEqual(saved.ball.owner, 11)
        XCTAssertEqual(saved.homeGoals, 0)
    }

    func testThreeTypesOfRestartsReturnBallToField() {
        let cases: [(FieldVector, FieldVector, LiveRestart)] = [
            (.init(28,0.03), .init(1,-15), .touchline),
            (.init(104.97,50), .init(18,0), .corner),
            (.init(0.03,45), .init(-18,0), .goalKick)
        ]
        for (position, velocity, kind) in cases {
            var game = flight(from: position, velocity: velocity, last: 19)
            game.moveBall(LiveMatch.step)
            XCTAssertEqual(game.phase, .out(kind))
            XCTAssertEqual(game.restartSide, .home)
            advance(&game, frames: 55)
            XCTAssertEqual(game.phase, .ready(kind))
            XCTAssertEqual(game.elapsed, 0)
            XCTAssertEqual(game.selected, game.ball.owner)
            game.perform(kind == .corner ? .through : .pass, power: 0.75)
            if kind == .touchline { XCTAssertGreaterThan(game.ball.height, 1) }
            game.moveBall(LiveMatch.step)
            XCTAssertEqual(game.phase, .playing)
            XCTAssertEqual(game.ball.position, game.ball.position.onField(margin: 0.001))
        }
    }

    func testKnockoutEarlyWinAndSuddenDeathRequireCompletePairs() {
        var p = LivePenalties()
        func take(_ success: Bool) {
            let aim: LivePenalties.Zone = success ? .left : .center
            p.choose(aim, human: .home, opponent: .center)
            p.choose(.right, human: .away, opponent: .center)
            let count = p.kicks.count
            XCTAssertNil(p.update(1.4))
            XCTAssertEqual(p.kicks.count, count)
            XCTAssertEqual(p.update(0.6), success)
            XCTAssertNil(p.update(0.5))
            XCTAssertNil(p.pending)
            XCTAssertEqual(p.kicks.count, count + 1)
        }
        for _ in 0..<3 { take(true); take(false) }
        XCTAssertEqual(p.winner, .home)
        XCTAssertEqual(p.kicks.count, 6)
        p = LivePenalties()
        for _ in 0..<10 { take(true) }
        XCTAssertNil(p.winner)
        take(false)
        XCTAssertNil(p.winner)
        take(true)
        XCTAssertEqual(p.winner, .away)
        XCTAssertEqual(p.home, 5)
        XCTAssertEqual(p.away, 6)
    }

    func testFriendlyDrawAndKnockoutHaveDifferentFinalReports() throws {
        let home = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"))
        let away = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_france"))
        var normal = match()
        XCTAssertNil(MatchReport(game: normal, home: home, away: away))
        normal.endRegulation()
        let friendly = try XCTUnwrap(MatchReport(game: normal, home: home, away: away))
        XCTAssertNil(friendly.winner)
        XCTAssertNil(friendly.bracket)
        var cup = match(.away, knockout: true)
        cup.endRegulation()
        XCTAssertEqual(cup.phase, .penalties)
        XCTAssertNil(MatchReport(game: cup, home: home, away: away))
        for _ in 0..<30 where cup.phase == .penalties {
            cup.penalty(.left)
            advance(&cup, frames: 144)
        }
        let report = try XCTUnwrap(MatchReport(game: cup, home: home, away: away))
        XCTAssertEqual(report.homeGoals, 0)
        XCTAssertEqual(report.awayGoals, 0)
        XCTAssertEqual(report.penalties?.home, cup.penalties.home)
        XCTAssertEqual(report.penalties?.away, cup.penalties.away)
        XCTAssertEqual(report.winner?.id, cup.winner == .home ? home.id : away.id)
        XCTAssertEqual(report.bracket?.decidedByPenalties, true)
        XCTAssertEqual(report.bracket?.winner.id, report.winner?.id)
    }
}

extension LiveMatchTests {
    @MainActor
    func testThumbsAreIndependentAndReleaseUsesDirectionAtRelease() {
        let session = LiveSession(game: match())
        session.down(.sprint)
        session.down(.shoot)
        session.steer(.init(0.4,-0.92))
        for _ in 0..<29 { session.advance(LiveMatch.step) }
        XCTAssertTrue(session.game.input.sprint)
        XCTAssertTrue(session.game.attacking)
        XCTAssertGreaterThan(session.power, 0.50)
        XCTAssertFalse(session.game.ball.shot)
        session.steer(.init(0.5,0.85))
        session.release(.shoot)
        XCTAssertTrue(session.game.ball.shot)
        XCTAssertGreaterThan(session.game.ball.velocity.y, 0)
        XCTAssertGreaterThan(session.game.ball.velocity.length, 28)
        XCTAssertTrue(session.game.input.sprint)
        XCTAssertGreaterThan(session.game.input.stick.y, 0)
        session.release(.sprint)
        session.steer(.zero)
        XCTAssertFalse(session.game.input.sprint)
        XCTAssertEqual(session.game.input.stick, .zero)
    }

    @MainActor
    func testPauseFreezesClockCancelsChargeAndResetsBothThumbs() {
        let session = LiveSession(game: match())
        session.steer(.init(0,1))
        session.down(.shoot)
        session.down(.sprint)
        session.advance(0.1)
        let before = session.game
        session.pause()
        session.release(.shoot)
        session.down(.pass)
        session.steer(.init(-1,0))
        for _ in 0..<60 { session.advance(0.1) }
        session.resume()
        XCTAssertEqual(session.game.elapsed, before.elapsed)
        XCTAssertEqual(session.game.ball.position, before.ball.position)
        XCTAssertFalse(session.game.ball.shot)
        XCTAssertFalse(session.game.input.sprint)
        XCTAssertEqual(session.game.input.stick, .zero)
        XCTAssertNil(session.charge)
        session.down(.through)
        session.advance(0.10)
        session.release(.through, cancelled: true)
        XCTAssertEqual(session.game.ball.owner, before.ball.owner)
    }

    @MainActor
    func testHeldPressureCannotBecomeAPassAfterRecovery() {
        var game = match()
        game.beginPlay()
        game.takeBall(20)
        game.players[20].position = game.ball.position
        game.players[9].position = game.ball.position + FieldVector(-0.4,0)
        game.possessionTime = 0.8
        game.thinkIn = 1
        let session = LiveSession(game: game)
        session.down(.through)
        XCTAssertTrue(session.game.input.press)
        session.down(.shoot)
        XCTAssertEqual(session.game.ball.owner, 9)
        session.release(.through)
        session.release(.shoot)
        XCTAssertFalse(session.game.input.press)
        XCTAssertTrue(session.game.attacking)
        XCTAssertFalse(session.game.ball.shot)
        XCTAssertNil(session.game.pendingAction)
        XCTAssertEqual(session.game.ball.owner, 9)
    }

    @MainActor
    func testDribbleAndShotFromKickoffCanProduceASaveOrAGoalOnBothSides() {
        @MainActor func play(_ side: MatchSide, releaseFrame: Int) -> LiveMatch {
            let session = LiveSession(game: match(side))
            session.down(.sprint)
            // Cut diagonally around the presser, run along the pitch and
            // turn in. The right thumb leaves sprint to charge the shot.
            for frame in 0..<releaseFrame {
                if frame == 211 {
                    session.release(.sprint)
                    session.down(.shoot)
                }
                let point = session.game.ball.position
                let inward = (FieldVector(side.targetX, 34) - point).unit
                let run = frame < 90 ? FieldVector(side.attackDirection, 1).unit : side.forward
                session.steer(side.depth(point.x) < 75 ? run : inward)
                session.advance(LiveMatch.step)
            }
            XCTAssertEqual(session.game.ball.owner, side.offset + 9)
            XCTAssertEqual(session.game.homeGoals + session.game.awayGoals, 0)
            session.steer(FieldVector(side.attackDirection * sqrt(1 - 0.85 * 0.85), -0.85))
            session.release(.shoot)
            session.steer(.zero)
            XCTAssertTrue(session.game.ball.shot)
            for _ in 0..<78 { session.advance(LiveMatch.step) }
            return session.game
        }

        for side in [MatchSide.home, .away] {
            let early = play(side, releaseFrame: 240)
            XCTAssertEqual(early.event, .save)
            XCTAssertEqual(early.ball.owner, side.opponent.offset)
            XCTAssertTrue(early.goals.isEmpty)
            let late = play(side, releaseFrame: 258)
            XCTAssertEqual(late.phase, .goal(side))
            XCTAssertEqual(late.goals.count, 1)
            XCTAssertEqual(late.goals.first?.side, side)
            XCTAssertEqual(late.winner, side)
        }
    }

    @MainActor
    func testCancelledChargeDoesNotKickOrCarryAcrossRestarts() {
        let session = LiveSession(game: match())
        session.down(.shoot)
        session.advance(0.14)
        XCTAssertGreaterThan(session.power, 0)
        session.release(.shoot, cancelled: true)
        XCTAssertEqual(session.power, 0)
        XCTAssertTrue(session.held.isEmpty)
        XCTAssertEqual(session.game.phase, .ready(.kickoff))
        XCTAssertEqual(session.game.ball.owner, 9)
        session.down(.pass)
        session.release(.pass)
        XCTAssertEqual(session.game.ball.receiver, 6)
        XCTAssertFalse(session.game.ball.shot)
    }

    func testOffscreenDefenderHasAnIndicatorClearOfBothThumbs() throws {
        var game = match()
        game.beginPlay()
        game.cameraTarget = FieldVector(103, 1)
        for reduced in [false, true] {
            for size in [CGSize(width: 1180, height: 820), CGSize(width: 1376, height: 1032)] {
                let camera = LiveCamera(size: size, game: game, reduced: reduced)
                XCTAssertNil(camera.edgeMarker(for: game.cameraTarget))
                let point = try XCTUnwrap(camera.edgeMarker(for: FieldVector(2, 67)))
                XCTAssertGreaterThan(point.x, 32)
                XCTAssertLessThan(point.x, 60)
                XCTAssertLessThan(point.y, size.height - 335)
                XCTAssertGreaterThan(point.y, 85)
            }
        }
    }

    func testRadarAndProjectionShareWorldPositionsOnBothIPads() {
        var game = match()
        game.beginPlay()
        game.takeBall(20)
        for size in [CGSize(width: 1180, height: 820), CGSize(width: 1376, height: 1032)] {
            for corner in [FieldVector(0,0), .init(105,68), .init(0,68), .init(105,0), LiveMatch.center] {
                game.cameraTarget = corner
                let cam = LiveCamera(size: size, game: game, reduced: false)
                let pt = cam.project(corner)
                XCTAssertGreaterThan(pt.x, 0.30 * size.width)
                XCTAssertLessThan(pt.x, 0.70 * size.width)
                XCTAssertGreaterThan(pt.y, 0.19 * size.height)
                XCTAssertLessThan(pt.y, 0.75 * size.height)
                let player = game.players[3]
                let tap = cam.project(player.position, height: 1.25)
                XCTAssertEqual(cam.pick(tap, game: game), 3)
            }
        }
    }

    func testAFullRegulationIsFiniteAndEveryGoalHasAnEvent() {
        for side in [MatchSide.home, .away] {
            var game = match(side)
            for frame in 0..<9000 where game.phase != .final {
                if case .ready = game.phase, game.restartSide == side { game.perform(.pass) }
                if game.attacking {
                    game.input.stick = FieldVector(side.attackDirection, sin(Double(frame) * 0.020)).unit
                    if side.depth(game.ball.position.x) > 87 { game.perform(.shoot, power: 0.5) }
                } else {
                    game.input.press = true
                    if frame.isMultiple(of: 70) { game.perform(.change) }
                    if frame.isMultiple(of: 32) { game.perform(.tackle) }
                }
                game.advance(LiveMatch.step)
                if frame.isMultiple(of: 60) {
                    XCTAssertTrue(game.players.allSatisfy { $0.position == $0.position.onField() && $0.velocity.length.isFinite })
                    XCTAssertTrue(game.ball.position.length.isFinite)
                    XCTAssertEqual(game.players[game.selected].side, side)
                }
            }
            XCTAssertEqual(game.phase, .final)
            XCTAssertEqual(game.homeGoals + game.awayGoals, game.goals.count)
            XCTAssertEqual(game.elapsed, 99)
        }
    }
}

extension LiveMatchTests {
    private func easy(_ side: MatchSide = .home, both: Bool = true, seed: UInt64 = 1) -> LiveMatch {
        LiveMatch(human: side, knockout: false, seed: seed, difficulty: .easy, bothTeams: both)
    }

    @MainActor
    func testEasyTapScoresBothWaysAndRestartsForTheOtherTeam() {
        let session = LiveSession(game: easy())
        for side in [MatchSide.home, .away] {
            XCTAssertEqual(session.game.human, side)
            session.moveStick(side.forward)
            for _ in 0..<204 { session.advance(LiveMatch.step) }
            session.down(.shoot)
            XCTAssertTrue(session.game.ball.shot)
            XCTAssertNil(session.charge)
            session.release(.shoot)
            for _ in 0..<100 where session.game.phase == .playing { session.advance(LiveMatch.step) }
            XCTAssertEqual(session.game.phase, .goal(side))
            XCTAssertTrue(session.held.isEmpty)
            XCTAssertEqual(session.game.input.stick, .zero)
            session.pause()
            let age = session.game.phaseAge
            session.advance(0.1)
            XCTAssertEqual(session.game.phaseAge, age)
            session.resume()
            for _ in 0..<120 { session.advance(LiveMatch.step) }
            XCTAssertEqual(session.game.phase, .ready(.kickoff))
            XCTAssertEqual(session.game.human, side.opponent)
            XCTAssertEqual(session.game.ball.owner, session.game.selected)
            XCTAssertEqual(session.game.selected, side.opponent.offset + 9)
        }
        XCTAssertEqual(session.game.goals.map(\.side), [.home, .away])
        XCTAssertLessThan(session.game.elapsed, 60)
        XCTAssertNil(session.game.winner)
    }

    func testEasyFixedTeamFirstAttemptIsForgivingButCanMiss() {
        for side in [MatchSide.home, .away] {
            var scored = 0
            for seed in 1...24 {
                var game = easy(side, both: false, seed: UInt64(seed))
                game.input.stick = side.forward
                advance(&game, frames: 135)
                game.input.stick = .zero
                game.perform(.shoot)
                advance(&game, frames: 120)
                if game.goals.first?.side == side { scored += 1 }
                XCTAssertEqual(game.human, side)
                XCTAssertLessThan(game.elapsed, 60)
            }
            XCTAssertGreaterThanOrEqual(scored, 16)
            XCTAssertLessThan(scored, 24)
        }
    }

    func testEasyKeepsBallCloseDuringDiagonalRunsOnEitherTeam() {
        for side in [MatchSide.home, .away] {
            for tilt in [-0.35, -0.20, 0.35, 0.40] {
                var game = easy(side)
                game.input.stick = FieldVector(side.attackDirection, tilt).unit
                advance(&game, frames: 204)
                game.input.stick = .zero
                advance(&game, frames: 20)
                XCTAssertEqual(game.human, side)
                XCTAssertEqual(game.ball.owner, side.offset + 9)
                game.perform(.shoot)
                advance(&game, frames: 90)
                XCTAssertEqual(game.phase, .goal(side))
            }
        }
    }

    func testEasyKeeperDoesNotCarryHeldStickIntoOwnGoalAfterSave() {
        for side in [MatchSide.home, .away] {
            var game = easy(side)
            game.input.stick = side.forward
            game.perform(.shoot)
            advance(&game, frames: 260)
            XCTAssertEqual(game.human, side.opponent)
            XCTAssertEqual(game.ball.owner, side.opponent.offset)
            XCTAssertEqual(game.input.stick, side.forward)
            XCTAssertTrue(game.goals.isEmpty)
            game.input.stick = .zero
            game.perform(.pass)
            XCTAssertNotNil(game.ball.receiver)
        }
    }

    func testDeflectionKeepsControlUntilOpponentTrapsThenHomeRecovers() {
        var game = easy()
        game.beginPlay()
        game.input.stick = .init(0.7, -0.3)
        game.players[13].position = .init(60.8, 34.25)
        game.ball = LiveBall(position: .init(60, 34), velocity: .init(32, 0), lastTouch: 9, shot: true)
        game.moveBall(LiveMatch.step)
        XCTAssertEqual(game.event, .block)
        XCTAssertEqual(game.ball.lastTouch, 13)
        for _ in 0..<6 {
            XCTAssertNil(game.ball.owner)
            XCTAssertEqual(game.human, .home)
            XCTAssertTrue(game.attacking)
            XCTAssertEqual(game.selected, 9)
            game.moveBall(LiveMatch.step)
        }
        game.takeBall(13)
        XCTAssertEqual(game.human, .away)
        XCTAssertEqual(game.selected, 13)
        XCTAssertEqual(game.input.stick, .init(0.7, -0.3))
        game.perform(.pass)
        game.perform(.shoot)
        XCTAssertNotNil(game.pendingAction)
        game.takeBall(7)
        XCTAssertEqual(game.human, .home)
        XCTAssertEqual(game.selected, 7)
        XCTAssertNil(game.pendingAction)
        advance(&game, frames: 20)
        XCTAssertFalse(game.ball.shot)
        XCTAssertEqual(game.human, .home)
    }

    func testBothTeamsReceiveAllRestartsWithoutCarryingOldGestures() {
        let cases: [(FieldVector, FieldVector, LiveRestart)] = [
            (.init(28, 0.03), .init(1, -15), .touchline),
            (.init(104.97, 50), .init(18, 0), .corner),
            (.init(0.03, 45), .init(-18, 0), .goalKick)
        ]
        for (point, vector, kind) in cases {
            var game = easy(.away)
            game.beginPlay()
            game.input.stick = .init(-1, 0)
            game.ball = LiveBall(position: point, velocity: vector, lastTouch: 19)
            game.moveBall(LiveMatch.step)
            XCTAssertEqual(game.phase, .out(kind))
            XCTAssertEqual(game.human, .away)
            advance(&game, frames: 56)
            XCTAssertEqual(game.phase, .ready(kind))
            XCTAssertEqual(game.human, .home)
            XCTAssertEqual(game.selected, game.ball.owner)
            XCTAssertEqual(game.input.stick, .zero)
            game.perform(.pass)
            XCTAssertEqual(game.phase, .playing)
            XCTAssertNotNil(game.ball.receiver)
            XCTAssertTrue(game.attacking)
        }
    }

    func testBothTeamsShootPenaltiesAndFixedTeamStillDefends() {
        for both in [true, false] {
            var game = LiveMatch(human: .away, knockout: true, seed: 10, difficulty: .easy, bothTeams: both)
            game.endRegulation()
            for side in [MatchSide.home, .away, .home] {
                XCTAssertEqual(game.penalties.next, side)
                XCTAssertEqual(game.human, both ? side : .away)
                game.penalty(.right)
                if both || side == .away { XCTAssertEqual(game.penalties.pending?.aim, .right) }
                else { XCTAssertEqual(game.penalties.pending?.keeper, .right) }
                advance(&game, frames: 150)
            }
        }
    }

    @MainActor
    func testNormalStickSprintAndChargeCancelOnTurnover() {
        var game = LiveMatch(human: .home, knockout: false, seed: 1, bothTeams: true)
        game.beginPlay()
        game.ball = LiveBall(position: .init(99, 34), velocity: .init(32, 0), lastTouch: 9, shot: true)
        game.players[11].position = .init(100, 34)
        let session = LiveSession(game: game)
        session.moveStick(.init(1, 0))
        XCTAssertTrue(session.game.input.sprint)
        session.down(.shoot)
        XCTAssertNotNil(session.charge)
        session.advance(LiveMatch.step)
        session.release(.shoot)
        XCTAssertEqual(session.game.human, .away)
        XCTAssertEqual(session.game.ball.owner, 11)
        XCTAssertNil(session.charge)
        XCTAssertFalse(session.game.ball.shot)
        session.moveStick(.init(0.5, 0))
        XCTAssertFalse(session.game.input.sprint)
        session.pause()
        session.resume()
        XCTAssertEqual(session.game.input.stick, .zero)
        XCTAssertTrue(session.held.isEmpty)
    }
}

extension LiveMatchTests {
    private func breakaway(_ side: MatchSide, depth: Double = 78) -> LiveMatch {
        var game = easy(side)
        game.beginPlay()
        for i in game.players.indices {
            game.players[i].position = FieldVector(side.depth(50), 5)
        }
        game.players[side.opponent.offset].position = FieldVector(side.depth(104), 34)
        game.players[side.opponent.offset + 2].position = FieldVector(side.depth(82), 21)
        game.players[side.offset + 8].position = FieldVector(side.depth(86), 34)
        game.players[game.selected].position = FieldVector(side.depth(depth), 34)
        game.ball.position = game.players[game.selected].position + side.forward * 0.7
        game.possessionTime = 1
        return game
    }

    func testOffsideOnlyOnParticipationAtFrozenPositionBothWays() {
        for side in [MatchSide.home, .away] {
            var game = breakaway(side)
            let receiver = side.offset + 8
            game.perform(.pass)
            XCTAssertEqual(game.ball.receiver, receiver)
            XCTAssertEqual(game.phase, .playing)
            XCTAssertEqual(game.offside?.line, side.depth(82))
            var intercepted = game
            intercepted.takeBall(side.opponent.offset + 2)
            XCTAssertNil(intercepted.offside)
            XCTAssertEqual(intercepted.phase, .playing)
            var other = game
            other.takeBall(side.offset + 7)
            XCTAssertEqual(other.phase, .playing)
            game.players[side.opponent.offset + 2].position.x = side.depth(92)
            advance(&game, frames: 40)
            XCTAssertEqual(game.phase, .out(.indirect))
            XCTAssertEqual(game.offender, receiver)
            XCTAssertEqual(game.restartSpot, game.players[receiver].position)
            advance(&game, frames: 96)
            XCTAssertEqual(game.phase, .ready(.indirect))
            XCTAssertEqual(game.human, side.opponent)
            game.perform(.pass)
            XCTAssertFalse(game.ball.shot)
            XCTAssertEqual(game.phase, .playing)
        }
    }

    func testOffsideExemptionsLevelBehindBallAndOwnHalf() {
        for side in [MatchSide.home, .away] {
            let receiver = side.offset + 8
            for kind in [LiveRestart.goalKick, .touchline, .corner] {
                var game = breakaway(side)
                game.pass(game.selected, direction: side.forward, through: false, high: false,
                          restart: kind, requested: receiver)
                XCTAssertNil(game.offside)
                game.takeBall(receiver)
                XCTAssertEqual(game.phase, .playing)
            }
            for (depth, line, ball) in [(82.0,82.0,78.0), (86,82,88), (52.5,45,42)] {
                var game = breakaway(side, depth: ball)
                game.players[side.opponent.offset + 2].position.x = side.depth(line)
                game.players[receiver].position.x = side.depth(depth)
                game.pass(game.selected, direction: side.forward, through: false, high: false, requested: receiver)
                game.players[receiver].position.x = side.depth(98)
                game.takeBall(receiver)
                XCTAssertEqual(game.phase, .playing)
            }
        }
    }

    @MainActor
    func testBothTeamsShieldStealsOrAwardsOneTapRestart() {
        for side in [MatchSide.home, .away] {
            for depth in [78.0, 88.5, 93] {
                var game = breakaway(side, depth: depth)
                let defender = side.opponent.offset + 2
                game.players[defender].position = game.players[game.selected].position - side.forward * 1.34
                let session = LiveSession(game: game)
                XCTAssertEqual(session.game.challenger, defender)
                session.down(.tackle)
                session.advance(LiveMatch.step)
                let kind: LiveRestart = depth >= 88.5 ? .penalty : .freeKick
                XCTAssertEqual(session.game.phase, .out(kind))
                for _ in 0..<65 { session.advance(LiveMatch.step) }
                XCTAssertEqual(session.game.phase, .ready(kind))
                XCTAssertEqual(session.game.human, side)
                XCTAssertEqual(session.game.ball.position.x, side.depth(kind == .penalty ? 94 : depth))
                session.down(.shoot)
                XCTAssertNil(session.charge)
                XCTAssertTrue(session.game.ball.shot)
                for _ in 0..<90 { session.advance(LiveMatch.step) }
                if kind == .penalty { XCTAssertEqual(session.game.phase, .goal(side)) }
            }
            var game = breakaway(side)
            let defender = side.opponent.offset + 2
            game.players[defender].position = game.ball.position + side.forward
            game.perform(.tackle)
            advance(&game, frames: 1)
            XCTAssertEqual(game.ball.owner, defender)
            XCTAssertEqual(game.human, side.opponent)
            XCTAssertEqual(game.phase, .playing)
        }
    }

    func testIndirectCannotScoreUntouched() {
        var game = breakaway(.home)
        game.indirectTaker = game.selected
        game.ball = LiveBall(position: .init(104.8, 34), velocity: .init(22, 0), lastTouch: game.selected)
        game.players[11].position.y = 20
        advance(&game, frames: 1)
        XCTAssertEqual(game.phase, .out(.goalKick))
        XCTAssertTrue(game.goals.isEmpty)
    }

    func testGoalPCMHasExtendedCelebration() {
        let wav = MatchSoundscape.wav(.goal)
        XCTAssertEqual(wav.count, 44 + 24_000 * 54 / 10 * 2)
        XCTAssertTrue(wav.suffix(24_000).contains { $0 != 0 })
    }
}

extension LiveMatchTests {
    @MainActor
    func testPlayableRuleScenesFromKickoff() throws {
        let home = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"))
        let away = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_france"))
        let kits = MatchKitStyle.pair(home: home, away: away)
        for (kind, frames) in [(LiveRestart.indirect, 430), (.freeKick, 115), (.penalty, 305)] {
            var game = easy()
            game.input.stick = kind == .indirect ? FieldVector(1, -0.8).unit * 0.58 : MatchSide.home.forward
            advance(&game, frames: frames)
            game.input.stick = .zero
            advance(&game, frames: kind == .indirect ? 20 : 18)
            game.perform(kind == .indirect ? .pass : .tackle)
            for _ in 0..<100 where game.phase == .playing { game.advance(LiveMatch.step) }
            XCTAssertEqual(game.phase, .out(kind))
            if kind != .indirect {
                advance(&game, frames: 63)
                XCTAssertEqual(game.phase, .ready(kind))
            }
            let field = Canvas { [game] context, size in
                let camera = LiveCamera(size: size, game: game, reduced: false)
                LivePitch(game: game, kits: kits, camera: camera, reduced: false).draw(&context)
            }.frame(width: 1180, height: 820)
            let image = try XCTUnwrap(ImageRenderer(content: field).uiImage)
            let attachment = XCTAttachment(image: image)
            attachment.name = "Campo-\(kind)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

extension LiveMatchTests {
    private func contact(_ game: inout LiveMatch, defender: Int, fast: Bool) {
        let carrier = game.selected
        let direction = game.players[carrier].side.forward
        game.players[carrier].facing = direction
        game.ball.position = game.players[carrier].position + direction * 0.7
        game.players[defender].position = game.players[carrier].position - direction * 1.34
        game.players[defender].velocity = fast ? direction * 7 : .zero
        game.possessionTime = 1
        game.attemptTackle(defender, commanded: true)
    }

    func testSanctionsOnlyForFoulsAndNeverConsumeShotRandomness() {
        var game = breakaway(.home)
        game.cardRandom = LiveRandom(seed: 31 ^ 0xCA4D)
        let initial = game.cardRandom.seed
        var offside = game
        offside.perform(.pass)
        advance(&offside, frames: 40)
        XCTAssertEqual(offside.phase, .out(.indirect))
        XCTAssertEqual(offside.cardRandom.seed, initial)
        XCTAssertNil(offside.cardNotice)
        var clean = game
        clean.players[13].position = clean.ball.position + .init(0.6, 0)
        clean.attemptTackle(13, commanded: true)
        XCTAssertEqual(clean.ball.owner, 13)
        XCTAssertEqual(clean.cardRandom.seed, initial)
        XCTAssertNil(clean.cardNotice)
        let shotSeed = game.rng.seed
        contact(&game, defender: 13, fast: false)
        XCTAssertEqual(game.cardNotice, CardNotice(slot: 13, card: .yellow))
        XCTAssertEqual(game.rng.seed, shotSeed)
        XCTAssertTrue(game.players[13].active)
        XCTAssertNil(game.players[game.selected].sanction)
        var ordinary = breakaway(.home)
        contact(&ordinary, defender: 13, fast: false)
        XCTAssertEqual(ordinary.phase, .out(.freeKick))
        XCTAssertNil(ordinary.cardNotice)
    }

    func testSeededCardRatesAcrossRealContacts() {
        let template = breakaway(.home)
        for fast in [false, true] {
            var yellows = 0, reds = 0
            for seed in 1...5000 {
                var game = template
                game.cardRandom = LiveRandom(seed: UInt64(seed) ^ 0xCA4D)
                contact(&game, defender: 13, fast: fast)
                XCTAssertEqual(game.phase, .out(.freeKick))
                if game.cardNotice?.card == .yellow { yellows += 1 }
                if game.cardNotice?.card == .red { reds += 1 }
            }
            print("CARDS fast=\(fast) none=\(5000-yellows-reds) yellow=\(yellows) red=\(reds)")
            XCTAssertEqual(yellows, fast ? 1000 : 500, accuracy: 15)
            XCTAssertEqual(reds, fast ? 50 : 0, accuracy: fast ? 10 : 0)
        }
    }

    func testSecondYellowBelongsToSamePlayerAndClearsAtRematch() {
        for side in [MatchSide.home, .away] {
            var game = breakaway(side)
            game.cardRandom = LiveRandom(seed: 63 ^ 0xCA4D)
            let defender = side.opponent.offset + 9
            contact(&game, defender: defender, fast: false)
            XCTAssertEqual(game.cardNotice, CardNotice(slot: defender, card: .yellow))
            let time = game.elapsed
            advance(&game, frames: 102)
            XCTAssertEqual(game.phase, .ready(.freeKick))
            XCTAssertNil(game.cardNotice)
            XCTAssertEqual(game.elapsed, time)
            game.beginPlay()
            var different = game
            contact(&different, defender: defender - 1, fast: false)
            XCTAssertEqual(different.cardNotice?.card, .yellow)
            XCTAssertTrue(different.players[defender].active)
            contact(&game, defender: defender, fast: false)
            XCTAssertEqual(game.cardNotice, CardNotice(slot: defender, card: .secondYellow))
            XCTAssertFalse(game.players[defender].active)
            XCTAssertEqual(game.totals(side.opponent).yellow, 2)
            XCTAssertEqual(game.totals(side.opponent).red, 1)
            game.attemptTackle(defender, commanded: true)
            XCTAssertEqual(game.bookings.count, 2)
            advance(&game, frames: 134)
            XCTAssertEqual(game.phase, .ready(.freeKick))
            XCTAssertNil(game.cardNotice)
            game.perform(.shoot)
            XCTAssertTrue(game.ball.shot)
            XCTAssertTrue(easy(side).players.allSatisfy { $0.sanction == nil })
        }
    }

    @MainActor
    func testDirectRedPenaltyPauseAndEasyGoalOnBothSides() {
        for side in [MatchSide.home, .away] {
            var game = breakaway(side, depth: 92)
            game.cardRandom = LiveRandom(seed: 33 ^ 0xCA4D)
            let defender = side.opponent.offset + 2
            contact(&game, defender: defender, fast: true)
            XCTAssertEqual(game.phase, .out(.penalty))
            XCTAssertEqual(game.cardNotice, CardNotice(slot: defender, card: .red))
            XCTAssertEqual(game.players.filter { $0.active }.count, 21)
            let session = LiveSession(game: game)
            session.pause()
            session.advance(0.1)
            XCTAssertEqual(session.game.phaseAge, 0)
            session.resume()
            for _ in 0..<102 { session.advance(LiveMatch.step) }
            XCTAssertEqual(session.game.phase, .ready(.penalty))
            XCTAssertNil(session.game.cardNotice)
            XCTAssertEqual(session.game.human, side)
            session.activate(.shoot)
            for _ in 0..<80 { session.advance(LiveMatch.step) }
            XCTAssertEqual(session.game.phase, .goal(side))
            for _ in 0..<120 { session.advance(LiveMatch.step) }
            XCTAssertEqual(session.game.human, side.opponent)
            XCTAssertFalse(session.game.players[defender].active)
        }
    }

    @MainActor
    func testMissingPlayersCannotReturnForRestartContactOffsideOrShootout() {
        for side in [MatchSide.home, .away] {
            var game = easy(side)
            let dismissed = [6, 8, 9, 10].map { side.offset + $0 }
            for i in dismissed { game.players[i].sanction = .red }
            for kind in [LiveRestart.kickoff, .penalty, .corner, .touchline, .freeKick, .indirect, .goalKick] {
                game.restartSide = side
                game.restartSpot = kind == .corner ? FieldVector(side.targetX, 0) : LiveMatch.center
                game.placeForRestart(kind)
                XCTAssertTrue(game.players[game.selected].active)
                game.perform(.pass)
                if let receiver = game.ball.receiver { XCTAssertTrue(game.players[receiver].active) }
                advance(&game, frames: 60)
                XCTAssertTrue(game.players[game.selected].active)
            }
            let order = (0..<7).map { PenaltyScene.slot(LivePlayfield.shooterIndex(game, side: side, kick: 2 * $0)) }
            XCTAssertEqual(Set(order).count, 7)
            XCTAssertTrue(order.allSatisfy { game.players[side.offset + $0].active })
            game = breakaway(side)
            let defender = side.opponent.offset + 2
            game.players[defender].sanction = .red
            game.players[defender].position = FieldVector(side.depth(98), 34)
            let frame = OffsideFrame(game: game, kicker: game.selected)
            XCTAssertNotNil(frame.advanced[side.offset + 8])
            game.takeBall(defender)
            XCTAssertNotEqual(game.ball.owner, defender)
            XCTAssertNotEqual(game.closest(to: game.players[defender].position, side: side.opponent), defender)
        }
    }
}

extension LiveMatchTests {
    @MainActor
    func testCardVisualsFromSanctionedFouls() throws {
        let home = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"))
        let away = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_france"))
        let kits = MatchKitStyle.pair(home: home, away: away)
        for expected in [LiveCard.yellow, .secondYellow, .red] {
            var game = breakaway(.home)
            game.cardRandom = LiveRandom(seed: (expected == .red ? 33 : 63) ^ 0xCA4D)
            if expected == .secondYellow {
                contact(&game, defender: 13, fast: false)
                advance(&game, frames: 102)
                game.beginPlay()
            }
            contact(&game, defender: 13, fast: expected == .red)
            let notice = try XCTUnwrap(game.cardNotice)
            XCTAssertEqual(notice.card, expected)
            let scene = ZStack {
                Canvas { [game] context, size in
                    let camera = LiveCamera(size: size, game: game, reduced: true)
                    LivePitch(game: game, kits: kits, camera: camera, reduced: true).draw(&context)
                }
                FoulCardView(card: notice.card, team: away, kit: kits.1,
                             role: game.players[notice.slot].role, scale: 1, reduced: true)
            }.frame(width: 1024, height: 768)
            let image = try XCTUnwrap(ImageRenderer(content: scene).uiImage)
            let attachment = XCTAttachment(image: image)
            attachment.name = "Card-\(expected)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

extension LiveMatchTests {
    @MainActor
    func testBenchKeepsPersonalBookingsAndPossession() throws {
        let team = try XCTUnwrap(CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"))
        for side in [MatchSide.home, .away] {
            var g = LiveMatch(human: side, knockout: false, seed: 63, difficulty: .easy, bothTeams: true)
            let slot = g.selected
            g.record(.yellow, forSlot: slot)
            g.cardNotice = nil
            let s = LiveSession(game: g)
            XCTAssertFalse(s.substitute(team, side: side, role: 9, reserve: 14))
            s.pause()
            XCTAssertFalse(s.substitute(team, side: side, role: 9, reserve: 11))
            XCTAssertTrue(s.substitute(team, side: side, role: 9, reserve: 14))
            XCTAssertFalse(s.substitute(team, side: side, role: 8, reserve: 14))
            XCTAssertEqual(s.game.bookings.first?.rosterIndex, 9)
            XCTAssertEqual(s.game.totals(side).yellow, 1)
            XCTAssertNil(s.game.players[slot].sanction)
            XCTAssertEqual(s.game.identity(slot), 14)
            XCTAssertEqual(s.game.ball.owner, slot)
            XCTAssertEqual(s.game.players[slot].position, g.players[slot].position)
            s.resume()
            XCTAssertTrue(s.canPlay)
            var next = s.game
            next.record(.red, forSlot: slot)
            XCTAssertEqual(next.bookings.last?.rosterIndex, 14)
            XCTAssertEqual(next.totals(side).red, 1)
            XCTAssertEqual(next.totals(side.opponent).red, 0)
            XCTAssertFalse(next.substitute(MatchRoster.squads[team.id]!, side: side, role: 9, reserve: 15))
        }
    }

    func testEachReserveOnceAndNoCrossTeamChange() throws {
        let roster = try XCTUnwrap(MatchRoster.squads["sel_argentina"])
        var g = match()
        XCTAssertFalse(g.substitute(roster, side: .away, role: 0, reserve: 11))
        for i in 0..<5 {
            XCTAssertTrue(g.substitute(roster, side: .home, role: i, reserve: 11 + i))
            XCTAssertEqual(Set((0..<11).map { g.identity($0) }).count, 11)
        }
        XCTAssertTrue(g.changes.bench(roster, side: .home).isEmpty)
        XCTAssertFalse(g.substitute(roster, side: .home, role: 2, reserve: 13))
    }
}

extension LiveMatchTests {
    func testFifthDismissalIsSuppressedButFreeKickStillAwarded() {
        for side in [MatchSide.home, .away] {
            var game = breakaway(side)
            for i in 3...6 {
                game.players[side.opponent.offset + i].sanction = .red
            }
            game.cardRandom = LiveRandom(seed: 33 ^ 0xCA4D)
            contact(&game, defender: side.opponent.offset + 2, fast: true)
            XCTAssertEqual(game.phase, .out(.freeKick))
            XCTAssertTrue(game.bookings.isEmpty)
            XCTAssertEqual(game.players.filter { $0.side == side.opponent && $0.active }.count, 7)
        }
    }

    func testIncomingPlayerGetsOwnFirstYellow() throws {
        let roster = try XCTUnwrap(MatchRoster.squads["sel_france"])
        var g = breakaway(.home)
        g.cardRandom = LiveRandom(seed: 63 ^ 0xCA4D)
        contact(&g, defender: 13, fast: false)
        XCTAssertFalse(g.substitute(roster, side: .away, role: 2, reserve: 12))
        advance(&g, frames: 102)
        XCTAssertTrue(g.substitute(roster, side: .away, role: 2, reserve: 12))
        g.beginPlay()
        contact(&g, defender: 13, fast: false)
        XCTAssertEqual(g.bookings.map { $0.rosterIndex }, [2, 12])
        XCTAssertEqual(g.totals(.away).yellow, 2)
        XCTAssertEqual(g.totals(.away).red, 0)
        XCTAssertTrue(g.players[13].active)
    }
}
