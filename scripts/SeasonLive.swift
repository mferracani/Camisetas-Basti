// BASE=0ca47fd SCENARIOS=scripts/SeasonLive.swift bash scripts/compare-live.sh
import Foundation
for difficulty in [LiveMatch.Difficulty.easy, .normal] {
    var fouls = 0, cautions = 0, dismissals = 0, scored = 0, withCards = 0
    for seed in 1...100 {
        var game = LiveMatch(human: .home, knockout: false, seed: UInt64(seed), difficulty: difficulty, bothTeams: true)
        var prior: CardNotice?
        var booked = false
        for frame in 0..<18000 {
            if game.phase == .final { break }
            if game.inPlay {
                game.input.stick = FieldVector(game.human.attackDirection, 0.25 * sin(Double(frame + seed * 11) / 93))
                if case .ready(let kind) = game.phase {
                    game.perform(kind == .penalty || kind == .freeKick ? .shoot : .pass)
                } else if frame % 90 == seed % 90 {
                    game.perform(.tackle)
                } else if frame % 150 == seed {
                    game.perform(game.human.depth(game.ball.position.x) > 65 ? .shoot : .pass)
                }
            }
            let phase = game.phase
            game.advance(LiveMatch.step)
            if phase != game.phase && (game.phase == .out(.freeKick) || game.phase == .out(.penalty)) { fouls += 1 }
            if let notice = game.cardNotice, prior == nil {
                booked = true
                if notice.card != .red { cautions += 1 }
                if notice.card != .yellow { dismissals += 1 }
            }
            prior = game.cardNotice
        }
        precondition(game.phase == .final)
        if booked { withCards += 1 }
        scored += game.homeGoals + game.awayGoals
    }
    print(difficulty, "100 matches, fouls", fouls, "yellow", cautions, "dismissals", dismissals, "matches with cards", withCards, "goals", scored)
}
