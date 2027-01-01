import Foundation

extension LiveMatch {
    /// 4-3-3. The slot is stable across the renderer, radar and roster.
    static let shape: [FieldVector] = [
        .init(3, 34), .init(22, 8), .init(18, 25), .init(18, 43), .init(22, 60),
        .init(35, 33), .init(40, 18), .init(40, 50),
        .init(48, 9), .init(48, 34), .init(48, 59)
    ]

    mutating func placeForRestart(_ kind: LiveRestart) {
        clearControls()
        offside = nil
        offender = nil
        cardNotice = nil
        indirectTaker = nil
        phase = .ready(kind)
        phaseAge = 0
        possessionTime = 0
        thinkIn = 0
        let side = restartSide
        followPossession(side)
        let spot = restartSpot
        setPieceView = kind == .freeKick || kind == .penalty ? spot : nil
        let taker: Int
        switch kind {
        case .kickoff:
            taker = available(side, role: 9)
            for i in players.indices where players[i].active {
                let p = players[i]
                let base = Self.shape[p.role]
                let x = p.side == side ? base.x : min(base.x, 42)
                players[i].position = FieldVector(p.side.depth(x), base.y)
            }
            let partner = available(side, role: 6, excluding: taker)
            players[partner].position = spot + FieldVector(-2 * side.attackDirection, -8)
        case .goalKick:
            taker = side.offset
            for i in players.indices where players[i].active {
                let p = players[i]
                let base = Self.shape[p.role]
                let x = p.side == side ? base.x * 0.85 : min(71, base.x * 1.4)
                players[i].position = FieldVector(p.side.depth(x), base.y)
            }
        case .corner:
            taker = available(side, role: spot.y < 34 ? 8 : 10)
            for i in players.indices where players[i].active {
                let p = players[i]
                let r = p.role
                let depth: Double
                if p.side == side {
                    depth = [9.0, 58, 48, 51, 65, 75, 92, 90, 97, 96, 97][r]
                } else {
                    depth = [1.8, 7, 9, 8, 6, 11, 14, 16, 23, 41, 19][r]
                }
                let width = (Self.shape[r].y - 34) * (r < 5 ? 0.49 : 0.35)
                players[i].position = FieldVector(p.side.depth(depth), 34 + width)
            }
        case .penalty:
            taker = available(side, role: 9)
            for i in players.indices where players[i].active {
                let p = players[i]
                if p.keeper {
                    players[i].position = FieldVector(p.side.depth(0.15), 34)
                } else {
                    let role = Double(p.role)
                    let depth = (p.side == side ? 72.0 : 80.0) + 3 * sin(role * 2.2)
                    let y = 11 + role * 4.2 + (p.side == side ? 0 : 2)
                    players[i].position = FieldVector(side.depth(depth), y)
                }
            }
        case .freeKick, .indirect:
            taker = closest(to: spot, side: side)
            for i in side.opponent.fieldSlots where players[i].active {
                let delta = players[i].position - spot
                if delta.length < 9.15 {
                    var point = (spot + delta.unit * 9.4).onField(margin: 1)
                    if (point - spot).length < 9.15 { point = spot + (Self.center - spot).unit * 10 }
                    if (point - spot).length < 9.15 { point = spot - side.forward * 10 }
                    players[i].position = point
                }
            }
            let helper = closest(to: spot, side: side, excluding: taker)
            players[helper].position = (spot + FieldVector(0, spot.y < 34 ? 10 : -10)).onField(margin: 1)
        case .touchline:
            taker = closest(to: spot, side: side)
            let near = closest(to: spot, side: side, excluding: taker)
            players[near].position = (spot + FieldVector(7 * side.attackDirection, spot.y < 34 ? 7 : -7)).onField(margin: 2)
        }
        for i in players.indices where players[i].active {
            let player = players[i]
            let delta = player.position - spot
            if i != taker && delta.length < 5 {
                let normal = delta.length > 0.01 ? delta.unit : -side.forward
                players[i].position = (spot + normal * 6).onField(margin: 2)
            }
            players[i].velocity = .zero
            players[i].kick = 0
            players[i].challenge = 0
            players[i].dive = 0
            players[i].runUntil = 0
            players[i].facing = player.side.forward
            players[i].heading = player.side == .home ? 0 : .pi
        }
        let facing: FieldVector
        if kind == .penalty || kind == .freeKick { facing = (FieldVector(side.targetX, 34) - spot).unit }
        else { facing = kind == .kickoff || kind == .goalKick || kind == .indirect ? side.forward : (Self.center - spot).unit }
        players[taker].position = (spot - facing * 0.76).onField()
        players[taker].facing = facing
        players[taker].heading = atan2(facing.y, facing.x)
        ball = LiveBall(position: spot, owner: taker, lastTouch: taker)
        selected = side == human ? taker : closest(to: spot, side: human)
        cameraLead = side.attackDirection * 3
        cameraTarget = spot
        cpuPresser = closest(to: spot, side: cpu)
    }

    mutating func cpuRestart(_ kind: LiveRestart) {
        guard let owner = ball.owner else { return }
        if kind == .penalty || (kind == .freeKick && cpu.depth(ball.position.x) > 76) {
            shoot(owner, aim: rng.fraction() < 0.5 ? -0.62 : 0.62, power: 0.42)
            return
        }
        if kind == .indirect { indirectTaker = owner }
        let target = kind == .corner ? available(cpu, role: 9, excluding: owner) : closest(to: ball.position, side: cpu, excluding: owner)
        let direction = (players[target].position - ball.position).unit
        pass(owner, direction: direction, through: false, high: kind == .corner, restart: kind, requested: target)
    }

    mutating func updateTactics(_ dt: Double) {
        thinkIn -= dt
        guard thinkIn <= 0 else { return }
        thinkIn = 0.16
        let point = ball.position
        cpuPresser = closest(to: point + ball.velocity * 0.16, side: cpu)
        guard let owner = ball.owner, players[owner].side == cpu else { return }
        let carrier = players[owner]
        let depth = cpu.depth(point.x)
        let nearest = closest(to: point, side: human)
        let marker = players[nearest].position
        let space = (marker - point).length
        let goal = FieldVector(cpu.targetX, 34)
        let goalDistance = (goal - point).length
        if carrier.keeper {
            cpuTarget = FieldVector(cpu.depth(8), 34)
        } else {
            let toward = depth > 78 ? 34 : (34 + cpuLane * 0.84)
            cpuTarget = FieldVector(cpu.depth(min(104, depth + 11)), toward)
            if space < 6.4 && (marker - point).dot(cpu.forward) > -0.2 {
                let around = point.y < marker.y ? -1.0 : 1.0
                cpuTarget.y = min(61, max(7, point.y + around * (7 - space)))
            }
        }
        guard possessionTime > (carrier.keeper ? 0.64 : space < 5.5 ? 0.18 : 0.42) else { return }
        if goalDistance < 22 && abs(point.y - 34) < 16 &&
            (goalDistance < 14 || space < 4.3 || possessionTime > 1.32) {
            let keeper = players[human.offset]
            let farSide = keeper.position.y <= 34 ? 1.0 : -1.0
            let sign = rng.fraction() < 0.60 ? farSide : -farSide
            let aim = sign * (0.32 + 0.78 * rng.fraction())
            let power = 0.16 + 0.72 * rng.fraction()
            shoot(owner, aim: aim, power: power)
            return
        }
        guard carrier.keeper || space < 6.25 || possessionTime > 2.2 ||
                (possessionTime > 0.92 && rng.fraction() < 0.12) else { return }
        var best: Int?
        var bestValue = -Double.infinity
        for i in cpu.fieldSlots where i != owner && players[i].active {
            let target = players[i].position
            let delta = target - point
            let forward = delta.dot(cpu.forward)
            guard delta.length > 4, delta.length < 43, forward > -14 else { continue }
            var gap = 20.0
            var lane = 20.0
            for j in human.fieldSlots where players[j].active {
                let other = players[j].position - point
                gap = min(gap, (other - delta).length)
                let t = other.dot(delta) / max(0.01, delta.dot(delta))
                if t > 0.07 && t < 0.98 { lane = min(lane, (other - delta * t).length) }
            }
            let value = forward * 0.68 + min(9, gap) + min(5, lane) - max(0, 2.2 - lane) * 10
                - abs(delta.length - 16) * 0.34 - abs(target.y - 34) * 0.10 + rng.fraction() * 5
            if value > bestValue {
                best = i
                bestValue = value
            }
        }
        guard let receiver = best, bestValue > 6 || carrier.keeper || space < 3 || possessionTime > 3.4 else { return }
        let delta = players[receiver].position - point
        let loft = abs(point.y - 34) > 17 && depth > 77 && abs(players[receiver].position.y - 34) < 13
        let lead = !loft && delta.dot(cpu.forward) > 8 && rng.fraction() < 0.30
        pass(owner, direction: delta.unit, through: lead, high: loft, requested: receiver)
    }

    func supportPoint(for p: LivePlayer) -> FieldVector {
        let team = p.side
        let depth = team.depth(ball.position.x)
        let r = p.role
        let base = Self.shape[r]
        let hasBall = team == (attacking ? human : cpu)
        let phase = playTime * 0.87 + Double(r) * 1.71
        var x: Double
        var y: Double
        if hasBall {
            let line = r <= 4 ? 0 : r <= 7 ? 1 : 2
            let anchor = [max(14, depth - 31), depth - 7, depth + 17][line]
            let high = [65.0, 86, 101][line]
            let low = [12.0, 27, 48][line]
            let isWing = [1, 4, 8, 10].contains(r)
            x = anchor + (base.x - [19, 36, 48][line]) + sin(phase) * 2.5
            if r == 9 { x += 3.5 }
            if playTime < p.runUntil { x += 10 }
            if isWing && abs(base.y - ball.position.y) < 12 { x += 5 }
            x = min(high, max(low, x))
            let spread = (depth > 79 && r >= 8) ? 0.53 : 1.02
            y = 34 + (base.y - 34) * spread + (ball.position.y - 34) * (isWing ? 0.11 : 0.23)
            y += cos(phase * 0.8) * 3
            if (p.position - ball.position).length < 6.5 {
                y += base.y < ball.position.y ? -5 : 5
            }
        } else {
            // Protect the central lane and stagger the lines behind the presser.
            let line = r <= 4 ? 0 : r <= 7 ? 1 : 2
            let minimum = [5.0, 13, 29][line]
            let maximum = [43.0, 60, 79][line]
            x = min(maximum, max(minimum, depth + [-12.0, 2, 20][line] + 1.6 * sin(phase)))
            y = 34 + (base.y - 34) * 0.76 + (ball.position.y - 34) * 0.37
            if line < 2 {
                var distance = 18.0
                var mark = FieldVector(team.depth(x), y)
                for j in team.opponent.fieldSlots where j != ball.owner && players[j].active {
                    let d = (players[j].position - FieldVector(team.depth(x), y)).length
                    if d < distance { distance = d; mark = players[j].position }
                }
                if distance < 13 {
                    x += (team.depth(mark.x) - 2.7 - x) * 0.35
                    y += (mark.y - y) * 0.50
                }
            }
        }
        return FieldVector(team.depth(x), y).onField(margin: 3)
    }

    private func keeperVelocity(_ p: LivePlayer) -> FieldVector {
        let depth = p.side.depth(ball.position.x)
        let distance = max(0, min(1, (28 - depth) / 25))
        let x = p.side.depth(1.65 + distance * 2.85)
        var y = 34 + min(3.15, max(-3.15, (ball.position.y - 34) * (0.16 + distance * 0.29)))
        var speed = 5.9
        // Step off the line for a slow rebound within reach of the goal.
        if ball.owner == nil, !ball.shot, ball.height < 1.3, depth < 11,
           abs(ball.position.y - 34) < 11, ball.velocity.length < 11 {
            let intercept = (ball.position + ball.velocity * 0.23).onField(margin: 1.1)
            return ((intercept - p.position) * 5).limited(speed)
        }
        if ball.shot && ball.velocity.dot(p.side.forward) < 0 {
            let forgiving = easy && p.side == cpu
            if ball.flight > (forgiving ? 0.47 : 0.235) {
                let time = abs((p.position.x - ball.position.x) / max(1, abs(ball.velocity.x)))
                y = min(38, max(30, ball.position.y + ball.velocity.y * time))
                speed = forgiving ? 1.85 : 4.30
            } else {
                y = p.position.y
            }
        }
        return ((FieldVector(x, y) - p.position) * 5).limited(speed)
    }

    private func desiredVelocity(_ p: LivePlayer, chaser: Int) -> FieldVector {
        if pursuit?.slot == p.slot {
            return ((ball.position - p.position) * 5).limited(9.4)
        }
        if easy, p.side == human {
            if p.slot == ball.receiver && ball.owner == nil {
                let lead = min(0.38, (ball.position - p.position).length / 28)
                return ((ball.position + ball.velocity * lead - p.position) * 3).limited(8)
            }
            if !attacking, ball.owner != nil, p.slot == chaser,
               p.slot != selected || input.stick.length < 0.06 {
                return ((ball.position - p.position) * 4).limited(8)
            }
        }
        if p.slot == selected {
            if input.press && !attacking {
                let target = ball.position + ball.velocity * 0.12
                return ((target - p.position) * 4.5).limited(8.0)
            }
            if easy {
                var motion = input.stick.limited(1) * 8.5
                // A thumb held toward the old target after a save shouldn't
                // immediately drive the new keeper through their own goal.
                if p.keeper, ball.owner == selected, p.side.depth(p.position.x) < 2.5,
                   motion.dot(p.side.forward) < 0 {
                    motion.x = 0
                }
                return motion
            }
            return input.stick.limited(1) * (input.sprint ? 9.4 : 6.8)
        }
        if p.slot == ball.owner {
            return ((cpuTarget - p.position) * 2).limited(p.keeper ? 3.5 : easy ? 5.4 : 7.0)
        }
        if p.keeper { return keeperVelocity(p) }
        let toBall = ball.position - p.position
        if ball.owner == nil, !ball.shot || ball.flight > 0.85, p.slot == ball.receiver || p.slot == chaser {
            let lead = ball.shot ? 0.36 : min(0.50, toBall.length / 27)
            let prediction = ball.position + ball.velocity * lead
            return ((prediction - p.position) * 4).limited(8.25)
        }
        if easy, p.slot == cpuPresser, attacking, let owner = ball.owner {
            // Approach the shoulder of a moving runner. Close down a stationary carrier.
            let pace = min(1, players[owner].velocity.length / 4)
            let flank = p.position.y < ball.position.y ? -2.3 : 2.3
            return ((toBall + FieldVector(0, pace * flank)) * 2).limited(4.6)
        }
        if p.slot == cpuPresser && attacking {
            let offset = ball.owner.map { players[$0].velocity * 0.18 } ?? .zero
            return ((toBall + offset + ball.velocity * 0.10) * 2.5).limited(7.8)
        }
        let target = supportPoint(for: p)
        let speed = playTime < p.runUntil || (p.role > 7 && p.side == human && attacking) ? 7.7 : 6.6
        return ((target - p.position) * 1.8).limited(speed)
    }

    mutating func movePlayers(_ dt: Double) {
        // On a long shot, pick a player ahead of its path. The closest
        // defender to the current position is often already trailing it.
        let lead = ball.shot ? 0.65 : 0.22
        let destination = ball.position + ball.velocity * lead
        let cpuChaser = ball.owner == nil ? closest(to: destination, side: cpu) : -1
        // A teammate can contest a loose ball. The selected player always
        // takes the manual input branch in desiredVelocity, even if nearest.
        let teammate = (ball.owner == nil && !ball.shot && ball.receiver == nil) || (easy && !attacking && ball.owner != nil)
            ? closest(to: destination, side: human) : -1
        for i in players.indices where players[i].active {
            var p = players[i]
            let desired = desiredVelocity(p, chaser: p.side == cpu ? cpuChaser : teammate)
            let isControlled = i == selected
            let isLunging = p.challenge > 0.34
            let reversing = p.velocity.dot(desired) < 0
            let acceleration = isControlled ? (desired.length < 0.05 || reversing ? 66.0 : 51) : 28.0
            if isLunging { p.velocity *= 0.94 }
            else { p.velocity += (desired - p.velocity).limited(acceleration * dt) }
            p.position = (p.position + p.velocity * dt).onField(margin: 0.14)
            let speed = p.velocity.length
            p.stride += speed * dt * 2 * .pi / (1.0 + 0.38 * speed)
            if p.kick <= 0 && !isLunging {
                if speed > 0.35 && (!p.keeper || i == ball.owner) { p.facing = p.velocity.unit }
                else if i != ball.owner && !isControlled { p.facing = (ball.position - p.position).unit }
            }
            let delta = atan2(p.facing.y, p.facing.x) - p.heading
            p.turn = atan2(sin(delta), cos(delta))
            p.heading += p.turn * (1 - exp(-dt * (isControlled ? 20 : 12)))
            p.challenge = max(0, p.challenge - dt)
            p.kick = max(0, p.kick - dt)
            p.dive = max(0, p.dive - dt)
            // Start reaching before contact, even on a shot beyond the gloves.
            if p.keeper, ball.shot, ball.velocity.dot(p.side.forward) < -5,
               ball.flight > 0.19, p.dive < 0.45 {
                let arrival = (p.position.x - ball.position.x) / ball.velocity.x
                let lateral = ball.position.y + ball.velocity.y * arrival - p.position.y
                if arrival > 0, arrival < 0.17, abs(lateral) > 0.65, abs(lateral) < 4.6 {
                    p.diveSign = lateral < 0 ? -1 : 1
                    p.dive = max(p.dive, (0.17 - arrival) * 2.6)
                }
            }
            players[i] = p
        }
        // Keep bodies distinct without shoving the controlled player or
        // moving the owner away from the ball during a challenge.
        for a in 0..<21 where players[a].active {
            for b in (a + 1)..<22 where players[b].active {
                let delta = players[a].position - players[b].position
                guard abs(delta.x) < 2.6, abs(delta.y) < 2.6 else { continue }
                let minimum = players[a].side == players[b].side ? 2.55 : 1.52
                let d = delta.length
                guard d < minimum else { continue }
                let n = d > 0.001 ? delta / d : FieldVector(0, 1)
                let push = n * min(0.12, minimum - d)
                let weight = a == selected || a == ball.owner ? 0.0 : b == selected || b == ball.owner ? 1.0 : 0.5
                players[a].position = (players[a].position + push * weight).onField(margin: 0.14)
                players[b].position = (players[b].position - push * (1 - weight)).onField(margin: 0.14)
            }
        }
    }
}
