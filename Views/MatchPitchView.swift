import SwiftUI

/// A single drawing surface keeps the 22 articulated players and their effects
/// on the same clock, without a separate animation or timer per player.
struct MatchPitchView: View {
    let home: Team
    let away: Team
    let frame: MatchPresentationFrame?
    let beats: [MatchBeat]
    let progress: Double
    let elapsed: TimeInterval
    let duration: TimeInterval
    let reduceMotion: Bool
    var supportedSide: MatchSide? = nil
    var changes = MatchChanges()

    private var moment: MatchGoalMoment? {
        guard let beat = beats.last(where: {
            $0.action.shotOutcome == .goal && progress >= $0.startProgress
                + ($0.endProgress - $0.startProgress) * MatchPresentation.shotImpactProgress
        }), let scorer = beat.action.primaryPlayer else { return nil }
        let impact = beat.startProgress + (beat.endProgress - beat.startProgress) * MatchPresentation.shotImpactProgress
        let age = (progress - impact) * duration
        guard age < 2.4 else { return nil }
        return MatchGoalMoment(scorer: scorer, age: age, supported: scorer.side == supportedSide)
    }

    private var featuredPlayer: MatchPlayerRef? {
        guard let frame else { return nil }
        if frame.isWide, case .restart = frame.beat.action, frame.beat.id > 0,
           beats.indices.contains(frame.beat.id - 1) {
            return beats[frame.beat.id - 1].action.primaryPlayer
        }
        return frame.ballOwner ?? frame.beat.action.primaryPlayer
    }

    // An in-flight strike and its celebration stay credited to the kicker,
    // even if a substitution is confirmed while the ball is travelling.
    private func lineupTime(_ goal: MatchGoalMoment?) -> Double {
        guard let frame else { return elapsed }
        if let goal {
            let impact = elapsed - goal.age
            if let shot = beats.last(where: { $0.action.shotOutcome == .goal && $0.startProgress * duration <= impact }) {
                return shot.startProgress * duration
            }
        }
        return frame.beat.action.isShot ? frame.beat.startProgress * duration : elapsed
    }

    var body: some View {
        GeometryReader { geo in
            let field = CGRect(x: geo.size.width * 0.075, y: geo.size.height * 0.075,
                               width: geo.size.width * 0.85, height: geo.size.height * 0.85)
            let moment = self.moment
            let styles = MatchKitStyle.pair(home: home, away: away, changes: changes,
                                            at: lineupTime(moment))
            ZStack {
                if reduceMotion {
                    MatchStadium(homeColor: styles.0.primary, awayColor: styles.1.primary)
                }
                Canvas { context, size in
                    #if DEBUG
                    let drawStart = CFAbsoluteTimeGetCurrent()
                    defer { MatchRenderProbe.shared.record(start: drawStart, progress: progress) }
                    #endif
                    guard let frame else { return }
                    if !reduceMotion {
                        MatchBroadcast(frame: frame, beats: beats, time: elapsed, duration: duration,
                                       moment: moment, home: styles.0, away: styles.1).draw(&context, size: size)
                        return
                    }
                    let painter = MatchPitchPainter(field: field, scale: min(1.15, max(0.72, size.width / 1000)))
                    painter.drawCrowd(in: &context, size: size, time: reduceMotion ? 0 : elapsed, moment: moment,
                                      home: styles.0.primary, away: styles.1.primary)
                    if !reduceMotion, let moment {
                        painter.drawCelebration(in: &context, moment: moment,
                                                color: moment.side == .home ? styles.0.primary : styles.1.primary)
                    }
                    painter.drawGoalNets(in: &context, moment: reduceMotion ? nil : moment)
                    painter.drawSetPiece(in: &context, frame: frame)
                    let players = [MatchSide.home, .away].flatMap { side in
                        (0..<11).map { MatchPlayerRef(side: side, index: $0) }
                    }.sorted { a, b in
                        let aY = (a.side == .home ? frame.homePositions : frame.awayPositions)[a.index].y
                        let bY = (b.side == .home ? frame.homePositions : frame.awayPositions)[b.index].y
                        return aY < bY
                    }
                    for player in players {
                        let positions = player.side == .home ? frame.homePositions : frame.awayPositions
                        painter.drawPlayer(in: &context, player: player, point: positions[player.index], frame: frame,
                                           kit: player.side == .home ? styles.0 : styles.1,
                                           time: elapsed, duration: duration, beats: beats, moment: moment,
                                           reduceMotion: reduceMotion)
                    }
                    painter.drawBall(in: &context, frame: frame)
                }
                if let ref = moment?.scorer ?? featuredPlayer {
                    let kit = ref.side == .home ? styles.0 : styles.1
                    if kit.players.indices.contains(ref.index) {
                        MatchNameTag(player: kit.players[ref.index], team: ref.side == .home ? home : away)
                            .padding(16)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    }
                }
                if let moment {
                    goalBanner(moment, kit: moment.side == .home ? styles.0 : styles.1)
                        .scaleEffect(min(1.05, geo.size.height / 650))
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.098)
                } else if frame?.isWide == true {
                    outcomeBadge(.wide)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.15)
                } else if let frame, let outcome = frame.beat.action.shotOutcome,
                          frame.localProgress >= MatchPresentation.shotImpactProgress {
                    outcomeBadge(outcome)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.15)
                } else if let frame, let label = setPieceLabel(frame) {
                    Label(label, systemImage: frame.beat.setPiece == .penalty ? "scope" : "hand.raised.fill")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(Color(hex: "#FFC93C"))
                        .padding(.horizontal, 22).padding(.vertical, 11)
                        .background(Capsule().fill(Color(hex: "#142936").opacity(0.96)))
                        .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 1))
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.13)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.32), radius: 18, y: 12)
        }
        .accessibilityHidden(true)
    }

    private func goalBanner(_ moment: MatchGoalMoment, kit: MatchKitStyle) -> some View {
        let team = moment.side == .home ? home : away
        let gold = Color(hex: "#FFD55B")
        let navy = Color(hex: "#102737")
        let pop = reduceMotion ? 0 : exp(-moment.age * 5) * sin(moment.age * 18)
        return HStack(spacing: 12) {
            CrestView(crest: team.crest, size: 38)
                .padding(6).background(Circle().fill(.white))
            VStack(alignment: .leading, spacing: -3) {
                Text("¡GOOOL!").font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(gold)
                Text(team.short.uppercased()).font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
            ZStack {
                Canvas { context, size in
                    kit.drawShirt(in: &context, rect: CGRect(origin: .zero, size: size))
                }
                .frame(width: 52, height: 44)
                .mask(Image(systemName: "tshirt.fill").resizable().scaledToFit())
                Text("\(kit.number(for: moment.scorer.index))")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundColor(kit.ink)
                    .padding(.horizontal, 2)
                    .background(kit.primary.opacity(0.90), in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .fixedSize()
        .padding(.leading, 10).padding(.trailing, 19).padding(.vertical, 8)
        .background(Capsule().fill(navy))
        .overlay(Capsule().stroke(moment.supported ? gold : .white.opacity(0.72), lineWidth: 2))
        .shadow(color: .black.opacity(0.25), radius: 5, y: 4)
        .scaleEffect(1 + (moment.supported ? 0.14 : 0.08) * pop)
        .opacity(reduceMotion ? 1 : min(1, max(0, (2.4 - moment.age) / 0.35)))
    }

    private func outcomeBadge(_ outcome: MatchShotOutcome) -> some View {
        let label: String = outcome == .saved ? "¡QUÉ ATAJADA!" : outcome == .wide ? "¡AFUERA!" : "¡BLOQUEÓ!"
        let icon = outcome == .saved ? "hand.raised.fill" : outcome == .wide ? "sportscourt.fill" : "shield.fill"
        return Label(label, systemImage: icon)
            .font(.system(size: 18, weight: .black, design: .rounded)).foregroundColor(.white)
            .padding(.horizontal, 20).padding(.vertical, 11)
            .background(Capsule().fill(Color(hex: "#142936").opacity(0.94)))
            .overlay(Capsule().stroke(.white.opacity(0.30), lineWidth: 1))
    }

    private func setPieceLabel(_ frame: MatchPresentationFrame) -> String? {
        switch frame.beat.action {
        case .foul: return "¡FALTA!"
        case let .setPieceSetup(_, kind): return kind == .penalty ? "¡PENAL!" : "TIRO LIBRE · BARRERA LISTA"
        case .shot where frame.beat.setPiece != nil && frame.localProgress < 0.34:
            return frame.beat.setPiece == .penalty ? "RESPIRA… Y PATEA" : "¡VA EL TIRO LIBRE!"
        default: return nil
        }
    }
}

#if DEBUG
/// Opt-in aggregate render diagnostics, never included in Release or user data.
final class MatchRenderProbe: @unchecked Sendable {
    static let shared = MatchRenderProbe()
    // All mutable diagnostic state is protected by this lock.
    private var last: Double?
    private var intervals: [Double] = []
    private var drawTimes: [Double] = []
    private let lock = NSLock()

    func record(start: Double, progress: Double) {
        guard ProcessInfo.processInfo.arguments.contains("--motion-diagnostics") else { return }
        lock.lock()
        defer { lock.unlock() }
        if let last, start > last, start - last < 1 { intervals.append(start - last) }
        last = start
        drawTimes.append(CFAbsoluteTimeGetCurrent() - start)
        if intervals.count >= 240 {
            let ordered = intervals.sorted()
            let fps = Double(intervals.count) / intervals.reduce(0, +)
            let p95 = ordered[Int(Double(ordered.count - 1) * 0.95)] * 1000
            let draw = drawTimes.reduce(0, +) / Double(drawTimes.count) * 1000
            print(String(format: "MATCH-RENDER progress=%.3f fps=%.1f p95-gap-ms=%.1f draw-ms=%.2f", progress, fps, p95, draw))
            intervals.removeAll(keepingCapacity: true)
            drawTimes.removeAll(keepingCapacity: true)
        }
    }
}
#endif

struct MatchGoalMoment {
    let scorer: MatchPlayerRef
    let age: Double
    let supported: Bool
    var side: MatchSide { scorer.side }
}

private struct MatchStadium: View {
    let homeColor: Color
    let awayColor: Color

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            let field = CGRect(x: size.width * 0.075, y: size.height * 0.075,
                               width: size.width * 0.85, height: size.height * 0.85)
            let unit = min(1.15, max(0.72, size.width / 1000))
            let rail = field.insetBy(dx: -size.width * 0.035, dy: -size.height * 0.024)
            let apron = Path(roundedRect: rail, cornerRadius: 24 * unit)
            context.fill(Path(bounds), with: .color(Color(hex: "#102333")))

            // Stationary tiers and aisle breaks are independent of the match clock.
            // Batch by colour so the stands cost a handful of fills.
            var seats = [Path(), Path(), Path(), Path()]
            for right in [false, true] {
                let team = right ? awayColor : homeColor
                for row in 0..<4 {
                    let x = size.width * (0.004 + CGFloat(row) * 0.0085)
                    for i in 0..<58 where i % 15 < 13 {
                        let y = size.height * (0.057 + CGFloat(i) * 0.0155)
                        let bucket = (i * 7 + row * 3 + i / 3 + row * i) % 9
                        let tone = bucket < 4 ? (right ? 1 : 0) : (bucket < 6 ? 2 : 3)
                        let seat = CGRect(x: (right ? size.width - x : x) - unit * 2.3, y: y,
                                          width: unit * 4.6, height: unit * 4.6)
                        seats[tone].addEllipse(in: seat)
                    }
                }
                let strip = CGRect(x: right ? size.width * 0.51 : size.width * 0.075,
                                   y: rail.minY - 3 * unit, width: size.width * 0.415, height: 2 * unit)
                context.fill(Path(strip), with: .color(team.opacity(0.78)))
            }
            let tones = [homeColor.opacity(0.39), awayColor.opacity(0.39), Color.white.opacity(0.32), .white.opacity(0.11)]
            for i in seats.indices { context.fill(seats[i], with: .color(tones[i])) }
            context.stroke(apron, with: .color(.white.opacity(0.21)), lineWidth: 3 * unit)
            context.fill(apron, with: .color(Color(hex: "#19523F")))

            // Continuous mowing stripes extend over the run-off area. Light falls off
            // towards the stands so that pale kits and the ball retain their edges.
            var turf = context
            turf.clip(to: apron)
            turf.fill(apron, with: .linearGradient(
                Gradient(colors: [Color(hex: "#237F4F"), Color(hex: "#39984E"), Color(hex: "#258450")]),
                startPoint: CGPoint(x: field.midX, y: field.minY), endPoint: CGPoint(x: field.midX, y: field.maxY)))
            var stripes = Path()
            let lane = field.width / 16
            for i in stride(from: 0, through: 16, by: 2) {
                stripes.addRect(CGRect(x: field.minX + CGFloat(i) * lane, y: rail.minY,
                                       width: lane, height: rail.height))
            }
            turf.fill(stripes, with: .color(Color(hex: "#CEFF84").opacity(0.087)))
            turf.fill(apron, with: .radialGradient(
                Gradient(colors: [Color(hex: "#EDFF93").opacity(0.10), .clear, Color(hex: "#002838").opacity(0.30)]),
                center: CGPoint(x: field.midX, y: field.midY), startRadius: 0, endRadius: field.width * 0.62))
            turf.stroke(apron, with: .color(Color(hex: "#052D33").opacity(0.26)), lineWidth: 16 * unit)

            // Keep the markings on the same projection as the players and ball.
            var lines = Path(field)
            lines.move(to: CGPoint(x: field.midX, y: field.minY))
            lines.addLine(to: CGPoint(x: field.midX, y: field.maxY))
            let radius = field.width * 0.087
            let lineColor = Color.white.opacity(0.75)
            lines.addEllipse(in: CGRect(x: field.midX - radius, y: field.midY - radius,
                                       width: radius * 2, height: radius * 2))
            var spots = Path()
            spots.addEllipse(in: CGRect(x: field.midX - 3 * unit, y: field.midY - 3 * unit,
                                        width: 6 * unit, height: 6 * unit))
            for right in [false, true] {
                let end = right ? field.maxX : field.minX
                let inward: CGFloat = right ? -1 : 1
                for (w, h) in [(0.16, 0.25), (0.055, 0.135)] {
                    let x = end + inward * field.width * w
                    lines.move(to: CGPoint(x: end, y: field.midY - field.height * h))
                    lines.addLine(to: CGPoint(x: x, y: field.midY - field.height * h))
                    lines.addLine(to: CGPoint(x: x, y: field.midY + field.height * h))
                    lines.addLine(to: CGPoint(x: end, y: field.midY + field.height * h))
                }
                let spot = CGPoint(x: end + inward * field.width * 0.11, y: field.midY)
                spots.addEllipse(in: CGRect(x: spot.x - 2.5 * unit, y: spot.y - 2.5 * unit,
                                            width: 5 * unit, height: 5 * unit))
                let angle = acos(field.width * 0.05 / max(1, radius))
                let axis = right ? Double.pi : 0
                var arc = Path()
                arc.addArc(center: spot, radius: radius, startAngle: .radians(axis - angle),
                           endAngle: .radians(axis + angle), clockwise: false)
                // Stroke separately. Appending an arc to the open six-yard box
                // can connect its last point to the beginning of the arc.
                context.stroke(arc, with: .color(lineColor), lineWidth: 1.9 * unit)
                for bottom in [false, true] {
                    let y = bottom ? field.maxY : field.minY
                    let corner = field.width * 0.014
                    let vy: CGFloat = bottom ? -corner : corner
                    let vx = corner * inward
                    lines.move(to: CGPoint(x: end + vx, y: y))
                    lines.addCurve(to: CGPoint(x: end, y: y + vy),
                                   control1: CGPoint(x: end + vx, y: y + vy * 0.55),
                                   control2: CGPoint(x: end + vx * 0.55, y: y + vy))
                }
            }
            context.stroke(lines, with: .color(lineColor), lineWidth: 1.9 * unit)
            context.fill(spots, with: .color(.white.opacity(0.88)))
            for right in [false, true] {
                for bottom in [false, true] {
                    let x = right ? field.maxX : field.minX
                    let y = bottom ? field.maxY : field.minY
                    let direction: CGFloat = right ? 1 : -1
                    var flag = Path()
                    flag.move(to: CGPoint(x: x, y: y + unit))
                    flag.addLine(to: CGPoint(x: x, y: y - 13 * unit))
                    context.stroke(flag, with: .color(.white), lineWidth: 1.6 * unit)
                    flag.addLine(to: CGPoint(x: x + direction * 11 * unit, y: y - 9 * unit))
                    flag.addLine(to: CGPoint(x: x, y: y - 5 * unit))
                    context.fill(flag, with: .color(Color(hex: "#FFD440")))
                }
            }
            // A single wordmark stays readable even under two white home shirts.
            let baseline = CGPoint(x: size.width / 2, y: size.height * 0.975)
            let labelSize = min(11 * unit, size.height * 0.024)
            context.draw(Text("CAMISETAS BASTI").font(.system(size: labelSize, weight: .black, design: .rounded))
                .tracking(1.8 * unit).foregroundColor(.white), at: baseline)
            for right in [false, true] {
                let color = right ? awayColor : homeColor
                var ribbon = Path()
                for i in 0..<12 {
                    let width = size.width * 0.026
                    let x = size.width * 0.085 + CGFloat(i) * width
                    let rect = CGRect(x: right ? size.width - x - width : x, y: baseline.y - 3 * unit,
                                      width: width - 2 * unit, height: 6 * unit)
                    ribbon.addRoundedRect(in: rect, cornerSize: CGSize(width: 1.5, height: 1.5))
                }
                context.fill(ribbon, with: .color(color.opacity(0.72)))
            }
        }
    }
}

/// Camera-space stance in player units. The support foot stops next to the
/// ball. The striking ankle passes through the tangent exactly at release.
struct KickPose {
    let age: Double
    let heading: Double
    let leg: Double
    let weight: Double

    init(live: LivePlayer) {
        age = live.kick > 0 ? 0.29 - live.kick : 0.47 - live.challenge
        leg = live.facing.x > 0 ? 1 : -1
        heading = atan2(live.facing.y, live.facing.x)
        weight = 1 - MatchMotionTimeline.smooth(max(0, age) / 0.29)
    }

    init(beat: MatchBeat, time: Double, duration: Double, end: Double) {
        let span = (beat.endProgress - beat.startProgress) * duration
        let release = MatchPresentation.releaseTime(beat, duration: duration) ?? 0
        let dt = time - beat.startProgress * duration - release * span
        age = dt
        let dx = beat.ballEnd.x - beat.ballStart.x
        let dy = (beat.ballEnd.y - beat.ballStart.y) / MatchPitchLayout.aspectRatio
        leg = end == 0 ? (dx >= 0 ? 1 : -1) : end
        heading = end == 0 ? atan2(dy, dx) : -.pi / 2 + end * 0.23
        let set = min(0.28, span * release)
        let exit = max(0.001, min(0.36, span * (1 - release)))
        weight = MatchMotionTimeline.smooth((dt + set) / max(0.001, 0.77 * set))
            * (1 - MatchMotionTimeline.smooth((dt / exit - 0.20) / 0.80))
    }

    // The instep accelerates through the ball instead of reaching the apex
    // before contact. Rise is low on the way down, then follows the strike.
    var extensionAmount: Double {
        let s = MatchMotionTimeline.smooth
        if age < -0.13 { return -s((age + 0.29) / 0.16) }
        if age < 0.085 { return -1 + 2 * s((age + 0.13) / 0.215) }
        return 1
    }

    static func stance(heading: Double, leg: Double, radius: Double, behind: Bool) -> CGPoint {
        let x = cos(heading), y = sin(heading)
        let depth = behind ? 0.23 : 0.40
        let toe = min(1, abs(x - y * leg * 0.25))
        let edge = 1.42 + 3.02 * toe
        // At impact the ankle is 3.75 ahead of the hip, 2.18 above the turf.
        // Bias nearly head-on strikes to the inside of the boot to keep it
        // visible around the silhouette from the end-line camera.
        let offsetX = -leg * 3.99 * y + x * 3.75
        let offsetY = -2.18 + depth * (leg * 3.99 * x + y * 3.75)
        let tangent = behind ? leg : x / max(0.65, abs(x))
        let vertical = behind ? 0 : y * (1 - abs(tangent))
        return CGPoint(x: offsetX + tangent * (radius + edge),
                       y: offsetY + radius * 0.94 + vertical * (radius + 1.2))
    }
}

struct MatchPitchPainter {
    var strike: KickPose? = nil
    var angleOffset: Double = 0
    var heroTime: Double? = nil
    var broadcast = false
    var forcedLook: Double? = nil
    var isEndView = false
    let field: CGRect
    let scale: CGFloat

    func point(_ p: PitchPoint) -> CGPoint {
        CGPoint(x: field.minX + p.x * field.width, y: field.minY + p.y * field.height)
    }

    func drawSetPiece(in context: inout GraphicsContext, frame: MatchPresentationFrame) {
        guard case let .setPieceSetup(taker, kind) = frame.beat.action else { return }
        let ball = point(frame.beat.ballEnd)
        context.stroke(Path(ellipseIn: CGRect(x: ball.x - 11, y: ball.y - 7, width: 22, height: 14)),
                       with: .color(.white.opacity(0.7)), lineWidth: 1.5)
        if kind == .freeKick {
            let defenders = taker.side == .home ? frame.awayPositions : frame.homePositions
            guard defenders.count > 3 else { return }
            // A short vanishing-spray line makes the three-player wall easy to read.
            var spray = Path()
            let wall = (1...3).map { point(defenders[$0]) }.sorted { $0.y < $1.y }
            spray.move(to: CGPoint(x: wall[0].x - taker.side.attackDirection * 9, y: wall[0].y - 9))
            for player in wall {
                spray.addLine(to: CGPoint(x: player.x - taker.side.attackDirection * 9, y: player.y + 9))
            }
            context.stroke(spray, with: .color(.white.opacity(frame.localProgress)),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [3, 3]))
        }
    }

    func drawCrowd(in context: inout GraphicsContext, size: CGSize, time: Double,
                   moment: MatchGoalMoment?, home: Color, away: Color) {
        let cheering = moment != nil && time != 0
        var people = [Path(), Path(), Path(), Path()]
        for row in 0..<3 {
            for seat in 0..<100 where seat % 25 < 23 {
                let phase = Double(seat) * 0.71 + Double(row) * 1.8
                let bounce = time == 0 ? 0 : sin(time * (cheering ? 9 : 1.8) + phase) * (cheering ? 2.0 : 0.35)
                let x = size.width * (0.065 + Double(seat) * 0.0089)
                let y = size.height * (0.008 + Double(row) * 0.013) + bounce
                let pattern = (seat + row * 5 + row * seat % 7) % 10
                let index = pattern < 5 ? (seat < 50 ? 0 : 1) : pattern < 8 ? 2 : 3
                let r = (2.2 + Double(pattern % 3) * 0.32) * scale
                people[index].addEllipse(in: CGRect(x: x - r, y: y, width: 2 * r, height: r * 2.2))
            }
        }
        let colors = [home, away, Color.white.opacity(0.6), Color(hex: "#F2C591").opacity(0.73)]
        for i in people.indices {
            context.fill(people[i], with: .color(colors[i].opacity(cheering ? 0.96 : 0.61)))
        }
    }

    func drawGoalNets(in context: inout GraphicsContext, moment: MatchGoalMoment?) {
        for right in [false, true] {
            let ripple = moment.map { goal -> Double in
                guard (goal.side == .home) == right else { return 0 }
                return sin(goal.age * 25) * exp(-goal.age * 4) * 6
            } ?? 0
            var net = context
            net.translateBy(x: right ? field.maxX : field.minX, y: field.midY)
            net.scaleBy(x: right ? 1 : -1, y: 1)
            let w = field.width * 0.031
            let h = field.height * 0.105
            let lift = scale * 5
            func knot(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                CGPoint(x: u * (w + ripple * (1 - v * v)), y: h * v * (1 - u * 0.11) - lift * u)
            }
            var outline = Path()
            outline.addLines([knot(0, -1), knot(1, -1)])
            outline.addQuadCurve(to: knot(1, 1), control: CGPoint(x: w + 2 * ripple, y: -lift))
            outline.addLine(to: knot(0, 1))
            outline.closeSubpath()
            var shade = net
            shade.translateBy(x: 1, y: scale * 6)
            shade.fill(outline, with: .color(.black.opacity(0.26)))
            net.fill(outline, with: .linearGradient(
                Gradient(colors: [Color(hex: "#102F3C"), Color(hex: "#436974")]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
            var mesh = Path()
            for column in 1..<5 {
                let u = CGFloat(column) / 5
                mesh.move(to: knot(u, -1))
                mesh.addQuadCurve(to: knot(u, 1), control: CGPoint(x: (w + 2 * ripple) * u, y: -lift * u))
            }
            for row in 1..<16 {
                let v = CGFloat(row) / 8 - 1
                mesh.move(to: knot(0, v))
                mesh.addLine(to: knot(1, v))
            }
            net.stroke(mesh, with: .color(.white.opacity(0.36)), lineWidth: 0.8 * scale)
            net.stroke(outline, with: .color(.white.opacity(0.74)), lineWidth: 1.6 * scale)
            var posts = Path()
            posts.addLines([knot(0.26, -1), knot(0, -1), knot(0, 1), knot(0.26, 1)])
            net.stroke(posts, with: .color(.white),
                       style: StrokeStyle(lineWidth: 3.2 * scale, lineCap: .round, lineJoin: .round))
        }
    }

    func drawPlayer(in context: inout GraphicsContext, player: MatchPlayerRef, point position: PitchPoint,
                    frame: MatchPresentationFrame?, kit: MatchKitStyle, time: Double, duration: Double,
                    beats: [MatchBeat], moment: MatchGoalMoment?, reduceMotion: Bool, live: LivePlayer? = nil) {
        let pose: MatchPlayerMotion
        if let live {
            pose = MatchPlayerMotion(heading: live.heading, speed: live.velocity.length / 105,
                                     gaitPhase: live.stride, turn: live.turn)
        } else if let frame {
            pose = (player.side == .home ? frame.homeMotion : frame.awayMotion)[player.index]
        } else { return }
        let local = frame?.localProgress ?? 0
        let approaching = isEndView && frame?.beat.action.primaryPlayer == player && frame?.beat.action.isShot == true
        let runIn = MatchMotionTimeline.smooth(local / 0.055)
            * (1 - MatchMotionTimeline.smooth((local - 0.22) / 0.10))
        let staged = isEndView && forcedLook != nil
        let effort = MatchMotionTimeline.smooth(pose.speed / 0.038)
        let running = reduceMotion ? 0 : approaching ? runIn : staged ? 0 : sqrt(effort)
        let sprint = MatchMotionTimeline.smooth((pose.speed - 0.027) / 0.045)
        let hero = moment?.scorer == player
        let celebrates = moment?.side == player.side && (hero || player.index >= 6)
        let delay = hero ? 0 : 0.20 + Double(10 - player.index) * 0.09
        let age = max(0, (moment?.age ?? 0) - delay)
        let fade = 1 - MatchMotionTimeline.smooth(((moment?.age ?? 0) - 1.85) / 0.52)
        let cheer = celebrates ? (reduceMotion ? 1 : MatchMotionTimeline.smooth(age / 0.22) * fade) : 0
        let glide = reduceMotion ? 0 : MatchMotionTimeline.smooth((age - 0.90) / 0.45)
        let flight = min(1, age / (hero ? 0.73 : 0.52))
        let leap = !reduceMotion && celebrates ? 4 * flight * (1 - flight) : 0
        // Open to the incoming ball and give with it on the near boot.
        // Include defenders stepping in to take possession.
        let seconds = frame.map { max(0.1, ($0.beat.endProgress - $0.beat.startProgress) * duration) } ?? 0
        var control = 0.0
        if let frame, broadcast, !isEndView, moment == nil, frame.beat.action.endingBallOwner == player,
           let arrival = MatchPresentation.reception(frame.beat) {
            let age = (local - arrival) * seconds
            let settle = min(0.24, (1 - arrival) * seconds)
            control = MatchMotionTimeline.smooth((age + 0.26) / 0.26)
                * (1 - MatchMotionTimeline.smooth(age / settle))
        }
        let baseHeading = forcedLook ?? (heroTime == nil ? pose.heading + angleOffset : Double.pi / 2)
        let faceCrowd = atan2(cos(baseHeading), sin(baseHeading))
        let rotation = (strike?.heading ?? baseHeading) - baseHeading
        // Use a continuous lateral component so a ball arriving from
        // directly behind cannot flip the torso between consecutive frames.
        let passY = frame.map { $0.beat.ballStart.y - $0.beat.ballEnd.y } ?? 0
        let passX = frame.map { $0.beat.ballStart.x - $0.beat.ballEnd.x } ?? 0
        let incoming = control > 0 ? atan2(passY / MatchPitchLayout.aspectRatio, passX) : 0
        let opening = control > 0 ? 1.12 * sin(incoming - baseHeading) * control : 0
        let heading = baseHeading + faceCrowd * cheer + opening
            + atan2(sin(rotation), cos(rotation)) * (strike?.weight ?? 0)
        let forward = CGPoint(x: cos(heading), y: sin(heading))
        let isKeeper = player.index == 0
        let plant = strike?.weight ?? 0
        let swing = strike?.extensionAmount ?? 0
        let inWall = frame?.beat.setPiece == .freeKick && (1...3).contains(player.index)
            && frame?.beat.action.primaryPlayer?.side != player.side && frame?.beat.action.isShot == true
        let wallAge = (local - 0.29) * seconds
        let wallJump = inWall && wallAge > 0 && wallAge < 0.55 ? sin(wallAge / 0.55 * .pi) * 6 : 0
        let height = hero ? (moment?.supported == true ? 12.0 : 10.0) : 4.0
        let jump = reduceMotion ? 0 : max(wallJump, leap * height)

        // Carry the keeper's landing into the next beat instead of snapping upright.
        let recentShot = isKeeper ? beats.last(where: {
            $0.action.isShot && $0.action.primaryPlayer?.side != player.side
                && $0.startProgress * duration <= time
        }) : nil
        var dive = reduceMotion ? 0 : MatchMotionTimeline.smooth((live?.dive ?? 0) / 0.45)
        var diveDirection = live?.diveSign ?? 1
        if !reduceMotion, let shot = recentShot, shot.action.shotOutcome != .blocked {
            let shotSeconds = (shot.endProgress - shot.startProgress) * duration
            let contactTime = (shot.startProgress + (shot.endProgress - shot.startProgress) * 0.30) * duration
            let impactTime = (shot.startProgress + (shot.endProgress - shot.startProgress) * MatchPresentation.shotImpactProgress) * duration
            dive = MatchMotionTimeline.smooth((time - contactTime) / max(0.12, shotSeconds * 0.42))
                * (1 - MatchMotionTimeline.smooth((time - impactTime - 0.18) / 0.85))
            if isEndView && frame?.beat.action.isShot == true {
                dive = MatchMotionTimeline.smooth((local - 0.33) / 0.44)
            }
            diveDirection = shot.ballEnd.y < 0.5 ? -1 : 1
        }
        // A save ends at the gloves. Rotate towards the incoming shot and let
        // the legs trail behind the shared contact point during the landing.
        let saving = dive > 0 && recentShot?.action.shotOutcome == .saved
        let active = frame?.ballOwner == player && !saving
        var angle = dive * diveDirection * 1.15
        var offset = CGPoint(x: diveDirection * dive * 5, y: dive * 7 - jump)
        if dive > 0, recentShot?.action.shotOutcome == .goal {
            // A beaten keeper reaches back toward the post on their own side.
            // The hands follow the corner, never the screen's left/right axis.
            let towardGoal = -player.side.attackDirection
            angle = towardGoal * (.pi / 2 + diveDirection * 0.48) * dive
            offset.x = towardGoal * 6 * dive
            offset.y = diveDirection * 4 * dive
        }
        if saving, let shot = recentShot, let frame {
            let side = player.side.attackDirection
            let tilt = (shot.ballEnd.y - 0.5) * 5
            angle = side * (.pi / 2 + tilt) * dive
            // Reach into the flight over the last quarter of the shot. Follow
            // only the final touch length, then settle with the ball at impact.
            let dx = (frame.ball.x - position.x) * field.width / scale
            let dy = (frame.ball.y - position.y) * field.height / scale
            let impact = MatchPresentation.shotImpactProgress
            let reach = MatchMotionTimeline.smooth((local - impact + 0.25) / 0.25)
            let grip = frame.beat.action.isShot ? reach * min(1, 14 / max(1, hypot(dx, dy))) : 0
            offset.x = (dx * grip - 39.8 * sin(angle)) * dive
            offset.y = (dy * grip - 2 + 39.8 * cos(angle) * dive) * dive
        }
        if isEndView && isKeeper && dive > 0, let shot = recentShot {
            let side = shot.action.primaryPlayer?.side.attackDirection ?? 1
            let direction = (shot.ballEnd.y >= 0.5 ? 1.0 : -1.0) * side
            let centerShot = abs(shot.ballEnd.y - 0.5) < 0.02
            let stretch = centerShot && !saving ? -direction : direction
            angle = stretch * dive * 1.24
            offset.x = saving ? -40.2 * sin(angle) : 3 * stretch * dive
            offset.y = saving ? (40.2 * cos(angle) - 3.2) * dive : -2 * dive
        }
        let skin = Self.skinColors[player.index % Self.skinColors.count]
        let shorts = kit.shorts
        let keeperColor = player.side == .home ? Self.homeKeeper : Self.awayKeeper
        var ctx = context
        let center = point(position)
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        // Ground shadows and ownership cues do not bob with the torso.
        var shadow = ctx
        if dive > 0 {
            shadow.translateBy(x: offset.x + 15 * sin(angle), y: offset.y - 15 * cos(angle) * dive)
            shadow.rotate(by: .radians((angle - (angle > 0 ? 1 : -1) * .pi / 2) * dive))
        }
        shadow.fill(Path(ellipseIn: CGRect(x: -6 - dive * 8, y: -1, width: 22 + dive * 12, height: 8)),
                 with: .color(.black.opacity(0.13 - jump * 0.01)))
        shadow.fill(Path(ellipseIn: CGRect(x: -8 - dive * 4, y: -1, width: 17 + dive * 8, height: 5)),
                 with: .color(.black.opacity(0.20 - jump * 0.012)))
        if kit.requiresTeamOutline && !isKeeper {
            ctx.stroke(Path(ellipseIn: CGRect(x: -13, y: -3, width: 26, height: 10)),
                       with: .color(player.side == .home ? .white : Color(hex: "#FFC93C")),
                       style: StrokeStyle(lineWidth: 1.4, dash: player.side == .home ? [] : [2, 3]))
        }
        let supporting = moment == nil && (frame?.beat.action.receiver == player || frame?.beat.action.defender == player)
        if control > 0, !active, frame?.isWide != true {
            ctx.stroke(Path(ellipseIn: CGRect(x: -14, y: -4, width: 28, height: 11)),
                       with: .color(.white.opacity(0.82 * control)),
                       style: StrokeStyle(lineWidth: 1.65, dash: [4, 3]))
        }
        if heroTime == nil && (active || (supporting && !broadcast)) {
            let color: Color = active ? Color(hex: "#FFEA5F") : frame?.beat.action.defender == player
                ? Color(hex: "#FF7B3D") : Color(hex: "#FFC93C")
            ctx.stroke(Path(ellipseIn: CGRect(x: -14, y: -4, width: 28, height: 11)),
                       with: .color(color.opacity(active ? 1 : 0.75)),
                       style: StrokeStyle(lineWidth: active ? 2.1 : 1.4, dash: active ? [] : [2, 4]))
        }
        if active && heroTime == nil {
            var pointer = Path()
            pointer.addLines([CGPoint(x: -5, y: -42), CGPoint(x: 5, y: -42), CGPoint(x: 0, y: -36)])
            pointer.closeSubpath()
            ctx.stroke(pointer, with: .color(Color(hex: "#132B42")), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            ctx.fill(pointer, with: .color(Color(hex: "#FFEE63")))
        }
        ctx.translateBy(x: offset.x, y: offset.y)
        ctx.rotate(by: .radians(angle))
        if hero && heroTime == nil && !isEndView {
            let size = 1 + 0.24 * cheer
            ctx.scaleBy(x: size, y: size)
            var star = Path()
            for i in 0..<10 {
                let theta = Double(i) * .pi / 5 - .pi / 2
                let radius = i.isMultiple(of: 2) ? 7.5 : 3.7
                let vertex = CGPoint(x: cos(theta) * radius, y: -42 + sin(theta) * radius)
                if i == 0 { star.move(to: vertex) } else { star.addLine(to: vertex) }
            }
            star.closeSubpath()
            ctx.stroke(star, with: .color(Color(hex: "#132B42").opacity(cheer)), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            ctx.fill(star, with: .color(Color(hex: "#FFE55F").opacity(cheer)))
        }
        let close = scale >= 1.85
        let courage = hero ? cheer : 0
        let drive = running * (1 - control * 0.80) * (1 - plant) * (1 - dive) * (1 - leap)
        let runUp = MatchMotionTimeline.smooth(local / 0.26)
        let phase = heroTime.map { $0 * 11 } ?? (approaching ? 16 * (runUp - 1) : pose.gaitPhase)
        let stride = cos(phase) * drive
        let waiting = isEndView && frame?.beat.setPiece != nil && frame?.beat.action.primaryPlayer == player
        let poise = waiting ? (1 - running) * (1 - plant) * (1 - cheer) : 0
        let breath = reduceMotion ? 0 : sin(time * 3.5) * poise
        let bob = (0.30 + (0.76 + 0.34 * sprint) * cos(phase * 2)) * drive
        let strongSide = strike?.leg ?? (isEndView && forcedLook != nil && !isKeeper ? (forward.x > 0 ? 1.0 : -1.0) : 1.0)
        let tilt = forward.x * ((0.25 + sprint * 0.12) * drive + 0.13 * swing * plant) + pose.turn * drive * 0.16
            - courage * (1 - glide) * 0.14 - strongSide * plant * 0.13 + 0.045 * stride + strongSide * (0.06 * poise + 0.015 * breath)
        let yaw = heading - 0.34 * stride + strongSide * (swing * plant * 0.36 + 0.23 * poise)
        let facing = CGPoint(x: cos(yaw), y: sin(yaw))
        let width = 0.70 + 0.30 * abs(facing.y)
        let farSide = forward.x >= 0 ? -1.0 : 1.0
        let depth = isEndView ? 0.23 : 0.40
        let ready = isKeeper ? (1 - dive) : 0
        // Keep left and right limbs on their own side as the keeper rotates.
        let diveAcross = forward.y >= 0 ? -1.0 : 1.0
        let pelvicHeight = 14.4 + bob - control * 1.45 - ready * 1.3 - 0.57 * plant + 0.11 * breath
        let balance = 0.55 * sin(phase) * drive - strongSide * (plant + 0.5 * poise)
        let ink = isKeeper ? Color.white : kit.ink
        let edge = Self.playerEdge
        func bodyPoint(_ lateral: Double, _ height: Double, _ reach: Double = 0) -> CGPoint {
            let across = lateral * (1 - dive)
            let x = -across * forward.y + forward.x * reach + lateral * dive * diveAcross
            return CGPoint(x: x, y: -height + depth * (across * forward.x + forward.y * reach))
        }
        func mix(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        func stroke(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ weight: Double) {
            var path = Path()
            path.move(to: a)
            path.addLine(to: b)
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round))
        }
        // Model each leg with a planted boot and a two-segment knee. The heel
        // recovers behind the hip, then the knee leads the foot into the stride.
        let sock = isKeeper ? keeperColor : kit.socks
        let boot = Self.boots[player.index % Self.boots.count]
        for side in [farSide, -farSide] {
            let cycle = phase + (side < 0 ? 0 : .pi)
            // Fold the heel immediately after push-off, then lead with the
            // knee. Both boots briefly clear the ground between contacts.
            let recovery = max(0, sin(cycle + 0.56))
            let airborne = max(0, cos(phase * 2) + 0.15) * drive
            let isStriking = side == strongSide
            let kick = isStriking ? plant * swing : 0
            let rest = side * (1.7 + poise * 0.87) * (1 - running) * (1 - plant) * (1 - dive)
            let extensionReach = swing < 0 ? swing * 9.9 : 12.12 * swing
            let driveReach = isStriking ? plant * extensionReach : 0
            let trap = side == (passY >= 0 ? 1.0 : -1.0) ? control : 0
            let reach = 5.3 * trap + side * stride * (7.4 + 2.05 * sprint) + rest + driveReach - side * leap * 4.2
            let strikeLift = swing < 0 ? 0.25 + 8.8 * swing * swing : 0.25 + 5.64 * swing * swing
            let lift = recovery * (5.6 + 2.2 * sprint) * drive + airborne * 1.58 + (isStriking ? plant * strikeLift : 0) + leap * (side > 0 ? 5 : 1)
            let spread = 3.34 + 2.5 * trap + 1.1 * ready - 1.5 * drive + (isStriking ? 0.65 : -1.6) * plant
            let hipHeight = pelvicHeight + side * stride * 0.35
            let ankleHeight = lift + 1.39
            let drop = hipHeight - ankleHeight
            let length = max(1, hypot(reach, drop))
            let bend = sqrt(max(0, 7.27 * 7.27 - length * length * 0.25))
            let kneeReach = reach * 0.5 + drop * bend / length
            let kneeHeight = (hipHeight + ankleHeight) * 0.5 + reach * bend / length
            let hip = bodyPoint(side * 2.18 + balance, hipHeight)
            let knee = bodyPoint(side * (spread * 0.68 + 0.85) + balance * 0.45, kneeHeight, kneeReach)
            let foot = bodyPoint(side * spread, ankleHeight, reach)
            if close && jump < 1 && dive < 0.3 && lift < 2 {
                let shadow = CGRect(x: foot.x - 2.3, y: foot.y + 0.94 + lift, width: 4.9, height: 1.18)
                ctx.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.28 - lift * 0.14)))
            }
            drawLimb(in: &ctx, hip, knee, 3.72, 2.72, skin)
            let cuff = mix(knee, foot, 0.22)
            drawLimb(in: &ctx, knee, cuff, 2.75, 2.54, skin)
            drawLimb(in: &ctx, cuff, foot, 2.94, 1.96, sock, bulge: 0.5, hem: true, flatTop: true)
            if close {
                drawLimb(in: &ctx, cuff, mix(knee, foot, 0.31), 3.02, 3.04, shorts, hem: true)
                drawLimb(in: &ctx, mix(knee, foot, 0.34), mix(knee, foot, 0.39), 3, 2.96, .white.opacity(0.86), hem: true)
            }
            let hem = mix(hip, knee, 0.67)
            drawLimb(in: &ctx, mix(hip, knee, -0.23), hem, 4.66, 4.49, shorts, bulge: 0.29, hem: true)
            if close {
                let seam = -forward.y * side * 1.78
                stroke(CGPoint(x: hip.x + seam, y: hip.y), CGPoint(x: hem.x + seam, y: hem.y - 0.55),
                       sock.opacity(0.87), 0.40)
            }
            drawBoot(in: &ctx, at: foot, side: side, forward: forward, color: boot,
                     flex: min(1, lift / 6.6), follow: max(0, kick), edge: edge)
        }
        let waist = bodyPoint(balance, pelvicHeight)
        let shoulders = CGPoint(x: waist.x + sin(tilt) * 9.45, y: waist.y - cos(tilt) * 9.45 - 0.15 * breath)
        let chest = 1.0 + courage * 0.03
        func arm(_ side: Double) {
            let counter = -side * cos(phase - 0.16) * drive
            let swingArm = counter * (5.9 + 1.35 * sprint) - side * strongSide * plant * 3.4
            let shoulderX = side * (-4.46 * facing.y * (1 - dive) + dive * 4.46 * diveAcross)
            let shoulder = CGPoint(x: shoulders.x + shoulderX,
                                    y: shoulders.y + side * facing.x * depth * 3.4 + shoulderX * tilt)
            let poisedArm = poise * side * strongSide
            let flare = 6.78 + control * 2.5 + 1.55 * ready + 3.3 * plant + 0.93 * drive + 0.52 * poisedArm
            let bend = (3.0 + 0.55 * sprint) * drive + 1.7 * ready + 1.3 * plant + 0.33 * poise
            var elbow = bodyPoint(side * flare + balance, pelvicHeight + 3.3 + bend * 0.43, swingArm - 1.0)
            var hand = bodyPoint(side * (flare + 0.38 - 1.41 * poisedArm + 0.58 * drive) + balance, pelvicHeight - 2.0 + bend * 1.95 + counter * 4.3 + 0.64 * poisedArm, swingArm + 1.55 + bend)
            if dive > 0 {
                let outside = side * diveAcross
                let extensionPhase = 4 * dive * (1 - dive)
                elbow = mix(elbow, CGPoint(x: outside * (saving ? 7.65 : 10.3), y: -29.2), dive)
                hand = mix(hand, CGPoint(x: outside * (saving ? 5.1 : 13.8), y: saving ? -37.1 : -33.1), dive)
                elbow.x += outside * 2.6 * extensionPhase
                hand.x += outside * (saving ? 6.9 : 4.0) * extensionPhase
            } else if cheer > 0 {
                let punch = hero && side < 0 ? 1 - glide : 0
                let skyward = hero ? punch : (player.index >= 8 || side > 0 ? 0.65 : 0)
                let reachOut = hero ? 17.7 : 15.8
                elbow = mix(elbow, CGPoint(x: -side * (11.1 - skyward * 1.9), y: -23.5 - skyward * 5.5), cheer)
                hand = mix(hand, CGPoint(x: -side * (reachOut - 9.1 * skyward), y: -23.7 - skyward * 11.8), cheer)
            }
            drawLimb(in: &ctx, shoulder, elbow, 3.0, 2.38, skin)
            drawLimb(in: &ctx, elbow, hand, 2.35, 1.75, skin, bulge: 0.32)
            let sleeve = isKeeper ? keeperColor : kit.sleeveColor
            drawLimb(in: &ctx, shoulder, mix(shoulder, elbow, 0.63), 4.39, 3.85, sleeve, hem: true)
            if close {
                drawLimb(in: &ctx, mix(shoulder, elbow, 0.57), mix(shoulder, elbow, 0.65),
                         3.9, 3.93, ink.opacity(0.78), hem: true)
                drawLimb(in: &ctx, mix(elbow, hand, 0.60), mix(elbow, hand, 0.76),
                         2.33, 2.16, .white.opacity(0.91), hem: true)
            }
            var palm = ctx
            palm.translateBy(x: hand.x, y: hand.y)
            palm.rotate(by: .radians(atan2(hand.y - elbow.y, hand.x - elbow.x) - .pi / 2))
            let r = isKeeper ? 2.15 : 1.32 + 0.28 * cheer
            let fist = Path(roundedRect: CGRect(x: -r, y: -r * 0.89, width: 2 * r, height: 2.29 * r), cornerRadius: r * 0.84)
            let material: Color = isKeeper ? .white : skin
            palm.fill(fist, with: .color(material))
            if close {
                palm.fill(fist, with: .linearGradient(Gradient(colors: [.white.opacity(0.23), .clear, .black.opacity(0.30)]),
                                                      startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
                let thumb = Path(ellipseIn: CGRect(x: (-side * 0.84 - 0.45) * r, y: -r * 0.61, width: r * 0.95, height: r * 1.35))
                palm.fill(thumb, with: .color(material))
                palm.stroke(thumb, with: .color(.black.opacity(0.15)), lineWidth: 0.16)
            }
        }
        arm(farSide)
        var torso = ctx
        torso.translateBy(x: waist.x, y: waist.y)
        torso.rotate(by: .radians(tilt))
        torso.scaleBy(x: width * chest, y: 1)
        torso.fill(Path(roundedRect: CGRect(x: -4.46, y: -1.42, width: 8.92, height: 4.04), cornerRadius: 1.31),
                   with: .color(shorts))
        let front = max(0, min(1, (facing.y + 0.2) * 2.5))
        drawJersey(in: &torso, kit: kit, keeper: isKeeper ? keeperColor : nil, ink: ink, edge: edge,
                   number: kit.number(for: player.index), front: front, profile: facing.x)
        arm(-farSide)
        let neck = CGPoint(x: waist.x + sin(tilt) * 12.08, y: waist.y - cos(tilt) * 12.08)
        let head = CGPoint(x: neck.x + 0.72 * forward.x + 0.38 * tilt, y: neck.y - 3.69 + 0.28 * forward.y - 0.11 * breath)
        if close {
            stroke(neck, head, skin, 3.12)
            stroke(neck, head, .black.opacity(0.19), 3.12)
        }
        var face = ctx
        face.translateBy(x: head.x, y: head.y)
        face.rotate(by: .radians(tilt * 0.36))
        face.scaleBy(x: 0.92, y: 0.92)
        let hair = Self.hairColors[player.index % Self.hairColors.count]
        let back = max(0, min(1, -forward.y * 1.6))
        let look = forward.x + strongSide * poise * 0.14
        if scale >= 1.85 {
            drawPortrait(in: &face, skin: skin, hair: hair, look: look, back: back,
                         style: player.index % 3, smile: hero ? cheer : 0)
            return
        }
        let skull = Path(ellipseIn: CGRect(x: -4.75, y: -4.9, width: 9.5, height: 10))
        face.fill(skull, with: .color(skin))
        face.stroke(skull, with: .color(.black.opacity(0.27)), lineWidth: 0.65)
        // Side hair widens toward the back of the head as the face turns away.
        let cut = player.index % 3
        var hairline = Path()
        hairline.move(to: CGPoint(x: -4.8, y: 1 + 2.6 * look + back * 2))
        hairline.addCurve(to: CGPoint(x: 4.8, y: 1 - 2.6 * look + back * 2),
                          control1: CGPoint(x: -7, y: cut == 1 ? -9 : -6.8),
                          control2: CGPoint(x: 7, y: cut == 0 ? -9 : -6.8))
        hairline.addQuadCurve(to: CGPoint(x: -4.8, y: 1 + 2.6 * look + back * 2),
                              control: CGPoint(x: -look * 3.2, y: -5 + back * 12))
        face.fill(hairline, with: .color(hair))
        if cut == 1 {
            face.fill(Path(ellipseIn: CGRect(x: -3.3, y: -6.2, width: 5.7, height: 3.5)), with: .color(hair))
        }
        if back < 0.95 {
            let eye = Self.eyeColor
            let nearEye = 1.5 + abs(look)
            for side in [-1.0, 1.0] {
                if side * look < -0.64 { continue }
                let eyeX = side * nearEye + look * 0.35
                face.fill(Path(ellipseIn: CGRect(x: eyeX - 0.65, y: -0.65, width: 1.3, height: 1.65)),
                          with: .color(eye.opacity(1 - back)))
            }
            face.fill(Path(ellipseIn: CGRect(x: 4.35 * look - 0.9, y: 0.3, width: 1.8, height: 1.8)),
                      with: .color(skin.opacity(1 - back)))
            if hero {
                var smile = Path()
                smile.move(to: CGPoint(x: -1.8, y: 1.7))
                smile.addQuadCurve(to: CGPoint(x: 1.8, y: 1.7), control: CGPoint(x: 0, y: 4))
                face.stroke(smile, with: .color(eye), lineWidth: 0.9)
            }
        }
    }

    // Keep fabric hems flat and use rounded joints where skin meets skin.
    private func drawLimb(in ctx: inout GraphicsContext, _ start: CGPoint, _ end: CGPoint,
                          _ top: Double, _ bottom: Double, _ color: Color,
                          bulge: Double = 0, hem: Bool = false, flatTop: Bool = false) {
        let dx = end.x - start.x, dy = end.y - start.y
        let length = hypot(dx, dy)
        let nx = length > 0.015 ? dy / length : 1
        let ny = length > 0.015 ? -dx / length : 0
        let a = top * 0.5, b = bottom * 0.5
        func pt(_ u: Double, _ x: Double, _ y: Double = 0) -> CGPoint {
            CGPoint(x: start.x + u * dx + nx * x - ny * y, y: start.y + u * dy + ny * x + nx * y)
        }
        let rim = hem ? min(0.28, length * 0.12) : b * 1.66
        let shoulder = flatTop || (hem && length < 1.8) ? 0.07 : a * 1.64
        let curve = (a + b) * 0.5 + bulge
        var path = Path()
        path.move(to: pt(0, -a))
        path.addQuadCurve(to: pt(0, a), control: pt(0, 0, -shoulder))
        path.addQuadCurve(to: pt(1, b), control: pt(0.37, curve))
        path.addQuadCurve(to: pt(1, -b), control: pt(1, 0, rim))
        path.addQuadCurve(to: pt(0, -a), control: pt(0.37, -curve))
        ctx.fill(path, with: .color(color))
        if scale >= 1.85 && length > 1.45 {
            let side = nx < 0 ? -1.0 : 1.0
            ctx.fill(path, with: .linearGradient(Gradient(colors: [
                .black.opacity(0.16), .white.opacity(0.17), .clear, .black.opacity(0.28)
            ]), startPoint: pt(0.5, -a * side), endPoint: pt(0.5, a * side)))
        }
    }

    private func drawBoot(in ctx: inout GraphicsContext, at point: CGPoint, side: Double,
                          forward: CGPoint, color: Color, flex: Double, follow: Double, edge: Color) {
        var shoe = ctx
        shoe.translateBy(x: point.x, y: point.y)
        // Turn the toe out at rest. Show the stud plate as the heel recovers.
        let dx = forward.x - forward.y * side * 0.25
        let profile = min(1, abs(dx))
        let front = max(0, forward.y)
        let toe = 1.71 + profile * 3.14
        let heel = -1.65
        let plate = max(0, -forward.y) * flex * (1 - follow)
        shoe.scaleBy(x: dx < 0 ? -1 : 1, y: 1)
        shoe.rotate(by: .radians(profile * (flex * 0.93 - follow * 1.69)))
        shoe.scaleBy(x: 1, y: 1.16 + front * 0.19)
        var upper = Path()
        upper.move(to: CGPoint(x: heel, y: 0.62))
        upper.addQuadCurve(to: CGPoint(x: -1.10, y: -1.05), control: CGPoint(x: -1.76, y: -0.65))
        upper.addQuadCurve(to: CGPoint(x: 1.04, y: -1.04), control: CGPoint(x: 0, y: -0.65))
        upper.addCurve(to: CGPoint(x: toe, y: 0.59), control1: CGPoint(x: 1.41, y: -0.21 - 0.84 * front),
                       control2: CGPoint(x: toe + 0.34, y: -0.57))
        upper.addQuadCurve(to: CGPoint(x: heel, y: 0.62), control: CGPoint(x: 0.3, y: 1.23))
        shoe.fill(upper, with: .color(color))
        let sole = Path(roundedRect: CGRect(x: heel, y: 0.54, width: toe - heel, height: 0.52 + plate * 2.22), cornerRadius: 0.48 + plate * 0.69)
        shoe.fill(sole, with: .color(edge))
        guard scale >= 1.85 else { return }
        shoe.fill(upper, with: .linearGradient(Gradient(colors: [.white.opacity(0.35), .clear, .black.opacity(0.26)]),
                                               startPoint: CGPoint(x: -0.7, y: -0.87), endPoint: CGPoint(x: 0.6, y: 0.77)))
        var tape = Path()
        tape.move(to: CGPoint(x: -1.21, y: -0.61))
        tape.addLine(to: CGPoint(x: -0.95, y: 0.55))
        tape.addLine(to: CGPoint(x: 1.12, y: 0.55))
        tape.addLine(to: CGPoint(x: 0.83, y: 0.23))
        tape.addLine(to: CGPoint(x: -0.41, y: 0.14))
        tape.addLine(to: CGPoint(x: -0.61, y: -0.61))
        shoe.fill(tape, with: .color(.black.opacity(0.37 * (1 - front))))
        if front > 0.1 {
            var toeCap = Path()
            toeCap.move(to: CGPoint(x: -1.5, y: 0.32))
            toeCap.addQuadCurve(to: CGPoint(x: toe - 0.13, y: 0.38), control: CGPoint(x: 0.08, y: -0.31))
            shoe.stroke(toeCap, with: .color(edge.opacity(0.37 * front)), lineWidth: 0.19)
        }
        shoe.fill(Path(roundedRect: CGRect(x: -0.84, y: -0.42, width: 1.41, height: 0.31), cornerRadius: 0.14),
                  with: .color(.white.opacity(0.81)))
        for x in [heel + 0.47, toe - 0.96] {
            for y in [0.96, 0.98 + 1.89 * plate] {
                shoe.fill(Path(roundedRect: CGRect(x: x, y: y, width: 0.57, height: 0.40), cornerRadius: 0.14),
                          with: .color(.white.opacity(0.32 + 0.58 * plate)))
            }
        }
    }

    private func drawJersey(in torso: inout GraphicsContext, kit: MatchKitStyle, keeper: Color?,
                            ink: Color, edge: Color, number: Int, front: Double, profile: Double) {
        var shirt = Path()
        shirt.move(to: CGPoint(x: -1.82, y: -11.46))
        shirt.addCurve(to: CGPoint(x: -5.04, y: -8.8), control1: CGPoint(x: -3.64, y: -11.10),
                       control2: CGPoint(x: -5.61, y: -11.00))
        shirt.addQuadCurve(to: CGPoint(x: -4.38, y: -1.03), control: CGPoint(x: -4.22, y: -4.63))
        shirt.addQuadCurve(to: CGPoint(x: -4.52, y: 0.54), control: CGPoint(x: -4.73, y: -0.52))
        shirt.addQuadCurve(to: CGPoint(x: 4.52, y: 0.54), control: CGPoint(x: 0, y: 1.73))
        shirt.addQuadCurve(to: CGPoint(x: 4.38, y: -1.03), control: CGPoint(x: 4.73, y: -0.52))
        shirt.addQuadCurve(to: CGPoint(x: 5.04, y: -8.8), control: CGPoint(x: 4.22, y: -4.63))
        shirt.addCurve(to: CGPoint(x: 1.82, y: -11.46), control1: CGPoint(x: 5.61, y: -11),
                       control2: CGPoint(x: 3.64, y: -11.1))
        shirt.closeSubpath()
        torso.fill(shirt, with: .color(keeper ?? kit.primary))
        var cloth = torso
        cloth.clip(to: shirt)
        if keeper == nil { kit.drawPattern(in: &cloth, rect: CGRect(x: -5.15, y: -11.5, width: 10.3, height: 12.75)) }
        if scale >= 1.85 {
            cloth.fill(shirt, with: .linearGradient(
                Gradient(colors: [edge.opacity(0.27), .white.opacity(0.15), .clear, edge.opacity(0.34)]),
                startPoint: CGPoint(x: -5.1, y: -6.5), endPoint: CGPoint(x: 5.05, y: -5.6)))
            var folds = Path()
            for d in [-1.0, 1.0] {
                let h = d * 0.7
                folds.move(to: CGPoint(x: 4.91 * d, y: -3 + h))
                folds.addQuadCurve(to: CGPoint(x: 1.34 * d, y: -1.1 + h), control: CGPoint(x: 3.0 * d, y: -1.43 + h))
                folds.addLine(to: CGPoint(x: 4.85 * d, y: -2 + h))
                folds.move(to: CGPoint(x: d * 5.3, y: -9.8))
                folds.addLine(to: CGPoint(x: d * 3.7, y: -7))
                folds.addLine(to: CGPoint(x: d * 4.7, y: -5.1))
            }
            cloth.fill(folds, with: .color(edge.opacity(0.21)))
            var hem = Path()
            hem.move(to: CGPoint(x: -4.6, y: -0.17))
            hem.addQuadCurve(to: CGPoint(x: 4.6, y: -0.17), control: CGPoint(x: 0.5, y: 0.83))
            cloth.stroke(hem, with: .color(edge.opacity(0.21)), lineWidth: 0.29)
        }
        torso.stroke(shirt, with: .color(edge.opacity(0.49)), lineWidth: scale >= 1.85 ? 0.21 : 0.56)
        var collar = Path()
        collar.move(to: CGPoint(x: -2.2, y: -11.41))
        collar.addQuadCurve(to: CGPoint(x: 2.2, y: -11.41), control: CGPoint(x: 0, y: -9.65 + 1.71 * front))
        torso.stroke(collar, with: .color(ink.opacity(0.84)), lineWidth: 0.64)
        if front > 0 {
            var crest = Path()
            crest.addLines([CGPoint(x: 1.81, y: -8.39), CGPoint(x: 3.64, y: -8.39),
                            CGPoint(x: 3.47, y: -6.88), CGPoint(x: 2.74, y: -6.41), CGPoint(x: 2.01, y: -6.88)])
            torso.fill(crest, with: .color(ink.opacity(front * 0.87)))
        }
        let size = (number > 9 ? 7.92 : 8.52) - front * 2.41
        torso.translateBy(x: profile * (front * 2.02 - 1.01), y: -5.16 + 1.58 * front)
        torso.scaleBy(x: number > 9 ? 0.79 : 0.93, y: 1)
        torso.draw(Text("\(number)").font(.system(size: size, weight: .black, design: .rounded))
            .foregroundColor(ink), at: .zero)
    }

    // Full facial detail is reserved for a close shot. The field-wide camera
    // uses the same orientation with just a profile and two ink marks.
    private func drawPortrait(in face: inout GraphicsContext, skin: Color, hair: Color,
                              look: Double, back: Double, style: Int, smile: Double) {
        let outline = Self.faceOutline
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
        }
        func curve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: Color, _ weight: Double) {
            var arc = Path()
            arc.move(to: a)
            arc.addQuadCurve(to: c, control: b)
            face.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round))
        }
        for sign in [-1.0, 1.0] {
            let x = sign * 4.5
            face.fill(oval(x, 0.75, 1.0, 1.27), with: .color(skin))
            face.fill(oval(x, 0.82, 0.63, 0.76), with: .color(outline.opacity(0.29)))
        }
        let skull = Path(roundedRect: CGRect(x: -4.73, y: -5, width: 9.46, height: 10.15), cornerRadius: 4.3)
        face.fill(skull, with: .color(skin))
        face.fill(skull, with: .radialGradient(Gradient(colors: [.white.opacity(0.22), .clear, outline.opacity(0.35)]),
                                            center: CGPoint(x: -1.7, y: -1.4), startRadius: 0, endRadius: 7.5))
        face.stroke(skull, with: .color(outline.opacity(0.40)), lineWidth: 0.21)
        if back < 1 {
            let front = (1 - abs(look)) * (1 - back)
            for sign in [-1.0, 1.0] {
                let open = (1 - back) * min(1, max(0, (0.75 + sign * look) * 2))
                guard open > 0 else { continue }
                let x = sign * (1.87 + 0.28 * abs(look)) + look * 0.65
                let y = 0.18 - 0.13 * smile
                let iris = x + 0.2 * look - sign * 0.09
                face.fill(oval(x + sign * 0.54, 1.58, 0.97, 0.47), with: .color(Color.red.opacity(open * 0.14)))
                face.fill(oval(x, y, 1.08, 1.28), with: .color(.white.opacity(open)))
                face.fill(oval(iris, y, 0.83, 1.14), with: .color(outline.opacity(open)))
                face.fill(oval(iris, y - 0.1, 0.62, 0.85), with: .color(.black.opacity(0.73 * open)))
                face.fill(oval(iris - 0.24, y - 0.49, 0.30, 0.32), with: .color(.white.opacity(open)))
                face.fill(oval(iris + 0.31, y + 0.42, 0.13, 0.14), with: .color(.white.opacity(open * 0.75)))
                curve(CGPoint(x: x - 0.85, y: -1.5 + 0.16 * sign), CGPoint(x: x, y: -2.1 - 0.4 * smile),
                      CGPoint(x: x + 0.85, y: -1.52 - 0.16 * sign), hair.opacity(open), 0.37)
            }
            face.fill(oval(look * 4.42, 1.23, 0.76, 0.68), with: .color(skin.opacity(1 - back)))
            let nose = look * 4.1
            curve(CGPoint(x: nose - 0.52, y: 1.47), CGPoint(x: nose, y: 1.96),
                  CGPoint(x: nose + 0.52, y: 1.47), outline.opacity(front * 0.53), 0.21)
            var mouth = face
            mouth.translateBy(x: look * 3.4, y: 2.22)
            mouth.scaleBy(x: 0.43 + front * 0.57, y: 1)
            if smile > 0.08 {
                var lips = Path()
                lips.move(to: CGPoint(x: -2.05, y: 0))
                lips.addQuadCurve(to: CGPoint(x: 2.05, y: 0), control: CGPoint(x: 0, y: 0.39))
                lips.addCurve(to: CGPoint(x: -2.05, y: 0), control1: CGPoint(x: 1.64, y: 2.44),
                              control2: CGPoint(x: -1.64, y: 2.44))
                mouth.scaleBy(x: 1, y: smile)
                mouth.fill(lips, with: .color(outline))
                mouth.clip(to: lips)
                mouth.fill(oval(0, 1.85, 1.41, 0.7), with: .color(Color(hex: "#F87777")))
                mouth.fill(oval(0, -0.21, 2.54, 0.97), with: .color(.white))
            } else {
                curve(CGPoint(x: 2.9 * look - 0.96, y: 2.51), CGPoint(x: 2.9 * look, y: 2.98),
                      CGPoint(x: 2.9 * look + 0.96, y: 2.43), outline.opacity(0.83 * (1 - back)), 0.29)
            }
        }
        // A taper at the temples and a raised forelock read consistently from
        // both sides. The fringe moves down over the face as the head turns.
        let left = 0.35 + look * 2.7 + back * 2.87
        let right = 0.35 - look * 2.7 + back * 2.87
        let crest = style == 0 ? -7.6 : -6.7
        var cut = Path()
        cut.move(to: CGPoint(x: -4.75, y: left))
        cut.addCurve(to: CGPoint(x: 0, y: -5.7), control1: CGPoint(x: -6, y: -4.1),
                     control2: CGPoint(x: -3.4, y: -6.3))
        cut.addQuadCurve(to: CGPoint(x: 3.5, y: crest + 0.6), control: CGPoint(x: 2.7, y: -5.6))
        cut.addQuadCurve(to: CGPoint(x: 3.3, y: -5.2), control: CGPoint(x: 3.8, y: -6))
        cut.addCurve(to: CGPoint(x: 4.75, y: right), control1: CGPoint(x: 5, y: -5),
                     control2: CGPoint(x: 5.35, y: -1.9))
        cut.addCurve(to: CGPoint(x: -4.75, y: left), control1: CGPoint(x: 3.75, y: -4.9 + back * 10.4),
                     control2: CGPoint(x: -3.24, y: -3.32 + back * 9.7))
        face.fill(cut, with: .color(hair))
        face.fill(cut, with: .linearGradient(Gradient(colors: [outline.opacity(0.4), .white.opacity(0.14), .clear, .black.opacity(0.43)]),
                                          startPoint: CGPoint(x: -3, y: -7), endPoint: CGPoint(x: 2, y: 0)))
        face.stroke(cut, with: .color(outline.opacity(0.46)), lineWidth: 0.19)
        if style == 1 {
            for i in 0..<5 {
                let x = Double(i - 2) * 1.75
                face.fill(oval(x, -5.43 + x * x * 0.11, 1.5, 1.32), with: .color(hair))
            }
        }
        curve(CGPoint(x: -3.9, y: -3.47), CGPoint(x: -2.6, y: -5.61),
              CGPoint(x: -0.3, y: -5.1), .white.opacity(0.24), 0.38)
    }

    private static let skinColors = ["#E8B58C", "#B97850", "#815238", "#F2CCA7"].map { Color(hex: $0) }
    private static let homeKeeper = Color(hex: "#F64470")
    private static let awayKeeper = Color(hex: "#8945D8")
    private static let playerEdge = Color(hex: "#102338")
    private static let eyeColor = Color(hex: "#241C22")
    private static let faceOutline = Color(hex: "#2D1922")
    private static let hairColors = ["#35241F", "#182133", "#4D2A21", "#201E24", "#825135"].map { Color(hex: $0) }
    private static let boots = ["#152336", "#FF7349", "#19283B", "#152336", "#FFF4D5"].map { Color(hex: $0) }

    func drawBall(in context: inout GraphicsContext, frame: MatchPresentationFrame) {
        var ctx = context
        ctx.opacity = frame.ballOpacity
        if frame.trail.count > 1 {
            for index in 1..<frame.trail.count {
                var segment = Path()
                let from = point(frame.trail[index - 1])
                let to = point(frame.trail[index])
                segment.move(to: CGPoint(x: from.x, y: from.y - frame.trailHeights[index - 1] * 28 * scale - 2 * scale))
                segment.addLine(to: CGPoint(x: to.x, y: to.y - frame.trailHeights[index] * 28 * scale - 2 * scale))
                ctx.stroke(segment, with: .color((frame.beat.action.isShot ? Color(hex: "#FFC93C") : .white)
                    .opacity(Double(index) / Double(frame.trail.count) * 0.48)),
                    style: StrokeStyle(lineWidth: 2 + CGFloat(index) * 0.3, lineCap: .round))
            }
        }
        let ground = point(frame.ball)
        let height = frame.ballHeight * 28 * scale
        let shadowWidth = scale * (13 + frame.ballHeight * 4)
        ctx.fill(Path(ellipseIn: CGRect(x: ground.x - shadowWidth / 2 + height * 0.18, y: ground.y - scale,
                                        width: shadowWidth, height: 6 * scale)),
                 with: .color(.black.opacity(0.40 - frame.ballHeight * 0.21)))
        ctx.translateBy(x: ground.x, y: ground.y - height - 2 * scale)
        ctx.scaleBy(x: scale, y: scale)
        Self.drawSphere(in: &ctx, rotation: frame.ballRotation)
    }

    static func drawSphere(in ctx: inout GraphicsContext, rotation: Double) {
        let ball = Path(ellipseIn: CGRect(x: -6.3, y: -6.3, width: 12.6, height: 12.6))
        let ink = Color(hex: "#102536")
        ctx.stroke(ball, with: .color(Color(hex: "#FFEF8A").opacity(0.96)), lineWidth: 4)
        ctx.fill(ball, with: .color(.white))
        ctx.stroke(ball, with: .color(ink), lineWidth: 1.5)
        var panels = ctx
        panels.rotate(by: .radians(rotation))
        panels.fill(Self.ballPanels, with: .color(ink))
        ctx.fill(ball, with: .linearGradient(Gradient(colors: [.white.opacity(0.32), .clear, ink.opacity(0.21)]),
                                           startPoint: CGPoint(x: -3, y: -5), endPoint: CGPoint(x: 3, y: 6)))
    }

    // The sphere turns, but the light source stays fixed. A custom path keeps the
    // panels legible in either appearance without resolving an SF Symbol per frame.
    fileprivate static let ballPanels: Path = {
        var path = Path()
        for i in 0..<5 {
            let a = Double(i) * 2 * .pi / 5 - .pi / 2
            let point = CGPoint(x: 2.25 * cos(a), y: 2.25 * sin(a))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        for i in 0..<5 {
            let a = Double(i) * 2 * .pi / 5 - .pi / 2
            path.move(to: CGPoint(x: 3.8 * cos(a), y: 3.8 * sin(a)))
            path.addLine(to: CGPoint(x: 5.9 * cos(a - 0.36), y: 5.9 * sin(a - 0.36)))
            path.addLine(to: CGPoint(x: 6.1 * cos(a), y: 6.1 * sin(a)))
            path.addLine(to: CGPoint(x: 5.9 * cos(a + 0.36), y: 5.9 * sin(a + 0.36)))
            path.closeSubpath()
        }
        return path
    }()

    func drawCelebration(in context: inout GraphicsContext, moment: MatchGoalMoment, color: Color) {
        guard moment.age < 1.9 else { return }
        let origin = CGPoint(x: moment.side == .home ? field.maxX : field.minX, y: field.midY)
        for index in 0..<32 {
            let angle = Double(index) * 2.399
            let speed = 35 + Double(index % 7) * 13
            let t = moment.age
            var ctx = context
            ctx.opacity = max(0, 1 - t / 1.9)
            ctx.translateBy(x: origin.x + cos(angle) * speed * t,
                            y: origin.y + sin(angle) * speed * t + 24 * t * t)
            ctx.rotate(by: .radians(angle + t * 5))
            let colors = [color, .white, Color(hex: "#FFC93C")]
            ctx.fill(Path(CGRect(x: -3, y: -2, width: 6, height: 4)), with: .color(colors[index % 3]))
        }
    }
}

/// Pinhole camera in pitch coordinates. Each player, the ball and the net
/// are projected independently, including elevation, before depth sorting.
private struct MatchBroadcast {
    let frame: MatchPresentationFrame
    let beats: [MatchBeat]
    let time: Double
    let duration: Double
    let moment: MatchGoalMoment?
    let home: MatchKitStyle
    let away: MatchKitStyle

    struct Camera {
        var focus: Double
        var base: Double
        var lens: Double
        var distance: Double
        var pitch: Double
        var end: Double
        var pan: Double
        func world(_ p: PitchPoint) -> (Double,Double) {
            if end != 0 {
                let depth = (end > 0 ? 1 - p.x : p.x) * 100
                return ((p.y - 0.5) * 53 * end + depth * pan, depth)
            }
            return ((p.x - 0.5) * 105, (p.y - 0.5) * 68)
        }
        func scale(_ y: Double) -> Double { lens / max(0.12, 1 - y / distance) }
        func project(_ x: Double, _ y: Double, _ z: Double = 0) -> CGPoint {
            let k = scale(y)
            return CGPoint(x: 540 + (x - focus) * k, y: base + (y * pitch - z) * k)
        }
        func point(_ p: PitchPoint, _ z: Double = 0) -> CGPoint {
            let (x,y) = world(p)
            return project(x,y,z)
        }
    }

    private func camera() -> Camera {
        let b: MatchBeat
        if let m = moment, m.age < 0.53, let last = beats.last(where: {
            $0.action.shotOutcome == .goal && $0.startProgress * duration <= time
        }) { b = last } else { b = frame.beat }
        let setup: Bool
        if case .setPieceSetup = b.action { setup = true } else { setup = false }
        if let kind = b.setPiece, (setup && frame.localProgress > 0.62 || b.action.isShot),
           let taker = b.action.primaryPlayer {
            let pen = kind == .penalty
            let side = taker.side.attackDirection
            let spot = b.ballStart
            let yaw = pen ? 0.082 * side : -(spot.y - 0.5) * 1.55 * side
            let advance = setup ? MatchMotionTimeline.smooth((frame.localProgress - 0.62) / 0.38) : 1
            let flight = setup ? 0 : moment != nil ? 1 : MatchMotionTimeline.smooth((frame.localProgress - 0.24) / 0.65)
            let lens = (pen ? 53.0 : 29.0) * (0.94 + advance * 0.06 + flight * 0.14)
            // On an off-target penalty the ball can pass beyond the
            // close lens. Pan with the shot as it leaves the taker's foot.
            let follow = b.action.shotOutcome == .wide && pen ? (b.ballEnd.y - 0.5) * 17 * flight : 0
            return Camera(focus: ((pen ? -0.35 : 0.2) + follow) * side, base: pen ? 260 : 224, lens: lens,
                          distance: pen ? 27 : 62, pitch: pen ? 0.148 : 0.142, end: side, pan: yaw)
        }
        // A shutter longer than a pass filters the ball without delaying input.
        var x = 0.0, y = 0.0, weight = 0.0
        let anchor = min(time, time - (moment?.age ?? 0))
        let index = b.id
        for i in max(0,index-7)...min(beats.count-1,index+5) {
            let beat = beats[i]
            let from = beat.startProgress * duration, to = beat.endProgress * duration
            if from > anchor + 2.6 || to < anchor - 2.6 { continue }
            for step in 0..<5 {
                let f = (Double(step) + 0.5) / 5
                let t = from + (to - from) * f
                let w = (to - from) * exp(-pow((t - anchor - 0.14) / 1.18, 2))
                let point = beat.ballStart.interpolated(to: beat.ballEnd, progress: f)
                x += point.x * w
                y += point.y * w
                weight += w
            }
        }
        let cx = weight > 0 ? x / weight : frame.ball.x
        let cy = weight > 0 ? y / weight : frame.ball.y
        var target = 27.0 * tanh((cx - 0.5) * 4.4)
        // Lead the shot to include the full runoff strip, even at the near
        // post. Hold this composition until the cut to the keeper's boot.
        for i in max(0, index - 1)...min(beats.count - 1, index + 3) {
            let shot = beats[i]
            guard shot.action.shotOutcome == .wide, let shooter = shot.action.primaryPlayer else { continue }
            let hit = (shot.startProgress + (shot.endProgress - shot.startProgress)
                       * MatchPresentation.shotImpactProgress) * duration
            if i < index && !frame.isWide { continue }
            let lead = MatchMotionTimeline.smooth((time - hit + 1.20) / 1.05)
            target += (31.5 * shooter.side.attackDirection - target) * lead
        }
        var lens = 13.8 + 1.7 * abs(cx - 0.5)
        if case .restart(_, _, .goalKick) = b.action, !frame.isWide {
            let pullback = MatchMotionTimeline.smooth((frame.localProgress - 0.58) / 0.42)
            lens += 3.8 * (1 - pullback)
        }
        return Camera(focus: target, base: 309 - 178 * (cy - 0.5), lens: lens,
                      distance: 157, pitch: 0.57, end: 0, pan: 0)
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        ctx.scaleBy(x: size.width / 1080, y: size.height / 640)
        let cam = camera()
        if let m = moment, m.age > 0.46, m.age < 2.22,
           frame.beat.action.isShot || frame.beat.action.isRestart {
            celebration(&ctx, m)
            return
        }
        let behind = cam.end != 0
        let horizon = behind ? cam.base : cam.project(0,-34).y
        stands(&ctx, bottom: horizon, close: behind, side: cam.end)
        grass(&ctx, cam)
        for sign in [-1.0, 1.0] where !behind || sign == cam.end {
            net(&ctx, cam, sign)
        }
        var order = [(MatchPlayerRef,PitchPoint,Double)]()
        for side in [MatchSide.home,.away] {
            let positions = side == .home ? frame.homePositions : frame.awayPositions
            for i in 0..<11 {
                let ref = MatchPlayerRef(side: side, index: i)
                let p = positions[i]
                let depth = cam.world(p).1
                if behind && depth > cam.distance * 0.68 { continue }
                if behind && ref != frame.beat.action.primaryPlayer && depth > (frame.beat.setPiece == .penalty ? 17 : 31) { continue }
                order.append((ref,p,depth))
            }
        }
        order.sort { $0.2 < $1.2 }
        // Once released, the ball travels away from the camera, behind the
        // taker's leg. Keep it in front of the distant keeper and wall.
        let taker = frame.beat.action.primaryPlayer
        let contact = MatchMotionTimeline.contact(frame.beat.action)
        // Approach from the open side of a free kick. Keep the same foot
        // through setup, contact and follow-through so the taker never
        // obscures the rising ball in this camera.
        let leg: Double
        if behind && frame.beat.setPiece == .freeKick {
            leg = frame.beat.ballStart.y < 0.5 ? -cam.end : cam.end
        } else { leg = cam.end }
        let strike = contact.map { _ in KickPose(beat: frame.beat, time: time, duration: duration, end: leg) }
        let drawBehindTaker = behind && strike != nil
        if drawBehindTaker, let i = order.firstIndex(where: { $0.0 == taker }) {
            order.append(order.remove(at: i))
        }
        var paintedBall = false
        for (ref,p,depth) in order {
            var pt = cam.point(p)
            var look: Double?
            let k = cam.scale(behind && ref == taker ? cam.world(frame.beat.ballStart).1 + 1 : depth)
            let scale = behind ? (ref.index == 0 ? cam.lens * 0.061 : k * 0.053) : k * 0.092
            if behind {
                let shooter = frame.beat.action.primaryPlayer
                let pen = frame.beat.setPiece == .penalty
                if ref == shooter && frame.beat.setPiece != nil {
                    look = -.pi / 2 + leg * 0.23
                    let run = frame.beat.action.isShot ? MatchMotionTimeline.smooth(frame.localProgress / 0.26) : 0
                    let foot = cam.point(frame.beat.ballStart)
                    let radius = ballRadius(cam, at: frame.beat.ballStart)
                    let step = KickPose.stance(heading: -.pi / 2 + leg * 0.23,
                                              leg: leg, radius: radius / scale, behind: true)
                    let recover = MatchMotionTimeline.smooth(((strike?.age ?? 0) - 0.07) / 0.37)
                    pt.x = foot.x - leg * ((pen ? 109.0 : 83.0) * (1 - run) - 8 * recover) - step.x * scale
                    pt.y = foot.y + (pen ? 142 : 100) * (1 - run) - step.y * scale - 14 * recover
                } else if ref.index == 0 {
                    look = .pi / 2
                    let side = frame.beat.ballEnd.y - 0.5
                    let shot = frame.beat.action.isShot
                    let flight = shot ? MatchMotionTimeline.smooth((frame.localProgress - 0.33) / 0.46) : 0
                    let reach = MatchMotionTimeline.smooth((frame.localProgress-0.66)/0.12)
                    let dest = cam.point(frame.beat.ballEnd.interpolated(to:frame.ball,progress:reach))
                    let save = frame.beat.action.shotOutcome == .saved
                    let wrongFoot = (side >= 0 ? -1.0 : 1.0) * cam.end
                    let offset = save ? dest.x - 540 : (abs(side) < 0.02 ? wrongFoot*96 : (dest.x-540)*0.45)
                    pt.x = 540 + offset * flight + 7 * sin(time*4) * (1-flight)
                    pt.y = cam.base + 8 + (save ? dest.y - cam.base - 8 : 8) * flight
                } else if !pen && (1...3).contains(ref.index) && ref.side != shooter?.side {
                    let screen = cam.point(.init(x:frame.beat.ballStart.x + 0.105*cam.end,
                                                y:0.5 + (frame.beat.ballStart.y-0.5)*0.65))
                    pt.x = screen.x + Double(ref.index-2) * 41
                    pt.y = screen.y
                    look = .pi / 2
                }
            }
            // A nearby defender's head can mask the entire touch from
            // the sideline. Leave a little projected space in the foreground
            // throughout the wind-up. The smooth falloff avoids a late pop.
            if !behind, ref != taker, ref.index != 0, let strike, let anchor = frame.strikeAnchor {
                let hit = cam.point(anchor)
                let dx = abs(hit.x - pt.x)
                let dy = pt.y - hit.y
                let opening = MatchMotionTimeline.smooth((time - frame.beat.startProgress * duration) / 0.25)
                    * MatchMotionTimeline.smooth((frame.beat.endProgress * duration - time) / 0.25)
                let amount = MatchMotionTimeline.smooth((55 - dx) / 45)
                    * MatchMotionTimeline.smooth(dy / 27)
                    * MatchMotionTimeline.smooth((70 - dy) / 30)
                pt.y += 17 * amount * opening * (1 - MatchMotionTimeline.smooth((strike.age - 0.12) / 0.35))
            }
            if pt.x < -120 || pt.x > 1200 || pt.y > 890 || pt.y < -30 { continue }
            if ref == taker, let strike {
                if drawBehindTaker {
                    ball(&ctx,cam)
                    paintedBall = true
                } else if strike.weight > 0, let anchor = frame.strikeAnchor {
                    let hit = cam.point(anchor)
                    let step = KickPose.stance(heading: strike.heading, leg: strike.leg,
                                              radius: ballRadius(cam, at: anchor) / scale, behind: false)
                    pt.x += (hit.x - step.x * scale - pt.x) * strike.weight
                    pt.y += (hit.y - step.y * scale - pt.y) * strike.weight
                }
            }
            let rect = CGRect(x:pt.x - p.x * k * 105,y:pt.y - p.y * k * 68,width:k * 105,height:k * 68)
            var painter = MatchPitchPainter(field:rect,scale:scale)
            painter.angleOffset = -cam.end * .pi / 2
            painter.forcedLook = look
            painter.strike = ref == taker ? strike : nil
            painter.isEndView = behind
            painter.broadcast = true
            painter.drawPlayer(in:&ctx,player:ref,point:p,frame:frame,kit:ref.side == .home ? home : away,
                               time:time,duration:duration,beats:beats,moment:moment,reduceMotion:false)
        }
        if !paintedBall { ball(&ctx,cam) }
    }

    private func stands(_ ctx: inout GraphicsContext, bottom: Double, close: Bool, side: Double) {
        let navy = Color(hex:"#0B1B32")
        let edge = max(0,bottom)
        ctx.fill(Path(CGRect(x:0,y:0,width:1080,height:640)),with:.color(Color(hex:"#146042")))
        guard edge > 0 else {return}
        ctx.fill(Path(CGRect(x:0,y:0,width:1080,height:edge)),with:.linearGradient(
            Gradient(colors:[navy,Color(hex:"#394769"),navy]),startPoint:.zero,endPoint:CGPoint(x:0,y:edge)))
        let gap = close ? 12 : 8
        var crowd = [Path](repeating: Path(), count: 6)
        let t = time
        for row in 0..<min(20,Int(edge/Double(gap))) {
            for col in 0..<(1080/gap + 1) {
                let h = (row * 367 + col * 127 + row * col * 33) % 137
                let x = Double(col * gap) + Double(row%2) * 4 + Double(h%7) - 3
                let wave = sin(x * 0.012 - t * 4)
                let y = edge - (close ? 50 : 30) - Double(row * gap) - (wave + 1) * (moment == nil ? 1.2 : 5)
                if y < -8 || h < 16 {continue}
                let idx = (x > 540 ? 3 : 0) + h%3
                crowd[idx].addEllipse(in:CGRect(x:x,y:y + Double(h%5),width:Double(gap)*0.67,height:Double(gap)*0.86))
            }
        }
        let inks = [home.primary,home.secondary,Color.white,away.primary,away.secondary,Color.white]
        for i in 0..<6 {ctx.fill(crowd[i],with:.color(inks[i].opacity(i%3 == 2 ? 0.34 : 0.7)))}
        for n in 0..<3 {
            let y = edge - Double(n) * 108 - (close ? 38 : 22)
            ctx.fill(Path(CGRect(x:0,y:y,width:1080,height:n == 0 ? 40 : 14)),with:.color(navy))
            ctx.fill(Path(CGRect(x:0,y:y,width:1080,height:2)),with:.color(.white.opacity(0.55)))
            if n == 0 {
                for i in 0..<6 {
                    let x = Double(i)*190 + 60
                    ctx.draw(Text(i%2 == 0 ? "★  COPA BASTI  ★" : "⚽  FÚTBOL  ⚽").font(.system(size:close ? 15 : 10,weight:.black,design:.rounded)).foregroundColor(i%2 == 0 ? .white : .yellow),at:CGPoint(x:x,y:y+(close ? 18:11)))
                }
            }
        }
        if close {
            for x in [100.0,940.0] {
                let pt = CGPoint(x:x,y:12)
                ctx.fill(Path(ellipseIn:CGRect(x:x-180,y:-160,width:360,height:350)),with:.radialGradient(Gradient(colors:[.white.opacity(0.65),.clear]),center:pt,startRadius:0,endRadius:170))
                for i in 0..<9 {ctx.fill(Path(CGRect(x:x-66+Double(i)*17,y:9,width:13,height:9)),with:.color(.white))}
            }
        }
    }

    private func grass(_ ctx: inout GraphicsContext, _ cam: Camera) {
        func tile(_ x0: Double,_ x1: Double,_ y0: Double,_ y1: Double) -> Path {
            Path { p in
                p.addLines([cam.point(.init(x:x0,y:y0)),cam.point(.init(x:x0,y:y1)),
                            cam.point(.init(x:x1,y:y1)),cam.point(.init(x:x1,y:y0))])
                p.closeSubpath()
            }
        }
        let behind = cam.end != 0
        let pitch = tile(0,1,0,1)
        ctx.fill(pitch,with:.linearGradient(Gradient(colors:[Color(hex:"#257849"),Color(hex:"#459F4C"),Color(hex:"#1A713D")]),startPoint:.zero,endPoint:CGPoint(x:20,y:690)))
        for i in stride(from:0,to:16,by:2) {
            ctx.fill(tile(Double(i)/16,Double(i+1)/16,0,1),with:.color(.white.opacity(0.068)))
        }
        var lines = pitch
        lines.addPath(tile(0,0.5,0,1))
        for s in [0.0,1.0] {
            let d = 1-2*s
            lines.addPath(tile(s,s+d*0.16,0.21,0.79))
            lines.addPath(tile(s,s+d*0.055,0.365,0.635))
            let spot = cam.point(PitchPoint(x:s+d*0.11,y:0.5))
            ctx.fill(Path(ellipseIn:CGRect(x:spot.x-4,y:spot.y-2,width:8,height:4)),with:.color(.white))
            for step in 0...28 {
                let angle = (Double(step)/28-0.5)*1.88
                let point = cam.point(PitchPoint(x:s+d*(0.11+0.085*cos(angle)),y:0.5+0.13*sin(angle)))
                if step == 0 {lines.move(to:point)} else {lines.addLine(to:point)}
            }
        }
        for i in 0...64 {
            let a=Double(i)*Double.pi/32
            let pt = cam.point(.init(x:0.5+0.087*cos(a),y:0.5+0.134*sin(a)))
            if i == 0 {lines.move(to:pt)} else {lines.addLine(to:pt)}
        }
        ctx.stroke(lines,with:.color(.white.opacity(0.84)),lineWidth:behind ? 3.0 : 1.9)
        ctx.fill(pitch,with:.radialGradient(Gradient(colors:[.clear,.black.opacity(0.14)]),center:CGPoint(x:540,y:270),startRadius:230,endRadius:660))
    }

    private func net(_ ctx: inout GraphicsContext, _ cam: Camera,_ sign: Double) {
        let side = sign > 0 ? 1.0 : 0
        let close = cam.end != 0
        let age = moment?.age ?? 10
        let pulse = age < 0.5 ? sin(age * .pi * 2) * exp(-age*3) : 0
        func knot(_ u:Double,_ depth:Double,_ v:Double) -> CGPoint {
            let height = (close ? 3.25 : 4.25) * v
            let bend = (2.4 + pulse * (1-u*u) * 2) * depth
            let p = PitchPoint(x:side+sign*bend/105,y:0.5+0.092*u)
            if close {
                let (x,y) = cam.world(p)
                return cam.project(x+depth*0.8, y, height+depth*0.32)
            }
            return cam.point(p,height)
        }
        let a = knot(-1,0,0), b = knot(1,0,0)
        guard max(a.x,b.x) > -100 && min(a.x,b.x) < 1180 else {return}
        var back = Path()
        back.addLines([knot(-1,1,0),knot(-1,1,1),knot(1,1,1),knot(1,1,0)])
        back.closeSubpath()
        ctx.fill(back,with:.color(Color(hex:"#102039").opacity(0.73)))
        var mesh = Path(), posts = Path()
        for i in 0...24 {
            let u = Double(i)/12-1
            mesh.addLines([knot(u,1,0),knot(u,1,1),knot(u,0,1)])
        }
        for row in 0...9 {
            let v = Double(row)/9
            mesh.addLines([knot(-1,0,v),knot(-1,1,v),knot(1,1,v),knot(1,0,v)])
        }
        ctx.stroke(mesh,with:.color(.white.opacity(0.47)),lineWidth:close ? 1.4 : 0.8)
        posts.addLines([a,knot(-1,0,1),knot(1,0,1),b])
        ctx.stroke(posts,with:.color(.black.opacity(0.17)),lineWidth:close ? 13 : 6)
        ctx.stroke(posts,with:.color(.white),lineWidth:close ? 9 : 4)
    }

    private func ballRadius(_ cam: Camera, at spot: PitchPoint) -> Double {
        let k = cam.scale(cam.world(spot).1)
        return min(18, max(6.25, k * (cam.end == 0 ? 0.45 : 0.205)))
    }

    private func ball(_ ctx: inout GraphicsContext,_ cam: Camera) {
        let ground = cam.point(frame.ball)
        let r = ballRadius(cam, at: frame.ball)
        // Keep high crosses clear of the enlarged player silhouettes.
        let heightScale: Double
        if case .cross = frame.beat.action { heightScale = 5.6 } else { heightScale = 3.8 }
        let z = frame.ballHeight * heightScale
        let aim = cam.point(frame.ball,z)
        var g = ctx
        g.opacity = frame.ballOpacity
        g.fill(Path(ellipseIn:CGRect(x:ground.x-r,y:ground.y-2,width:r*2.4,height:r*0.73)),with:.color(.black.opacity(0.28)))
        var last: CGPoint?
        for (i,p) in frame.trail.enumerated() {
            let v = cam.point(p,frame.trailHeights[i] * heightScale)
            let to = CGPoint(x:v.x,y:v.y-r*0.94)
            if let from = last {
                var stroke = Path()
                stroke.addLines([from,to])
                g.stroke(stroke,with:.color(.white.opacity(0.28*Double(i)/Double(frame.trail.count))),lineWidth:r*0.56)
            }
            last=to
        }
        g.translateBy(x:aim.x,y:aim.y-r*0.94)
        g.scaleBy(x:r/6.3,y:r/6.3)
        let disk = Path(ellipseIn:CGRect(x:-6.3,y:-6.3,width:12.6,height:12.6))
        g.stroke(disk,with:.color(.black.opacity(0.45)),lineWidth:2)
        g.fill(disk,with:.color(.white))
        var rot = g
        rot.rotate(by:.radians(frame.ballRotation))
        rot.fill(MatchPitchPainter.ballPanels,with:.color(Color(hex:"#112338")))
        g.fill(disk,with:.linearGradient(Gradient(colors:[.clear,.black.opacity(0.32)]),startPoint:.zero,endPoint:CGPoint(x:4,y:5)))
    }

    private func celebration(_ ctx: inout GraphicsContext,_ m: MatchGoalMoment) {
        let age = m.age-0.46
        let color = m.side == .home ? home : away
        stands(&ctx,bottom:338,close:true,side:0)
        ctx.fill(Path(CGRect(x:0,y:338,width:1080,height:310)),with:.linearGradient(Gradient(colors:[Color(hex:"#4AA44F"),Color(hex:"#196E41")]),startPoint:CGPoint(x:0,y:338),endPoint:CGPoint(x:0,y:640)))
        var stripe = Path()
        stripe.addLines([CGPoint(x:0,y:400),CGPoint(x:1080,y:514)])
        ctx.stroke(stripe,with:.color(.white.opacity(0.88)),lineWidth:8)
        let f = MatchMotionTimeline.smooth(age/1.6)
        for i in 0..<(m.supported ? 90 : 50) {
            let t = age + Double(i%11)*0.1
            let x = Double(i*137%1120)+30*sin(t*5+Double(i))
            let y = (t*Double(190+i%94)).truncatingRemainder(dividingBy:660)
            var paper = ctx
            paper.translateBy(x:x,y:y)
            paper.rotate(by:.radians(t*6+Double(i)))
            paper.fill(Path(CGRect(x:0,y:0,width:7,height:12)),with:.color([color.primary,color.secondary,.yellow,.white][i%4]))
        }
        for i in [-1,1,0] {
            let index = (m.scorer.index - 1 + 10 + i) % 10
            let ref = i == 0 ? m.scorer : MatchPlayerRef(side:m.side,index:index+1)
            let p = (m.side == .home ? frame.homePositions : frame.awayPositions)[ref.index]
            let x = 540 + Double(i)*(330-145*f) + 18*sin(age*3)
            let y = (i == 0 ? 515.0 : 455.0) + 40*f
            var painter = MatchPitchPainter(field:CGRect(x:x-p.x,y:y-p.y,width:1,height:1),scale:(i == 0 ? 7.2 : 5.1)+f*1.45)
            painter.heroTime = age + Double(i) * 0.13
            painter.broadcast = true
            painter.drawPlayer(in:&ctx,player:ref,point:p,frame:frame,kit:color,time:time,duration:duration,beats:beats,moment:m,reduceMotion:false)
        }

    }
}


struct MatchNameTag: View {
    let player: MatchFootballer
    let team: Team
    var body: some View {
        HStack(spacing: 9) {
            CrestView(crest: team.crest, size: 28).padding(3).background(.white, in: Circle())
            Text(String(player.number)).foregroundColor(Color(hex: "#FFD451"))
            Text(player.name).foregroundColor(.white)
        }
        .font(.system(size: 21, weight: .black, design: .rounded))
        .lineLimit(1).minimumScaleFactor(0.65)
        .padding(.leading, 6).padding(.trailing, 17).padding(.vertical, 6)
        .background(Color(hex: "#0C2033").opacity(0.94), in: Capsule())
    }
}
