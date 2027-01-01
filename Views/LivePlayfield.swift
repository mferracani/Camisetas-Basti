import SwiftUI

/// These two canvases share the exact snapshot. No extrapolation, second clock
/// or precomputed trajectory is used to draw radar markers.
struct LivePlayfield: View {
    @ObservedObject var frames: LiveFrames
    let session: LiveSession
    let kits: (MatchKitStyle, MatchKitStyle)
    let scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    private var reduced: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--match-reduce-motion") { return true }
        #endif
        return systemReduced
    }

    var body: some View {
        let game = session.game
        let reduced = self.reduced
        GeometryReader { geo in
            let size = geo.size
            let camera = LiveCamera(size: size, game: game, reduced: reduced)
            Canvas(opaque: true, rendersAsynchronously: true) { context, _ in
                #if DEBUG
                let drawStart = CFAbsoluteTimeGetCurrent()
                defer { MatchRenderProbe.shared.record(start: drawStart, progress: game.elapsed / game.duration) }
                #endif
                if game.phase == .penalties || !game.penalties.kicks.isEmpty {
                    penalty(game).draw(in: &context, size: size)
                } else {
                    LivePitch(game: game, kits: kits, camera: camera, reduced: reduced).draw(&context)
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                if !game.attacking, let slot = camera.pick(tap.location, game: game) {
                    session.choose(slot)
                }
            })
            .accessibilityHidden(true)
            if game.inPlay {
                radar(game)
                    .frame(width: 192 * scale, height: 111 * scale)
                    .position(x: geo.size.width / 2, y: geo.size.height - 83 * scale)
                    .allowsHitTesting(false)
                if let key = session.charge {
                    powerMeter(key, strength: session.power)
                        .position(x: geo.size.width - 169 * scale, y: geo.size.height - 322 * scale)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func penalty(_ game: LiveMatch) -> PenaltyScene {
        let p = game.penalties
        let kick = p.pending
        let side = kick?.side ?? p.next
        let target = CGPoint(x: 0.5 + CGFloat(kick?.aim.rawValue ?? 0) * 0.10, y: 0.29)
        let gloves = CGPoint(x: 0.5 + CGFloat(kick?.keeper.rawValue ?? 0) * 0.10, y: 0.29)
        let shot = PenaltyShot(side: side, outcome: kick?.goal == true ? .goal : .save,
                               target: target, keeperTarget: gloves)
        let phase = kick == nil ? 0 : p.animation
        let index = p.kicks.count - (phase >= MatchPresentation.shotImpactProgress ? 1 : 0)
        return PenaltyScene(shot: shot, index: Self.shooterIndex(game, side: side, kick: index), phase: phase, kit: side == .home ? kits.0 : kits.1,
                            reduceMotion: reduced, keeperNumber: (side == .home ? kits.1 : kits.0).number(for: 0))
    }

    static func shooterIndex(_ game: LiveMatch, side: MatchSide, kick: Int) -> Int {
        let order = (0..<11).filter { game.players[side.offset + PenaltyScene.slot($0 * 2)].active }
        return order[(kick / 2) % order.count] * 2 + kick % 2
    }

    private func powerMeter(_ key: LiveKey, strength: Double) -> some View {
        let color = key == .shoot ? Stadium.sun : Stadium.ice
        return HStack(spacing: 10) {
            Text(key == .shoot ? "TIRO" : strength >= 0.4 ? "CENTRO" : "HUECO")
                .font(Stadium.type(14 * scale)).foregroundColor(color)
            Capsule().fill(.white.opacity(0.25))
                .frame(width: 115 * scale, height: 10 * scale)
                .overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: strength * 115 * scale)
                }
        }
        .padding(.horizontal, 14).frame(height: 38 * scale)
        .background(Stadium.ink.opacity(0.94), in: Capsule())
    }

    private func radar(_ game: LiveMatch) -> some View {
        Canvas { ctx, size in
            let field = CGRect(origin: .zero, size: size).insetBy(dx: 9, dy: 8)
            func locate(_ v: FieldVector) -> CGPoint {
                CGPoint(x: field.minX + field.width * v.x / 105, y: field.minY + field.height * v.y / 68)
            }
            func dot(_ v: FieldVector, _ radius: Double, _ color: Color, _ square: Bool) {
                let pt = locate(v)
                let r = radius * scale
                let bounds = CGRect(x: pt.x-r, y: pt.y-r, width: 2*r, height: 2*r)
                let path = square ? Path(roundedRect: bounds, cornerRadius: r*0.27) : Path(ellipseIn: bounds)
                ctx.stroke(path, with: .color(Stadium.ink), lineWidth: 1.9)
                ctx.fill(path, with: .color(color))
            }
            var lines = Path(field)
            lines.move(to: CGPoint(x: field.midX, y: field.minY))
            lines.addLine(to: CGPoint(x: field.midX, y: field.maxY))
            let r = field.height * 0.145
            lines.addEllipse(in: CGRect(x: field.midX-r, y: field.midY-r, width: 2*r, height: 2*r))
            for x in [field.minX, field.maxX - field.width*0.16] {
                lines.addRect(CGRect(x: x, y: field.midY - field.height*0.28, width: field.width*0.16, height: field.height*0.56))
            }
            ctx.stroke(lines, with: .color(.white.opacity(0.57)), lineWidth: 1)
            for p in game.players where p.active && p.slot != game.selected {
                let ours = p.side == game.human
                dot(p.position, 3, ours ? Stadium.lime : Stadium.ice, !ours)
            }
            dot(game.players[game.selected].position, 5, .white, false)
            dot(game.players[game.selected].position, 3.5, Stadium.lime, false)
            dot(game.ball.position, 3.3, Stadium.sun, false)
        }
        .background(Stadium.ink.opacity(0.69), in: RoundedRectangle(cornerRadius: 13))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Radar, tu equipo en círculos, rival en cuadrados")
        .accessibilityIdentifier("live.radar")
    }
}
