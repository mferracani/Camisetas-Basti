import SwiftUI

extension LivePitch {
    private func p(_ x: Double, _ y: Double, _ z: Double = 0) -> CGPoint {
        camera.project(FieldVector(x, y), height: z)
    }

    private func tile(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Path {
        polygon([p(x0,y0), p(x1,y0), p(x1,y1), p(x0,y1)])
    }

    private func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
            path.addLines(points)
            path.closeSubpath()
        }
    }

    private func arc(_ x: Double, _ y: Double, _ r: Double, from: Double = 0, to: Double = 2 * .pi) -> Path {
        var path = Path()
        let n = max(8, Int(abs(to - from) * 16))
        for i in 0...n {
            let a = from + (to - from) * Double(i) / Double(n)
            let v = p(x + cos(a)*r, y + sin(a)*r)
            if i == 0 { path.move(to: v) } else { path.addLine(to: v) }
        }
        return path
    }

    func ground(_ ctx: inout GraphicsContext) {
        let bounds = CGRect(origin: .zero, size: camera.size)
        let field = tile(-4, -3.5, 109, 71.5)
        let shade = Gradient(colors: [Color(red: 0.105, green: 0.37, blue: 0.23),
                                      Color(red: 0.18, green: 0.57, blue: 0.31),
                                      Color(red: 0.13, green: 0.46, blue: 0.27)])
        // The pitch is convex. At midfield it often covers the entire screen,
        // so avoid a second full-resolution background pass on those frames.
        let fullField = field.contains(.zero) && field.contains(CGPoint(x: bounds.maxX, y: 0))
            && field.contains(CGPoint(x: 0, y: bounds.maxY))
            && field.contains(CGPoint(x: bounds.maxX, y: bounds.maxY))
        if !fullField { ctx.draw(Image(uiImage: LiveStadium.crowd), in: bounds) }
        ctx.fill(field, with: .linearGradient(shade, startPoint: p(20,-3), endPoint: p(68,72)))
        for i in 0..<8 {
            let x = Double(i) * 13.125
            ctx.fill(tile(x, -3.5, x+6.5625, 71.5), with: .color(.white.opacity(0.067)))
        }
        var grass = ctx
        if !fullField { grass.clip(to: field) }
        grass.opacity = 0.055
        let shift = p(0,0)
        let k = camera.scale
        grass.draw(Image(uiImage: LiveStadium.grain),
                   in: CGRect(x: shift.x - 54*k, y: shift.y - 17*k, width: 214*k, height: 100*k))
        let style = StrokeStyle(lineWidth: max(1.65, camera.scale * 0.15), lineJoin: .round)
        let white = GraphicsContext.Shading.color(.white.opacity(0.83))
        ctx.stroke(tile(0,0,105,68), with: white, style: style)
        var lines = arc(52.5,34,9.15)
        lines.move(to: p(52.5,0))
        lines.addLine(to: p(52.5,68))
        ctx.fill(arc(52.5,34,0.26), with: white)
        for d in [1.0, -1.0] {
            let x = d > 0 ? 0.0 : 105.0
            ctx.fill(arc(x + 11*d,34,0.24), with: white)
            lines.addPath(tile(x,13.84,x+16.5*d,54.16))
            lines.addPath(tile(x,24.84,x+5.5*d,43.16))
            let a = acos(5.5 / 9.15)
            let heading = d > 0 ? 0.0 : Double.pi
            lines.addPath(arc(x+11*d,34,9.15, from: heading-a, to: heading+a))
            for y in [0.0, 68.0] {
                let sign = y == 0 ? d : -d
                lines.addPath(arc(x,y,1,from: heading,to: heading + sign * .pi / 2))
                let tip = p(x,y,1.7)
                var pole = Path()
                pole.move(to: p(x,y))
                pole.addLine(to: tip)
                ctx.stroke(pole, with: .color(.white), lineWidth: 2)
                ctx.fill(polygon([tip,p(x+0.8*d,y,1.45),p(x,y,1.16)]), with: .color(Stadium.sun))
            }
            if p(x, 34).x > -5 * camera.scale && p(x, 34).x < camera.size.width + 5 * camera.scale {
                net(&ctx, x: x, dir: -d)
            }
        }
        ctx.stroke(lines, with: white, style: style)
        boards(&ctx)
        let edge = Gradient(colors: [.black.opacity(0.38), .clear, .clear, .clear, .black.opacity(0.27)])
        ctx.fill(Path(bounds), with: .linearGradient(edge, startPoint: .zero, endPoint: CGPoint(x: 0, y: bounds.height)))
    }

    private func net(_ ctx: inout GraphicsContext, x: Double, dir: Double) {
        let depth = 2.45 * dir
        let back = x + depth
        let near = 34 + LiveMatch.halfGoal, far = 34 - LiveMatch.halfGoal
        let height = 2.44
        let shadow = polygon([p(x,far),p(back,far),p(back+1,near+2),p(x+1,near+2)])
        ctx.fill(shadow, with: .color(.black.opacity(0.24)))
        ctx.fill(tile(x,far,back,near), with: .color(.black.opacity(0.14)))
        ctx.fill(polygon([p(x,far,height),p(back,far,height),p(back,near,height),p(x,near,height)]),
                 with: .color(.white.opacity(0.21)))
        var mesh = Path()
        // Stretch the mesh at the real point of entry, leaving the posts fixed.
        var impulse = 0.0
        if !reduced, case .goal(let side) = game.phase, side.targetX == x {
            impulse = sin(min(1, game.phaseAge / 0.38) * .pi) * exp(-3 * game.phaseAge)
        }
        for i in 0...18 {
            let y = far + (near-far) * Double(i) / 18
            mesh.move(to: p(x,y,height))
            mesh.addLine(to: p(back,y,height))
            let lateral = y - game.ball.position.y
            let stretch = dir * impulse * exp(-0.42 * lateral * lateral)
            mesh.addLine(to: p(back + stretch, y, height * 0.45))
            mesh.addLine(to: p(back,y))
        }
        for i in 0...7 {
            let z = height * Double(i) / 7
            let u = x + depth * Double(i) / 7
            mesh.move(to: p(u,far))
            mesh.addLine(to: p(u,far,height))
            mesh.addLine(to: p(u,near,height))
            mesh.addLine(to: p(u,near))
            mesh.move(to: p(x,far,z))
            mesh.addLine(to: p(back,far,z))
            mesh.addLine(to: p(back,near,z))
            mesh.addLine(to: p(x,near,z))
        }
        ctx.stroke(mesh, with: .color(.white.opacity(0.54)), lineWidth: 0.85)
        var posts = Path()
        posts.addLines([p(x,far),p(x,far,height),p(x,near,height),p(x,near)])
        ctx.stroke(posts, with: .color(Stadium.ink.opacity(0.8)), lineWidth: 5)
        ctx.stroke(posts, with: .color(.white), lineWidth: 3.4)
    }

    private func boards(_ ctx: inout GraphicsContext) {
        for x in [-4.0, 109.0] {
            let d = x < 0 ? -1.0 : 1.0
            ctx.fill(tile(x,-3.5,x+d*1.7,71.5), with: .color(Stadium.panel))
            ctx.fill(tile(x,-3.5,x+d*0.18,71.5), with: .color(Stadium.ice.opacity(0.65)))
            for i in 0..<8 where i.isMultiple(of: 2) {
                let y = Double(i) * 9.3 - 3.5
                ctx.fill(tile(x,y,x+d*1.7,y+9.3), with: .color(Stadium.lime))
            }
        }
        for y in [-3.5, 71.5] {
            let sign = y < 0 ? -1.0 : 1.0
            let h = 2.8 * sign
            let mid = p(52.5,y+h/2)
            if mid.y < -50 || mid.y > camera.size.height + 50 { continue }
            ctx.fill(tile(-7,y,112,y+h), with: .color(Stadium.panel))
            for i in -1...8 {
                let x = Double(i) * 13.125
                let pale = i.isMultiple(of: 3)
                if pale { ctx.fill(tile(x,y,x+13.125,y+h), with: .color(Stadium.lime)) }
                let text = Text(pale ? "BASTI  FC" : "CAMISETAS  BASTI")
                    .font(Stadium.headline(camera.unit(at: y) * 1.04)).foregroundColor(pale ? Stadium.ink : .white)
                let center = p(x+6.56,y+h/2)
                if center.x > -8 * camera.scale && center.x < camera.size.width + 8 * camera.scale {
                    ctx.draw(text, at: center)
                }
            }
        }
    }
}

/// Small procedural textures built once. No network, texture pack or per-frame noise.
private enum LiveStadium {
    static let grain: UIImage = {
        var random = LiveRandom(seed: 175)
        let n = 1024
        var pixels = [UInt8](repeating: 0, count: n*n)
        for i in pixels.indices { pixels[i] = UInt8(random.fraction() * 255) }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cg = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: n,
                               space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: provider,
                               decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return UIImage() }
        return UIImage(cgImage: cg)
    }()

    static let crowd: UIImage = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 1280, height: 960), format: format).image { image in
            var random = LiveRandom(seed: 879)
            UIColor(red: 0.037, green: 0.105, blue: 0.16, alpha: 1).setFill()
            image.fill(CGRect(x: 0, y: 0, width: 1280, height: 960))
            let ctx = image.cgContext
            let palette = [UIColor.white, .systemBlue, .systemTeal, .white, .systemOrange, .systemGreen, .systemRed]
            for y in stride(from: 0, through: 960, by: 9) {
                if y % 108 == 0 { continue }
                for x in stride(from: 0, through: 1280, by: 8) where x % 232 > 16 {
                    let color = palette[Int(random.fraction() * Double(palette.count))]
                    let hat = random.fraction() * 2
                    ctx.setFillColor(color.withAlphaComponent(0.08 + 0.49 * random.fraction()).cgColor)
                    ctx.fillEllipse(in: CGRect(x: Double(x) + hat, y: Double(y) + 2, width: 6, height: 5))
                    ctx.setFillColor(UIColor.white.withAlphaComponent(0.1 + random.fraction() * 0.46).cgColor)
                    ctx.fillEllipse(in: CGRect(x: Double(x) + hat + 1, y: Double(y), width: 4, height: 4))
                }
            }
        }
    }()
}
