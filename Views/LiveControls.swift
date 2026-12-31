import SwiftUI

/// Independent UIKit responders allow opposite thumbs to begin in either
/// order. The touch stays with its initial responder even outside the circle.
private struct GameTouchArea: UIViewRepresentable {
    enum Change { case down, drag, up, cancelled }
    let id: String
    let label: String
    let hint: String
    var circular = true
    var actions: [UIAccessibilityCustomAction] = []
    let activate: () -> Void
    let handle: (Change, CGPoint) -> Void

    final class Surface: UIView {
        var circular = false
        var handle: ((Change, CGPoint) -> Void)?
        var activate: (() -> Void)?
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            guard circular else { return bounds.contains(point) }
            return hypot(point.x - bounds.midX, point.y - bounds.midY) <= bounds.width / 2
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger = touches.first { handle?(.down, finger.location(in: self)) }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger = touches.first { handle?(.drag, finger.location(in: self)) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let point = touches.first?.location(in: self) else { return }
            let abort = circular && hypot(point.x - bounds.midX, point.y - bounds.midY) > bounds.width * 1.15
            handle?(abort ? .cancelled : .up, point)
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            handle?(.cancelled, .zero)
        }
        override func accessibilityActivate() -> Bool {
            activate?()
            return true
        }
    }

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.isMultipleTouchEnabled = false
        view.isExclusiveTouch = false
        view.isAccessibilityElement = true
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {
        view.handle = handle
        view.activate = activate
        view.circular = circular
        view.accessibilityIdentifier = id
        view.accessibilityLabel = label
        view.accessibilityHint = hint
        view.accessibilityTraits = .button
        view.accessibilityCustomActions = actions
    }
}

struct LiveControls: View {
    @ObservedObject var session: LiveSession
    let scale: CGFloat

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            LiveStick(session: session, scale: scale)
                .frame(width: scale * 326, height: scale * 315)
            Spacer(minLength: 0)
            ZStack(alignment: .topLeading) {
                let game = session.game
                let easy = game.easy
                let penalty = game.phase == .ready(.penalty)
                let indirect = game.phase == .ready(.indirect)
                if !indirect {
                    actionButton(.shoot, diameter: easy ? 160 : 132, minimum: easy ? 104 : 80)
                        .position(x: 212 * scale, y: (easy ? 129 : 196) * scale)
                }
                if !penalty {
                    actionButton(.pass, diameter: easy ? 120 : 108, minimum: easy ? 80 : 72)
                        .position(x: 68 * scale, y: 212 * scale)
                }
                if game.challenger != nil && !session.held.contains(.through) {
                    actionButton(.tackle, diameter: 104, minimum: 68)
                        .position(x: 64 * scale, y: 64 * scale)
                } else if !easy && !penalty && !indirect && game.phase != .ready(.freeKick) {
                    actionButton(.through, diameter: 100, minimum: 64)
                        .position(x: 119 * scale, y: 82 * scale)
                }
            }
            .frame(width: 322 * scale, height: 300 * scale)
        }
    }

    private func actionButton(_ key: LiveKey, diameter: CGFloat, minimum: CGFloat) -> some View {
        let game = session.game
        let throwIn = game.phase == .ready(.touchline)
        let tip = key.copy(game.attacking, throwIn: throwIn)
        let pressed = session.held.contains(key)
        let main = key == .shoot
        let tackle = key == .tackle || (main && !game.attacking)
        let color = tackle ? Stadium.sun : main ? Stadium.lime : key == .pass ? Stadium.ice : Stadium.sun
        let size = max(minimum, diameter * scale)
        let hint = (game.easy || game.phase == .ready(.freeKick) || game.phase == .ready(.penalty)) && main && game.attacking && !throwIn ? "Tocá para patear al arco" : tip.hint
        return ZStack {
            Circle().fill(color)
                .overlay(Circle().stroke(Stadium.ink, lineWidth: 4))
                .overlay(Circle().inset(by: 6).stroke(.white.opacity(0.54), lineWidth: 2))
                .shadow(color: .black.opacity(0.30), radius: 6, y: 4)
                .scaleEffect(pressed ? 0.94 : 1)
            if pressed {
                Circle().stroke(.white, lineWidth: 4).scaleEffect(1.05)
            }
            Group {
                if tackle {
                    ZStack {
                        Image(systemName: "shield.fill").font(.system(size: size * 0.62))
                        Image(systemName: "soccerball").font(.system(size: size * 0.32))
                            .foregroundStyle(.white)
                    }
                } else if game.easy && game.attacking {
                    if main && !throwIn {
                        ShotSymbol()
                    } else {
                        HStack(spacing: 0) {
                            Image(systemName: "person.fill").offset(y: size * 0.05)
                            Image(systemName: game.human == .home ? "arrow.right" : "arrow.left")
                            Image(systemName: "person.fill").offset(y: -size * 0.05)
                        }.font(.system(size: size * 0.212, weight: .black))
                    }
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: tip.icon)
                            .font(.system(size: size * (game.easy ? 0.43 : 0.25), weight: .heavy))
                        if !game.easy {
                            Text(tip.label).font(Stadium.type(max(11, size * 0.15)))
                                .lineLimit(1).minimumScaleFactor(0.75)
                                .frame(width: size * 0.80)
                        }
                    }
                }
            }
            .foregroundStyle(Stadium.ink).accessibilityHidden(true)
            GameTouchArea(id: "live.\(key.rawValue)", label: tip.label, hint: hint,
                          activate: { session.activate(key) }) { phase, _ in
                switch phase {
                case .down: session.down(key)
                case .drag: break
                case .up, .cancelled: session.release(key, cancelled: phase == .cancelled)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

private struct ShotSymbol: View {
    var body: some View {
        GeometryReader { geo in
            let d = geo.size.width
            ZStack {
                Canvas { context, size in
                    let goal = CGRect(x: d * 0.39, y: d * 0.29, width: d * 0.38, height: d * 0.36)
                    var net = Path()
                    for i in 1...3 {
                        let t = CGFloat(i) / 4
                        let x = goal.minX + t * goal.width
                        let y = goal.minY + t * goal.height
                        net.move(to: CGPoint(x: x, y: goal.minY))
                        net.addLine(to: CGPoint(x: x, y: goal.maxY))
                        net.move(to: CGPoint(x: goal.minX, y: y))
                        net.addLine(to: CGPoint(x: goal.maxX, y: y))
                    }
                    context.stroke(net, with: .color(Stadium.ink), lineWidth: d * 0.012)
                    context.stroke(Path(roundedRect: goal, cornerRadius: 3), with: .color(Stadium.ink), lineWidth: d * 0.036)
                    var trail = Path()
                    for i in 0...2 {
                        let y = d * (0.52 + 0.07 * CGFloat(i))
                        trail.move(to: CGPoint(x: d * 0.2, y: y))
                        trail.addLine(to: CGPoint(x: d * 0.38, y: y - d * 0.05))
                    }
                    context.stroke(trail, with: .color(Stadium.ink), style: .init(lineWidth: d * 0.03, lineCap: .round))
                }
                Image(systemName: "soccerball").resizable().scaledToFit()
                    .background(.white, in: Circle())
                    .frame(width: d * 0.32, height: d * 0.32)
                    .offset(x: -d * 0.06, y: d * 0.06)
            }
        }
    }
}

private extension LiveKey {
    func copy(_ attack: Bool, throwIn: Bool) -> (label: String, icon: String, hint: String) {
        switch self {
        case .tackle: return ("QUITE", "shield.fill", "El rival más cercano intenta sacar la pelota")
        case .shoot where attack && throwIn: return ("SACAR", "arrow.up.forward", "Sacá el lateral")
        case .shoot where attack: return ("TIRO", "scope", "Mantené para cargar y soltá para rematar")
        case .shoot: return ("QUITE", "shield.lefthalf.filled", "Tocá cerca de la pelota")
        case .through where attack: return ("HUECO", "arrow.up.forward", "Tocá para pasar al espacio o mantené para centrar")
        case .through: return ("PRESIÓN", "target", "Mantené para acercarte al rival")
        case .pass where attack: return ("PASE", "arrow.right", "Pasá al pie en la dirección que elegiste")
        case .pass: return ("CAMBIAR", "arrow.triangle.2.circlepath", "Elegí otro defensor cercano")
        case .sprint: return ("PIQUE", "chevron.right.2", "Mantené para correr más rápido")
        }
    }
}

private struct LiveStick: View {
    let session: LiveSession
    let scale: CGFloat
    @State private var start: CGPoint?
    @State private var direction = FieldVector.zero

    var body: some View {
        GeometryReader { geo in
            let base = start ?? CGPoint(x: 151 * scale, y: geo.size.height - 137 * scale)
            let travel = scale * 57
            ZStack {
                Circle().fill(Stadium.ink.opacity(0.62))
                    .overlay(Circle().stroke(.white.opacity(0.88), lineWidth: 2.6))
                Circle().stroke(.white.opacity(0.26), style: StrokeStyle(lineWidth: 1.6, dash: [3, 5])).padding(16 * scale)
                ForEach(0..<4) { index in
                    Image(systemName: "chevron.up")
                        .font(.system(size: 14 * scale, weight: .black))
                        .foregroundColor(.white.opacity(0.85))
                        .offset(y: -70 * scale).rotationEffect(.degrees(Double(index) * 90))
                }
                Circle().fill(start != nil ? Stadium.lime : .white.opacity(0.74))
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.28), radius: 5, y: 3)
                    .frame(width: 78 * scale, height: 78 * scale)
                    .offset(x: direction.x * travel, y: direction.y * travel)
            }
            .frame(width: 183 * scale, height: 183 * scale)
            .position(base)
            .allowsHitTesting(false).accessibilityHidden(true)
            GameTouchArea(id: "live.stick", label: "Mover al jugador", hint: "Arrastrá en cualquier dirección. Soltá para frenar.",
                          circular: false, actions: directions, activate: { session.moveStick(.zero) }) { phase, point in
                switch phase {
                case .down:
                    start = point
                    move(.zero)
                case .drag:
                    if let start {
                        let delta = FieldVector(point.x - start.x, point.y - start.y) / travel
                        move(delta.length < 0.065 ? .zero : delta.limited(1))
                    }
                case .up, .cancelled:
                    start = nil
                    move(.zero)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func move(_ value: FieldVector) {
        direction = value
        session.moveStick(value)
    }

    private var directions: [UIAccessibilityCustomAction] {
        let labels = ["Derecha", "Abajo a la derecha", "Abajo", "Abajo a la izquierda",
                      "Izquierda", "Arriba a la izquierda", "Arriba", "Arriba a la derecha"]
        return labels.enumerated().map { index, name in
            UIAccessibilityCustomAction(name: name) { _ in
                let angle = Double(index) * .pi / 4
                session.moveStick(FieldVector(cos(angle), sin(angle)))
                return true
            }
        }
    }
}

struct LiveControlGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("CONTROLES").font(Stadium.headline(29))
            Label("Mové la palanca para correr y apuntar.", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                .font(Stadium.type(16, .bold)).foregroundStyle(.white)
            Text("CON PELOTA").font(Stadium.type(14)).foregroundStyle(Stadium.ice)
            tip("PASE", "Tocá para pasar al pie.")
            tip("HUECO", "Tocá para pasar al espacio. Mantené para centrar.")
            tip("TIRO", "Apuntá con la palanca. Mantené y soltá para patear.")
            Text("SIN PELOTA").font(Stadium.type(14)).foregroundStyle(Stadium.ice)
            tip("CAMBIAR", "Elegí otro jugador o tocalo en la cancha.")
            tip("PRESIÓN", "Mantené para acercarte al rival.")
            tip("QUITE", "Tocá cuando estés cerca de la pelota.")
            Divider().overlay(Stadium.line)
            tip("PIQUE", "Llevá la palanca hasta el borde para correr más rápido.")
        }
        .textCase(.uppercase)
        .padding(28).frame(maxWidth: 440)
        .background(Stadium.ink, in: RoundedRectangle(cornerRadius: 34))
        .overlay(RoundedRectangle(cornerRadius: 34).stroke(Stadium.line))
    }

    private func tip(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(Stadium.type(15)).foregroundStyle(Stadium.lime)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(width: 84, alignment: .leading)
            Text(detail).font(Stadium.type(16, .bold)).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
