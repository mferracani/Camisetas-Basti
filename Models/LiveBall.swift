import Foundation

extension LiveMatch {
    /// Keep roster indices stable. At least six outfield players remain per side.
    func available(_ side: MatchSide, role: Int, excluding: Int? = nil) -> Int {
        let preferred = side.offset + role
        if preferred != excluding && players[preferred].active { return preferred }
        return side.fieldSlots.reversed().first { $0 != excluding && players[$0].active } ?? side.offset
    }

    func closest(to point: FieldVector, side: MatchSide, excluding: Int? = nil) -> Int {
        var best = side.offset + 1
        var distance = Double.infinity
        for i in side.fieldSlots where i != excluding && players[i].active {
            let d = (players[i].position - point).length
            if d < distance {
                best = i
                distance = d
            }
        }
        return best
    }

    /// Normal prioritizes the chosen angle. Easy also looks for open lanes.
    func recipient(_ from: Int, direction: FieldVector, through: Bool) -> Int? {
        let assisted = easy && players[from].side == human && !through
        var lowest = Double.infinity
        var target: Int?
        let side = players[from].side
        for i in side.offset..<(side.offset + 11) where i != from && players[i].active {
            let delta = players[i].position - ball.position
            let alignment = delta.unit.dot(direction)
            if assisted {
                guard !players[i].keeper, delta.length > 2 else { continue }
                // Prefer a nearby open passing lane, even with a neutral stick.
                var lane = Double.infinity
                for slot in cpu.fieldSlots where players[slot].active {
                    let defender = players[slot].position - ball.position
                    let t = min(1, max(0, defender.dot(delta) / delta.dot(delta)))
                    lane = min(lane, (defender - delta * t).length)
                }
                let cost = abs(delta.length - 12) + (1 - alignment) * 9 + max(0, 2 - lane) * 12 + (lane < 1.1 ? 28 : 0)
                if cost < lowest { target = i; lowest = cost }
                continue
            }
            guard alignment > (through ? 0.87 : 0.76), delta.length > 1.2 else { continue }
            let penalty = (1 - alignment) * 54 + abs(delta.length - (through ? 24 : 13)) * 0.32
            if penalty < lowest {
                target = i
                lowest = penalty
            }
        }
        return target
    }

    mutating func pass(_ from: Int, direction: FieldVector, through: Bool, high: Bool,
                       restart: LiveRestart? = nil, requested: Int? = nil) {
        let dir = direction.length > 0.05 ? direction.unit : players[from].facing
        let side = players[from].side
        let target = requested.flatMap { players[$0].active ? $0 : nil } ?? recipient(from, direction: dir, through: through)
        var aim = ball.position + dir * (high ? 29 : through ? 22 : 14)
        if let target {
            let player = players[target]
            let distance = (player.position - ball.position).length
            if through {
                let ahead = player.position + dir * min(10, max(5, distance * 0.30))
                aim = ball.position + dir * (ahead - ball.position).length * 0.72 + (ahead - ball.position) * 0.28
            } else {
                aim = player.position + player.velocity * min(0.84, distance / 24) * 0.72
            }
        }
        if let restart {
            // A restart on a boundary is directed back onto the pitch.
            let inward = (Self.center - ball.position).unit
            if restart == .touchline, abs(aim.y - 34) >= 33.8 { aim.y = ball.position.y + inward.y * 9 }
            if restart == .corner, abs(aim.x - 52.5) > 52 { aim.x = ball.position.x + inward.x * 9 }
            aim = aim.onField(margin: 1)
        }
        let dist = (aim - ball.position).length
        let loft = high || restart == .touchline
        // Account for rolling friction so a long assisted pass reaches the run.
        let assisted = easy && side == human && target != nil
        let speed = loft ? min(28, max(11, dist / (high ? 1.33 : 0.82))) : assisted ? min(39, 13 + dist * 0.81) : min(32, 14.0 + dist * 0.48)
        let lift = loft ? min(10, 4.905 * dist / speed) : 0
        kick(from, toward: aim, speed: speed, lift: lift, receiver: target, shot: false)
        if restart == .touchline || restart == .corner || restart == .goalKick { offside = nil }
        if restart == .touchline { ball.height = 1.5 }
        players[from].runUntil = playTime + 2.35
        if side == human {
            selected = target ?? closest(to: aim, side: human, excluding: from)
            ball.receiver = selected
        }
    }

    mutating func shoot(_ from: Int, aim: Double, power: Double) {
        let side = players[from].side
        let distance = abs(side.targetX - ball.position.x)
        if easy && side == human {
            // Aim across the keeper, with more dispersion on longer attempts.
            // The flight still has to clear defenders, the keeper and the posts.
            let keeper = players[cpu.offset].position
            let farPost = keeper.y > 34 || (keeper.y == 34 && aim < 0) ? -1.0 : 1.0
            let range = min(1, distance / 52.5)
            let spread = 0.98 + range * range * 0.62
            let offset = farPost * (2.56 + (rng.fraction() * 2 - 1) * spread)
            // Aim inside the field at a corner instead of down the goal line.
            let target = FieldVector(side.targetX - (distance < 0.1 ? 1.5 * side.attackDirection : 0), 34 + offset)
            let speed = 29 + 8 * range
            let travel = (target - ball.position).length / speed
            let lift = min(8.6, 1.45 + travel * 4.4)
            kick(from, toward: target, speed: speed, lift: lift, receiver: nil, shot: true)
            return
        }
        let turn = (1 - players[from].facing.dot(side.forward)) * 0.5
        let speed = 22.0 + 15.5 * power
        let precision = min(1, max(0, distance - 15) / 32)
        let spread = 0.16 + precision * 2.9 + turn * 0.94
        let offset = aim * (3.24 + power * 0.68) + (rng.fraction() * 2 - 1) * spread
        let destination = FieldVector(side.targetX, 34 + offset)
        let lift = 1.35 + power * 4.8 + precision * 2.3
        kick(from, toward: destination, speed: speed, lift: lift, receiver: nil, shot: true)
    }

    private mutating func kick(_ player: Int, toward point: FieldVector, speed: Double,
                               lift: Double, receiver: Int?, shot: Bool) {
        pursuit = nil
        offside = OffsideFrame(game: self, kicker: player)
        let delta = point - ball.position
        let aim = delta.length > 0.01 ? delta.unit : players[player].facing
        players[player].facing = aim
        players[player].kick = 0.29
        ball.velocity = aim * speed
        ball.lift = lift
        ball.flight = 0
        ball.shot = shot
        ball.owner = nil
        ball.receiver = receiver
        ball.lastTouch = player
        possessionTime = 0
        signal(.kick)
    }

    mutating func takeBall(_ player: Int) {
        guard players[player].active else { return }
        if let frame = offside, frame.advanced[player] != nil {
            offender = player
            stopForRule(.indirect, side: frame.side.opponent, at: players[player].position)
            return
        }
        offside = nil
        indirectTaker = nil
        pursuit = nil
        let previous = bothTeams ? human : players[ball.lastTouch].side
        let change = previous != players[player].side
        followPossession(players[player].side)
        // A first-time command belongs to the intended receiver only. A
        // different team-mate stepping into the lane must not shoot for them.
        if change || player != ball.receiver { pendingAction = nil }
        if change {
            input.press = false
            sequence += 1
            signal(players[player].keeper ? .save : .turnover)
        }
        if hasKeeperProtection(players[player]) {
            // A keeper collecting a rebound near the line secures it before
            // turning out. Their previous dive must not carry it into goal.
            players[player].velocity = .zero
            players[player].facing = players[player].side.forward
        }
        if players[player].side == human { selected = player }
        else if change && players[selected].keeper { selected = closest(to: ball.position, side: human) }
        ball.owner = player
        ball.lastTouch = player
        ball.velocity = .zero
        ball.shot = false
        ball.height = 0
        ball.lift = 0
        ball.receiver = nil
        ball.flight = 0
        possessionTime = 0
        thinkIn = 0.1
        cpuLane = (rng.fraction() * 2 - 1) * 12
    }

    mutating func attemptTackle(_ defender: Int, commanded: Bool = false) {
        guard phase == .playing, players[defender].active, players[defender].challenge <= 0 else { return }
        let player = players[defender]
        let delta = ball.position - player.position
        let manual = commanded || player.side == human
        players[defender].challenge = manual ? 0.49 : 0.81
        let reach = easy ? (manual ? 3.5 : 1.05) : (manual ? 2.35 : 1.8)
        let direction = delta.unit
        players[defender].facing = direction
        players[defender].velocity += direction * 2.5
        guard delta.length < reach, ball.height < 1.0, !ball.shot else { return }
        if let carrier = ball.owner {
            guard players[carrier].side != player.side, !hasKeeperProtection(players[carrier]),
                  possessionTime > (manual ? 0.24 : 0.54) else { return }
            let behind = (player.position - players[carrier].position).dot(players[carrier].facing)
            // Body first from behind. A ball within a step is still a clean win.
            if behind < -0.45, delta.length > 1.25,
               (player.position - players[carrier].position).length <= 1.65 {
                let spot = players[carrier].position
                let penalty = player.side.depth(spot.x) <= 16.5 && abs(spot.y - 34) <= 20.16
                let closingSpeed = (player.velocity - players[carrier].velocity).dot(direction)
                let reckless = behind < -0.9 && closingSpeed > 5
                discipline(defender, reckless: reckless)
                stopForRule(penalty ? .penalty : .freeKick, side: player.side.opponent, at: spot)
                return
            }
            if behind < -1.08 && delta.length > 1.25 { return }
            players[carrier].challenge = 0.42
            players[carrier].velocity *= 0.5
        }
        takeBall(defender)
    }

    // Only a body-first foul reaches this draw. Protect the last seven players
    // so a child can finish the game even after repeated dismissals.
    private mutating func discipline(_ slot: Int, reckless: Bool) {
        let player = players[slot]
        guard !player.keeper else { return }
        let remaining = player.side.fieldSlots.filter { players[$0].active }.count
        guard remaining > 6 else { return }
        let draw = cardRandom.fraction()
        let card: LiveCard
        if reckless && draw < 0.06 {
            card = .red
        } else if draw < (reckless ? 0.50 : 0.25) {
            card = player.sanction == .yellow ? .secondYellow : .yellow
        } else { return }
        players[slot].sanction = card
        cardNotice = CardNotice(slot: slot, card: card)
    }

    private func hasKeeperProtection(_ player: LivePlayer) -> Bool {
        player.keeper && player.side.depth(player.position.x) < 16.5 && abs(player.position.y - 34) < 20
    }

    mutating func moveBall(_ dt: Double) {
        if let owner = ball.owner {
            let p = players[owner]
            let pace = min(1, p.velocity.length / 9)
            let protectedRun = easy && p.side == human
            let underPressure = protectedRun && cpu.fieldSlots.contains {
                players[$0].active && (players[$0].position - p.position).length < 3.5
            }
            // Shorten the stride on the ball as the defender closes in.
            let gap = underPressure ? 0.62 + 0.10 * cos(2 * p.stride)
                : 0.74 + pace * (0.52 + 0.25 * cos(2 * p.stride))
            let target = p.position + p.facing * gap
            let step = (target - ball.position).limited(dt * 17)
            ball.position += step
            ball.spin += step.length * 2.6
            ball.height = max(0, 0.09 * pace * sin(2 * p.stride))
            if let result = boundary(from: ball.position - step, to: ball.position) {
                crossLine(result)
                return
            }
            if !hasKeeperProtection(p) && possessionTime > (protectedRun ? 1.4 : 0.38) {
                let defender = closest(to: ball.position, side: p.side.opponent)
                let distance = (players[defender].position - ball.position).length
                let keeper = p.side.opponent.offset
                if (players[keeper].position - ball.position).length < (protectedRun ? 1.05 : 1.45) {
                    takeBall(keeper)
                } else if distance < (protectedRun ? 0.48 : easy ? 1.45 : 0.78) && players[defender].challenge <= 0 {
                    takeBall(defender)
                } else if p.side == human, distance < (protectedRun ? 1.04 - 0.36 * pace : 1.78), possessionTime > 0.63 {
                    attemptTackle(defender)
                }
            }
            return
        }

        ball.flight += dt
        let old = ball.position
        let next = old + ball.velocity * dt
        let boundaryPoint = boundary(from: old, to: next)
        let end = boundaryPoint ?? next
        ball.spin += (end - old).length * 2.6
        ball.height += ball.lift * dt - 4.905 * dt * dt
        ball.lift -= 9.81 * dt
        if ball.height <= 0 {
            ball.height = 0
            ball.lift = ball.lift < -2.2 ? -ball.lift * 0.35 : 0
        }
        let travel = end - old
        ball.position = end
        if let hit = contact(start: old, travel: travel) {
            ball.position = old + travel * hit.t
            let p = players[hit.slot]
            // An advanced runner can also actively challenge the opponent who
            // reaches the pass first. Mere proximity without pursuit is legal.
            if let frame = offside, p.side != frame.side, let runner = ball.receiver,
               frame.advanced[runner] != nil, ball.height < 1.5 {
                let delta = ball.position - players[runner].position
                if delta.length < 1.5, players[runner].velocity.dot(delta.unit) > 1,
                   (players[runner].position - p.position).length < 1.8 {
                    offender = runner
                    stopForRule(.indirect, side: p.side, at: players[runner].position)
                    return
                }
            }
            if ball.shot && !p.keeper {
                deflect(hit.slot)
            } else {
                if p.keeper && ball.shot {
                    players[hit.slot].diveSign = ball.position.y < p.position.y ? -1 : 1
                    players[hit.slot].dive = 0.58
                }
                takeBall(hit.slot)
            }
            return
        }
        if let boundaryPoint {
            crossLine(boundaryPoint)
            return
        }
        let drag = ball.height > 0 ? 0.11 : ball.shot ? 0.41 : 0.71
        ball.velocity *= exp(-dt * drag)
        // A shot from deep can run out of pace before reaching the box.
        // Once it rolls slower than a short pass, either side can trap it.
        if ball.shot, ball.height == 0, ball.lift == 0, ball.velocity.length < 14 {
            ball.shot = false
        }
        if !ball.shot, ball.velocity.length < 0.45 { ball.velocity = .zero }
        if ball.flight > 2.0 && !ball.shot { ball.receiver = nil }
    }

    private func contact(start: FieldVector, travel: FieldVector) -> (slot: Int, t: Double)? {
        var nearest: (slot: Int, t: Double)?
        let lengthSquared = max(0.00001, travel.dot(travel))
        for p in players where p.active {
            if p.slot == indirectTaker { continue }
            if p.slot == ball.lastTouch && ball.flight < 0.34 { continue }
            if players[ball.lastTouch].keeper && ball.flight < 0.24 && p.side != players[ball.lastTouch].side { continue }
            if p.challenge > 0.38 { continue }
            if ball.shot && players[ball.lastTouch].side == p.side { continue }
            let goalkeeper = p.keeper && p.side.depth(p.position.x) < 16 && abs(p.position.y - 34) < 20
            guard ball.height < (goalkeeper ? 2.42 : ball.shot ? 1.62 : 1.98) else { continue }
            let delta = p.position - start
            let t = min(1, max(0, delta.dot(travel) / lengthSquared))
            if let nearest, t >= nearest.t { continue }
            let reach: Double
            if easy && p.side == cpu && ball.shot {
                reach = goalkeeper ? 0.86 : 0.53
            } else if goalkeeper {
                reach = ball.shot ? (ball.flight > 0.32 ? 1.46 : 0.94) : 1.5
            } else if ball.shot {
                reach = 0.80
            } else if p.slot == ball.receiver {
                reach = easy && p.side == human ? 2.35 : 1.75
            } else {
                reach = p.slot == selected ? 1.32 : 1.03
            }
            if (delta - travel * t).length <= reach {
                nearest = (p.slot, t)
            }
        }
        return nearest
    }

    private mutating func deflect(_ slot: Int) {
        indirectTaker = nil
        let normal = (ball.position - players[slot].position).unit
        let reflection = ball.velocity - normal * 2 * ball.velocity.dot(normal)
        ball.velocity = (reflection * 0.48).limited(12)
        ball.lift = 2
        ball.lastTouch = slot
        ball.receiver = nil
        ball.shot = false
        ball.flight = 0
        pendingAction = nil
        sequence += 1
        if players[slot].side == human { selected = slot }
        signal(.block)
    }

    /// First intersection with either pair of lines. This also resolves a
    /// diagonal ball near a corner without ever scoring across a touchline.
    private func boundary(from a: FieldVector, to b: FieldVector) -> FieldVector? {
        let d = b - a
        var t = 2.0
        if b.x < 0, d.x < 0 { t = min(t, -a.x / d.x) }
        if b.x > 105, d.x > 0 { t = min(t, (105 - a.x) / d.x) }
        if b.y < 0, d.y < 0 { t = min(t, -a.y / d.y) }
        if b.y > 68, d.y > 0 { t = min(t, (68 - a.y) / d.y) }
        return t <= 1 ? (a + d * max(0, t)).onField() : nil
    }

    private mutating func crossLine(_ p: FieldVector) {
        let last = players[ball.lastTouch].side
        let scoring: MatchSide = p.x > 52.5 ? .home : .away
        let distance = abs(p.y - 34)
        let goalLine = p.x < 0.001 || p.x > 104.999
        if goalLine && ball.owner == nil && ball.height <= 2.57 &&
            ((abs(distance - Self.halfGoal) < 0.13) || (distance < Self.halfGoal && abs(ball.height - 2.44) < 0.13)) {
            ball.position = p - scoring.forward * 0.12
            ball.lift = abs(ball.height - 2.44) < 0.13 ? -abs(ball.lift) * 0.6 : ball.lift
            ball.velocity.x *= -0.62
            ball.velocity.y *= 0.7
            ball.shot = false
            ball.receiver = nil
            signal(.post)
            return
        }
        ball.owner = nil
        ball.receiver = nil
        ball.shot = false
        phaseAge = 0
        clearControls()
        offside = nil
        if indirectTaker == nil, goalLine, distance < Self.halfGoal, ball.height < 2.44 {
            if scoring == .home { homeGoals += 1 } else { awayGoals += 1 }
            goals.append(MatchGoalEvent(minute: minute, side: scoring))
            lastScorer = ball.lastTouch
            ball.position = p + scoring.forward * 0.86
            phase = .goal(scoring)
            signal(.goal)
            return
        }
        restartSide = last.opponent
        if !goalLine {
            phase = .out(.touchline)
            restartSpot = FieldVector(max(0.5, min(104.5, p.x)), p.y)
        } else if last == scoring {
            phase = .out(.goalKick)
            restartSpot = FieldVector(p.x - scoring.attackDirection * 5.5, p.y < 34 ? 28 : 40)
        } else {
            phase = .out(.corner)
            restartSpot = FieldVector(p.x, p.y < 34 ? 0 : 68)
        }
        ball.position = p
        signal(.stoppage)
    }
}

/// Frozen at first contact, independent of later runs, deflections and posts.
struct OffsideFrame {
    let side: MatchSide
    let origin: FieldVector
    let line: Double
    let advanced: [Int: FieldVector]

    init(game: LiveMatch, kicker: Int) {
        let team = game.players[kicker].side
        side = team
        origin = game.ball.position
        var first = 0.0, second = 0.0
        for p in game.players where p.active && p.side != team {
            let depth = team.depth(p.position.x)
            if depth > first { second = first; first = depth }
            else { second = max(second, depth) }
        }
        let limit = max(52.5, second, team.depth(origin.x))
        line = team.depth(limit)
        var positions = [Int: FieldVector]()
        for p in game.players where p.active && p.side == team && p.slot != kicker && team.depth(p.position.x) > limit {
            positions[p.slot] = p.position
        }
        advanced = positions
    }
}

extension LiveMatch {
    var challenger: Int? {
        guard bothTeams, phase == .playing, let owner = ball.owner,
              !hasKeeperProtection(players[owner]), possessionTime > 0.24, pursuit == nil else { return nil }
        let slot = closest(to: ball.position, side: cpu)
        return players[slot].challenge <= 0 && (players[slot].position - ball.position).length < 6 ? slot : nil
    }

    mutating func stopForRule(_ kind: LiveRestart, side: MatchSide, at spot: FieldVector) {
        restartSide = side
        restartSpot = kind == .penalty ? FieldVector(side.depth(94), 34) : spot.onField(margin: 0.2)
        if kind != .indirect { offside = nil }
        phase = .out(kind)
        phaseAge = 0
        ball.velocity = .zero
        ball.shot = false
        ball.receiver = nil
        ball.owner = nil
        clearControls()
        signal(.stoppage)
    }
}
