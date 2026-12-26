import SwiftUI

enum ShirtMode {
    case color, gray, partial
}

struct ShirtView: View {
    let team: Team
    let kit: String
    let size: CGFloat
    let mode: ShirtMode
    var revealPct: Double = 0
    var matchNumber: Int?

    private var kitData: Kit {
        kit == "away" ? team.away : team.home
    }

    private var aspectRatio: CGFloat { 280.0 / 240.0 }

    var body: some View {
        let height = size * aspectRatio
        ZStack {
            if matchNumber == nil, let assetName = kitData.assetName, UIImage(named: assetName) != nil {
                if mode == .gray {
                    assetShirt(assetName)
                        .saturation(0)
                        .opacity(0.45)
                } else if mode == .partial {
                    assetShirt(assetName).saturation(0).opacity(0.45)
                    assetShirt(assetName)
                        .mask(partialMask)
                } else {
                    assetShirt(assetName)
                }
            } else {
                // Base layer
                if mode == .gray {
                    grayShirt
                } else if mode == .partial {
                    grayShirt
                    PatternFill(pattern: kitData.pattern, colors: kitData.colors, size: size)
                        .clipShape(ShirtShape())
                        .mask(partialMask)
                } else {
                    PatternFill(pattern: kitData.pattern, colors: kitData.colors, size: size)
                        .clipShape(ShirtShape())
                }

                // Costuras laterales (sutiles)
                if mode != .gray {
                    SideSeams(size: size, height: height)
                }

                // Dobladillo
                BottomHem(size: size, height: height, mode: mode, kitData: kitData, kit: kit)

                // Puños de manga
                SleeveCuffs(size: size, height: height, mode: mode, kitData: kitData, kit: kit)

                // Crest (solo en color mode, o partial si > 50%)
                if mode == .color || (mode == .partial && revealPct > 0.5) {
                    CrestView(crest: team.crest, size: size * 0.18)
                        .position(x: size * 0.625, y: height * 0.38)
                        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
                        .opacity(mode == .partial ? min(1, (revealPct - 0.5) / 0.3) : 1)
                }

                // Cuello con ribete
                if mode == .color || (mode == .partial && revealPct > 0.3) {
                    CollarDetail(size: size, height: height, kitData: kitData, kit: kit, mode: mode)
                        .opacity(mode == .partial ? min(1, revealPct / 0.3) : 1)
                }

                if let matchNumber {
                    Text(String(matchNumber))
                        .font(.system(size: size * 0.32, weight: .black).width(.compressed))
                        .foregroundStyle(MatchKitStyle(kit: kitData).ink)
                        .shadow(color: .white.opacity(0.32), radius: 1, y: 1)
                        .position(x: size * 0.5, y: height * 0.59)
                    ShirtShape()
                        .fill(LinearGradient(stops: [
                            .init(color: .black.opacity(0.24), location: 0.16),
                            .init(color: .white.opacity(0.09), location: 0.28),
                            .init(color: .clear, location: 0.46),
                            .init(color: .black.opacity(0.12), location: 0.65),
                            .init(color: .white.opacity(0.12), location: 0.72),
                            .init(color: .black.opacity(0.30), location: 0.86)
                        ], startPoint: .leading, endPoint: .trailing))
                }

                // Outline principal
                ShirtShape()
                    .stroke(mode == .gray ? Color.black.opacity(0.12) : Color.black.opacity(0.15), lineWidth: 1.2)
                    .frame(width: size, height: height)

                // Sombra sutil para profundidad
                if mode != .gray {
                    ShirtShape()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.2), Color.clear, Color.black.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: size, height: height)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: size, height: height)
    }

    /// Keep photos and drawn kits on the same album paper, including
    /// the original printed caption on older catalog images.
    func collectible() -> some View {
        let paper = RoundedRectangle(cornerRadius: min(30, size * 0.105), style: .continuous)
        return self
            .scaleEffect(0.90)
            .background(.white, in: paper)
            .clipShape(paper)
            .overlay(paper.strokeBorder(.black.opacity(0.09), lineWidth: 1))
    }

    private func assetShirt(_ assetName: String) -> some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size * aspectRatio)
            .clipped()
    }

    private var grayShirt: some View {
        ShirtShape()
            .fill(Color(hex: "#D9D5CE"))
            .frame(width: size, height: size * aspectRatio)
    }

    private var partialMask: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                RevealBlobs(pct: revealPct, w: w, h: h)
                    .fill(Color.white)
            }
        }
    }
}

// MARK: - Shirt Shape

struct ShirtShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scaleX = rect.width / 240
        let scaleY = rect.height / 280
        var transform = CGAffineTransform(scaleX: scaleX, y: scaleY)
        transform = transform.translatedBy(x: rect.minX / scaleX, y: rect.minY / scaleY)
        return ShirtPath.master.applying(transform)
    }
}

// MARK: - Collar Detail

struct CollarDetail: View {
    let size: CGFloat
    let height: CGFloat
    let kitData: Kit
    let kit: String
    let mode: ShirtMode

    var body: some View {
        ZStack {
            // Cuello base
            CollarShape()
                .fill(mode == .gray ? Color(hex: "#C8C3B9") : collarColor)

            // Ribete del cuello
            CollarShape()
                .stroke(
                    mode == .gray ? Color(hex: "#B0ABA0") : ribeteColor,
                    lineWidth: 1.5
                )

            // Interior del cuello (línea más fina)
            InnerCollarShape()
                .stroke(
                    mode == .gray ? Color(hex: "#B0ABA0") : ribeteColor.opacity(0.7),
                    lineWidth: 0.8
                )
        }
        .frame(width: size, height: height)
    }

    private var collarColor: Color {
        Color(hex: kitData.colors[kit == "home" ? min(1, kitData.colors.count - 1) : 0])
    }

    private var ribeteColor: Color {
        if kitData.colors.count > 1 {
            return Color(hex: kitData.colors[kit == "home" ? 0 : min(1, kitData.colors.count - 1)])
        }
        return Color(hex: kitData.colors[0]).opacity(0.7)
    }
}

struct CollarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scaleX = rect.width / 240
        let scaleY = rect.height / 280
        var path = Path()

        let sx = scaleX
        let sy = scaleY

        path.move(to: CGPoint(x: 92 * sx, y: 18 * sy))
        path.addCurve(
            to: CGPoint(x: 105 * sx, y: 14 * sy),
            control1: CGPoint(x: 96 * sx, y: 16 * sy),
            control2: CGPoint(x: 100 * sx, y: 14 * sy)
        )
        path.addLine(to: CGPoint(x: 135 * sx, y: 14 * sy))
        path.addCurve(
            to: CGPoint(x: 148 * sx, y: 18 * sy),
            control1: CGPoint(x: 140 * sx, y: 14 * sy),
            control2: CGPoint(x: 144 * sx, y: 16 * sy)
        )
        path.addCurve(
            to: CGPoint(x: 120 * sx, y: 28 * sy),
            control1: CGPoint(x: 140 * sx, y: 22 * sy),
            control2: CGPoint(x: 132 * sx, y: 28 * sy)
        )
        path.addCurve(
            to: CGPoint(x: 92 * sx, y: 18 * sy),
            control1: CGPoint(x: 108 * sx, y: 28 * sy),
            control2: CGPoint(x: 100 * sx, y: 22 * sy)
        )
        path.closeSubpath()
        return path
    }
}

struct InnerCollarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scaleX = rect.width / 240
        let scaleY = rect.height / 280
        var path = Path()

        let sx = scaleX
        let sy = scaleY

        path.move(to: CGPoint(x: 98 * sx, y: 18 * sy))
        path.addCurve(
            to: CGPoint(x: 108 * sx, y: 16 * sy),
            control1: CGPoint(x: 102 * sx, y: 17 * sy),
            control2: CGPoint(x: 105 * sx, y: 16 * sy)
        )
        path.addLine(to: CGPoint(x: 132 * sx, y: 16 * sy))
        path.addCurve(
            to: CGPoint(x: 142 * sx, y: 18 * sy),
            control1: CGPoint(x: 135 * sx, y: 16 * sy),
            control2: CGPoint(x: 138 * sx, y: 17 * sy)
        )
        path.addCurve(
            to: CGPoint(x: 120 * sx, y: 24 * sy),
            control1: CGPoint(x: 136 * sx, y: 20 * sy),
            control2: CGPoint(x: 128 * sx, y: 24 * sy)
        )
        path.addCurve(
            to: CGPoint(x: 98 * sx, y: 18 * sy),
            control1: CGPoint(x: 112 * sx, y: 24 * sy),
            control2: CGPoint(x: 104 * sx, y: 20 * sy)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Side Seams

struct SideSeams: View {
    let size: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            // Costura derecha
            Path { path in
                let sx = size / 240
                let sy = height / 280
                path.move(to: CGPoint(x: 178 * sx, y: 120 * sy))
                path.addCurve(
                    to: CGPoint(x: 172 * sx, y: 248 * sy),
                    control1: CGPoint(x: 182 * sx, y: 155 * sy),
                    control2: CGPoint(x: 174 * sx, y: 238 * sy)
                )
            }
            .stroke(Color.black.opacity(0.08), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))

            // Costura izquierda
            Path { path in
                let sx = size / 240
                let sy = height / 280
                path.move(to: CGPoint(x: 62 * sx, y: 120 * sy))
                path.addCurve(
                    to: CGPoint(x: 68 * sx, y: 248 * sy),
                    control1: CGPoint(x: 58 * sx, y: 155 * sy),
                    control2: CGPoint(x: 66 * sx, y: 238 * sy)
                )
            }
            .stroke(Color.black.opacity(0.08), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
        }
    }
}

// MARK: - Bottom Hem

struct BottomHem: View {
    let size: CGFloat
    let height: CGFloat
    let mode: ShirtMode
    let kitData: Kit
    let kit: String

    var body: some View {
        Path { path in
            let sx = size / 240
            let sy = height / 280
            path.move(to: CGPoint(x: 68 * sx, y: 248 * sy))
            path.addCurve(
                to: CGPoint(x: 78 * sx, y: 268 * sy),
                control1: CGPoint(x: 70 * sx, y: 260 * sy),
                control2: CGPoint(x: 74 * sx, y: 266 * sy)
            )
            path.addLine(to: CGPoint(x: 162 * sx, y: 268 * sy))
            path.addCurve(
                to: CGPoint(x: 172 * sx, y: 248 * sy),
                control1: CGPoint(x: 166 * sx, y: 266 * sy),
                control2: CGPoint(x: 170 * sx, y: 260 * sy)
            )
        }
        .stroke(
            mode == .gray ? Color(hex: "#B0ABA0") : hemColor,
            lineWidth: 1.5
        )
    }

    private var hemColor: Color {
        if kitData.colors.count > 1 {
            return Color(hex: kitData.colors[kit == "home" ? min(1, kitData.colors.count - 1) : 0])
        }
        return Color(hex: kitData.colors[0]).opacity(0.7)
    }
}

// MARK: - Sleeve Cuffs

struct SleeveCuffs: View {
    let size: CGFloat
    let height: CGFloat
    let mode: ShirtMode
    let kitData: Kit
    let kit: String

    var body: some View {
        ZStack {
            // Puño manga izquierda
            Path { path in
                let sx = size / 240
                let sy = height / 280
                path.move(to: CGPoint(x: 25 * sx, y: 82 * sy))
                path.addCurve(
                    to: CGPoint(x: 20 * sx, y: 58 * sy),
                    control1: CGPoint(x: 21 * sx, y: 76 * sy),
                    control2: CGPoint(x: 18 * sx, y: 68 * sy)
                )
            }
            .stroke(
                mode == .gray ? Color(hex: "#B0ABA0") : cuffColor,
                lineWidth: 2
            )

            // Puño manga derecha
            Path { path in
                let sx = size / 240
                let sy = height / 280
                path.move(to: CGPoint(x: 215 * sx, y: 82 * sy))
                path.addCurve(
                    to: CGPoint(x: 220 * sx, y: 58 * sy),
                    control1: CGPoint(x: 219 * sx, y: 76 * sy),
                    control2: CGPoint(x: 222 * sx, y: 68 * sy)
                )
            }
            .stroke(
                mode == .gray ? Color(hex: "#B0ABA0") : cuffColor,
                lineWidth: 2
            )
        }
    }

    private var cuffColor: Color {
        if kitData.colors.count > 1 {
            return Color(hex: kitData.colors[kit == "home" ? min(1, kitData.colors.count - 1) : 0])
        }
        return Color(hex: kitData.colors[0]).opacity(0.7)
    }
}

// MARK: - Reveal Mask

struct RevealBlobs: Shape {
    let pct: Double
    let w: CGFloat
    let h: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let total = 28
        let visible = Int(Double(total) * pct)
        for i in 0..<visible {
            let cx = 30 + rand(i) * 180
            let cy = 30 + rand(i + 100) * 220
            let r = 28 + rand(i + 200) * 18
            path.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        }
        return path
    }

    private func rand(_ n: Int) -> CGFloat {
        let seed = 42
        let x = sin(Double(seed + n) * 13.37) * 10000
        return CGFloat(x - floor(x))
    }
}

// MARK: - Pattern Fill

struct PatternFill: View {
    let pattern: Pattern
    let colors: [String]
    let size: CGFloat

    private var c1: Color { Color(hex: colors[0]) }
    private var c2: Color { colors.count > 1 ? Color(hex: colors[1]) : c1 }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                switch pattern {
                case .solid:
                    c1

                case .checkerboard:
                    Canvas { context, canvasSize in
                        context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(c1))
                        let side = canvasSize.width / 6
                        for row in 0..<Int(ceil(canvasSize.height / side)) {
                            for column in 0..<6 where !(row + column).isMultiple(of: 2) {
                                context.fill(Path(CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side,
                                                         width: side, height: side)), with: .color(c2))
                            }
                        }
                    }

                case .stripesV, .stripesH, .hoops, .splitV, .splitD, .sashD,
                     .sashH, .sashHThick, .sashHThin, .sashV, .sashVFat,
                     .sashVBordered, .sashVDual, .chevron:
                    Canvas { context, canvasSize in
                        let rect = CGRect(origin: .zero, size: canvasSize)
                        context.fill(Path(rect), with: .color(c1))
                        MatchKitStyle(kit: Kit(pattern: pattern, colors: colors))
                            .drawPattern(in: &context, rect: rect)
                    }

                case .sleevesW:
                    c1

                case .splitVBlueClaret:
                    ZStack {
                        c1
                        Rectangle()
                            .fill(c2)
                            .frame(width: w * 0.28)
                            .position(x: w * 0.358, y: h/2)
                    }
                }
            }
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct SashD: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 20, y: 260))
        path.addLine(to: CGPoint(x: 60, y: 260))
        path.addLine(to: CGPoint(x: 220, y: 40))
        path.addLine(to: CGPoint(x: 180, y: 40))
        path.closeSubpath()
        return path
    }
}

struct SashV: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 48, y: 16))
        path.addLine(to: CGPoint(x: 108, y: 16))
        path.addLine(to: CGPoint(x: 168, y: 260))
        path.addLine(to: CGPoint(x: 108, y: 260))
        path.closeSubpath()
        return path
    }
}
