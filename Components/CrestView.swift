import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

struct CrestView: View {
    let crest: Crest
    let size: CGFloat

    // A missing or damaged asset must never turn a team into a blank button.
    private func artwork(named name: String) -> Image? {
        #if canImport(UIKit)
        return UIImage(named: name).map { Image(uiImage: $0) }
        #else
        return NSImage(named: name).map { Image(nsImage: $0) }
        #endif
    }

    var body: some View {
        let fill = Color(hex: crest.colors.first ?? "#FFFFFF")
        let stroke = Color(hex: crest.colors.dropFirst().first ?? "#102A44")

        ZStack {
            if let name = crest.assetName, let image = artwork(named: name) {
                image
                    .resizable()
                    .scaledToFit()
                    .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
            } else {
                switch crest.shape {
                case .round:
                    // Sombra
                    Circle()
                        .fill(Color.black.opacity(0.15))
                        .offset(x: 1, y: 2)
                    // Borde exterior
                    Circle()
                        .stroke(stroke, lineWidth: size * 0.08)
                    // Fondo
                    Circle()
                        .fill(fill)
                    // Borde interior
                    Circle()
                        .scale(0.82)
                        .stroke(stroke.opacity(0.5), lineWidth: size * 0.03)

                case .diamond:
                    Diamond()
                        .fill(Color.black.opacity(0.15))
                        .offset(x: 1, y: 2)
                    Diamond()
                        .stroke(stroke, lineWidth: size * 0.08)
                    Diamond()
                        .fill(fill)
                    Diamond()
                        .scale(0.82)
                        .stroke(stroke.opacity(0.5), lineWidth: size * 0.03)

                case .shield:
                    Shield()
                        .fill(Color.black.opacity(0.15))
                        .offset(x: 1, y: 2)
                    Shield()
                        .stroke(stroke, lineWidth: size * 0.08)
                    Shield()
                        .fill(fill)
                    Shield()
                        .scale(0.82)
                        .stroke(stroke.opacity(0.5), lineWidth: size * 0.03)
                }

                // Texto del escudo
                Text(crest.text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundColor(stroke)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .shadow(color: Color.black.opacity(0.2), radius: 1, x: 0, y: 1)
            }
        }
        .frame(width: size, height: size)
    }

    private var fontSize: CGFloat {
        let len = crest.text.count
        if len <= 2 { return size * 0.38 }
        if len <= 3 { return size * 0.30 }
        if len <= 4 { return size * 0.22 }
        return size * 0.18
    }
}

struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let pad = min(w, h) * 0.08

        path.move(to: CGPoint(x: w/2, y: pad))
        path.addLine(to: CGPoint(x: w - pad, y: h/2))
        path.addLine(to: CGPoint(x: w/2, y: h - pad))
        path.addLine(to: CGPoint(x: pad, y: h/2))
        path.closeSubpath()
        return path
    }
}

struct Shield: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let pad = min(w, h) * 0.06

        path.move(to: CGPoint(x: pad, y: pad + h * 0.12))
        path.addQuadCurve(
            to: CGPoint(x: w/2, y: pad),
            control: CGPoint(x: w * 0.25, y: pad - h * 0.02)
        )
        path.addQuadCurve(
            to: CGPoint(x: w - pad, y: pad + h * 0.12),
            control: CGPoint(x: w * 0.75, y: pad - h * 0.02)
        )
        path.addLine(to: CGPoint(x: w - pad, y: h * 0.55))
        path.addQuadCurve(
            to: CGPoint(x: w/2, y: h - pad),
            control: CGPoint(x: w * 0.82, y: h * 0.78)
        )
        path.addQuadCurve(
            to: CGPoint(x: pad, y: h * 0.55),
            control: CGPoint(x: w * 0.18, y: h * 0.78)
        )
        path.closeSubpath()
        return path
    }
}

/// Keep flags as a second recognition cue without obscuring the crest.
struct FootballBadge: View {
    let crest: Crest
    let size: CGFloat
    var flag: String? = nil

    var body: some View {
        CrestView(crest: crest, size: size * 0.84)
            .frame(width: size, height: size)
            .background(Color.white, in: Circle())
            .overlay(alignment: .bottomTrailing) {
                if let flag, size >= 32 {
                    Text(flag)
                        .font(.system(size: size * 0.32))
                        .padding(1)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 4))
                        .offset(x: size * 0.08, y: size * 0.04)
                }
            }
    }
}
