// Offline comparison. Compile as main.swift together with the three Live models
// and the shared value types listed in .project/juego-23.md.
import Foundation

func compare(tilts: [Double], runs: [Int], seeds: ClosedRange<Int>) {
    var goals = 0, passes = 0, samples = 0
    for side in [MatchSide.home, .away] {
        for seed in seeds {
            for tilt in tilts {
                for frames in runs {
                    var game = LiveMatch(human: side, knockout: false, seed: UInt64(seed),
                                         difficulty: .easy, bothTeams: true)
                    game.input.stick = FieldVector(side.attackDirection, tilt).unit
                    for _ in 0..<frames { game.advance(LiveMatch.step) }
                    game.input.stick = .zero
                    for _ in 0..<20 { game.advance(LiveMatch.step) }
                    samples += 1
                    guard game.human == side, game.phase == .playing,
                          let owner = game.ball.owner else { continue }
                    var pass = game
                    pass.perform(.pass)
                    for _ in 0..<120 where pass.ball.owner == nil && pass.phase == .playing {
                        pass.advance(LiveMatch.step)
                    }
                    if pass.human == side, let next = pass.ball.owner, next != owner,
                       pass.phase == .playing { passes += 1 }
                    game.perform(.shoot)
                    for _ in 0..<90 { game.advance(LiveMatch.step) }
                    if game.goals.first?.side == side { goals += 1 }
                }
            }
        }
    }
    print("Scenarios", samples, "goals", goals, "completed passes", passes)
}
compare(tilts: [-0.35, 0.35], runs: [204], seeds: 1...100)
compare(tilts: (-10...10).map { Double($0) / 10 }, runs: Array(stride(from: 60, through: 300, by: 10)), seeds: 1...1)
