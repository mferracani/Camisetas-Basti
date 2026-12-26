import SwiftUI

/// Shared by drawing and picking. Keep the ball out of the two thumb zones
/// even when the runner is in the near corner.
struct LiveCamera {
    let size: CGSize
    let focus: FieldVector
    let scale: Double

    init(size: CGSize, game: LiveMatch, reduced: Bool) {
        self.size = size
        let point = game.cameraTarget.onField()
        let follow = reduced ? 0.42 : 0.68
        let lead = reduced ? 0 : game.cameraLead * sin(.pi * point.x / 105)
        let edge = reduced ? 16 : 12.8 - 3.0 * max(0, (point.y - 44) / 24)
        focus = FieldVector(max(edge, min(105 - edge, point.x + lead)), 34 + (point.y - 34) * follow)
        scale = min(size.width / (reduced ? 94 : 66), size.height / (reduced ? 61 : 43))
    }

    func unit(at y: Double) -> Double {
        scale / (1 - (y - focus.y) * 0.0047)
    }

    func project(_ v: FieldVector, height: Double = 0) -> CGPoint {
        let s = unit(at: v.y)
        return CGPoint(x: size.width / 2 + (v.x - focus.x) * s,
                       y: size.height * 0.45 + ((v.y - focus.y) * 0.73 - height) * s)
    }

    /// The selected defender may stay far from a counterattack. Let the
    /// player find them without forcing a switch or moving away from the ball.
    func edgeMarker(for player: FieldVector) -> CGPoint? {
        let pt = project(player, height: 1.25)
        if CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 8).contains(pt) { return nil }
        let scale = max(0.66, min(1.18, size.width / 1140, size.height / 785))
        let x = min(size.width - 37, max(37, pt.x))
        let overControls = x < 345 * scale || x > size.width - 345 * scale
        let bottom = size.height - (overControls ? 342 : 173) * scale
        return CGPoint(x: x, y: max(105 * scale, min(pt.y, bottom)))
    }

    func pick(_ tap: CGPoint, game: LiveMatch) -> Int? {
        var closest: Int?
        var distance = max(32, scale * 2.2)
        for slot in game.human.fieldSlots {
            let p = project(game.players[slot].position, height: 1.25)
            let d = hypot(p.x - tap.x, p.y - tap.y)
            if d < distance {
                closest = slot
                distance = d
            }
        }
        return closest
    }
}

struct LivePitch {
    let game: LiveMatch
    let kits: (MatchKitStyle, MatchKitStyle)
    let camera: LiveCamera
    let reduced: Bool

    func draw(_ ctx: inout GraphicsContext) {
        ground(&ctx)
        var moment: MatchGoalMoment?
        if case .goal(let side) = game.phase, let scorer = game.lastScorer,
           game.players[scorer].side == side {
            moment = MatchGoalMoment(scorer: game.players[scorer].ref, age: game.phaseAge, supported: game.bothTeams || side == game.human)
        }
        for p in game.players.sorted(by: { $0.position.y < $1.position.y }) {
            let foot = camera.project(p.position)
            guard foot.x >= -50, foot.x <= camera.size.width + 50,
                  foot.y >= -20, foot.y <= camera.size.height + 100 else { continue }
            let k = camera.unit(at: p.position.y)
            let field = CGRect(x: foot.x - p.position.x * k, y: foot.y - p.position.y * k,
                               width: k * 105, height: k * 68)
            let style = p.side == .home ? kits.0 : kits.1
            var painter = MatchPitchPainter(field: field, scale: k * 0.087)
            painter.broadcast = true
            if p.kick > 0 || (p.challenge > 0.19 && p.challenge <= 0.49) {
                painter.strike = KickPose(live: p)
            }
            if p.slot == game.selected && game.inPlay {
                indicator(&ctx, foot: foot, k: k, player: p, kit: style)
            }
            painter.drawPlayer(in: &ctx, player: p.ref, point: p.position.point, frame: nil, kit: style,
                               time: game.playTime, duration: game.duration, beats: [], moment: moment,
                               reduceMotion: reduced, live: p)
        }
        ball(&ctx)
        let active = game.players[game.selected]
        if game.phase == .playing, let anchor = camera.edgeMarker(for: active.position) {
            let target = camera.project(active.position, height: 1.25)
            let kit = active.side == .home ? kits.0 : kits.1
            let badge = Path(ellipseIn: CGRect(x: anchor.x - 17, y: anchor.y - 17, width: 34, height: 34))
            ctx.fill(badge, with: .color(Stadium.ink.opacity(0.92)))
            ctx.stroke(badge, with: .color(Stadium.lime), lineWidth: 2)
            ctx.draw(Text(String(kit.number(for: active.role))).font(Stadium.type(15)).foregroundColor(.white), at: anchor)
            var arrow = ctx
            arrow.translateBy(x: anchor.x, y: anchor.y)
            arrow.rotate(by: .radians(atan2(target.y - anchor.y, target.x - anchor.x)))
            var mark = Path()
            mark.addLines([CGPoint(x: 22, y: -7), CGPoint(x: 32, y: 0), CGPoint(x: 22, y: 7)])
            mark.closeSubpath()
            arrow.fill(mark, with: .color(Stadium.lime))
        }
    }

    private func indicator(_ ctx: inout GraphicsContext, foot: CGPoint, k: CGFloat,
                           player: LivePlayer, kit: MatchKitStyle) {
        let ring = Path(ellipseIn: CGRect(x: foot.x - 1.26*k, y: foot.y - 0.54*k, width: 2.52*k, height: 1.16*k))
        ctx.stroke(ring, with: .color(Stadium.ink.opacity(0.64)), lineWidth: 4.6)
        ctx.stroke(ring, with: .color(Stadium.lime), lineWidth: 2.6)
        var pointer = Path()
        let above = foot.y - k * 3.7
        pointer.addLines([CGPoint(x: foot.x - 8, y: above), CGPoint(x: foot.x + 8, y: above),
                          CGPoint(x: foot.x, y: above + 10)])
        pointer.closeSubpath()
        ctx.stroke(pointer, with: .color(Stadium.ink), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        ctx.fill(pointer, with: .color(Stadium.lime))
        if game.easy || game.bothTeams {
            var arrow = ctx
            arrow.translateBy(x: foot.x + player.side.attackDirection * 37, y: above + 4)
            arrow.scaleBy(x: player.side.attackDirection, y: 1)
            var path = Path()
            path.addLines([CGPoint(x: -16, y: -4), CGPoint(x: 0, y: -4), CGPoint(x: 0, y: -11),
                           CGPoint(x: 15, y: 0), CGPoint(x: 0, y: 11), CGPoint(x: 0, y: 4),
                           CGPoint(x: -16, y: 4)])
            path.closeSubpath()
            arrow.stroke(path, with: .color(Stadium.ink), style: .init(lineWidth: 5, lineJoin: .round))
            arrow.fill(path, with: .color(Stadium.lime))
        }
        if !game.easy, kit.players.indices.contains(player.role), above > 96 {
            let name = kit.players[player.role].name
            let text = ctx.resolve(Text(name).font(Stadium.type(max(11, min(15, k * 0.92)))).foregroundColor(.white))
            let size = text.measure(in: CGSize(width: 220, height: 28))
            let label = CGRect(x: foot.x - size.width / 2, y: above - size.height - 6, width: size.width, height: size.height)
            ctx.fill(Path(roundedRect: label.insetBy(dx: -7, dy: -2), cornerRadius: 5),
                     with: .color(Stadium.ink.opacity(0.85)))
            ctx.draw(text, in: label)
        }
        if game.input.stick.length > 0.08 {
            let end = camera.project(player.position + game.input.stick.unit * (2.0 + game.input.stick.length * 1.9))
            var ray = Path()
            ray.move(to: CGPoint(x: foot.x + (end.x - foot.x) * 0.45, y: foot.y + (end.y - foot.y) * 0.45))
            ray.addLine(to: end)
            ctx.stroke(ray, with: .color(Stadium.lime.opacity(0.85)), style: .init(lineWidth: 3, lineCap: .round))
        }
    }

    private func ball(_ ctx: inout GraphicsContext) {
        let ball = game.ball
        let k = camera.unit(at: ball.position.y)
        let ground = camera.project(ball.position)
        let point = camera.project(ball.position, height: 0.35 + ball.height)
        let radius = max(7, k * 0.485)
        let shadow = CGRect(x: ground.x - radius + ball.height * 3, y: ground.y - 1, width: radius * 2.3, height: radius * 0.72)
        ctx.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.44 / (1 + ball.height * 0.3))))
        if !reduced, ball.owner == nil, ball.velocity.length > 8, game.phase == .playing {
            let prev = camera.project(ball.position - ball.velocity * min(ball.flight, 0.115),
                                      height: 0.35 + max(0, ball.height - ball.lift * 0.115))
            var trace = Path()
            trace.move(to: prev)
            trace.addLine(to: point)
            ctx.stroke(trace, with: .linearGradient(Gradient(colors: [.clear, (ball.shot ? Stadium.sun : .white).opacity(0.78)]),
                                                   startPoint: prev, endPoint: point), lineWidth: radius * 0.8)
        }
        var sphere = ctx
        sphere.translateBy(x: point.x, y: point.y)
        sphere.scaleBy(x: radius / 6.3, y: radius / 6.3)
        MatchPitchPainter.drawSphere(in: &sphere, rotation: reduced ? 0 : ball.spin)
    }
}
