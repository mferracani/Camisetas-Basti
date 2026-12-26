import SwiftUI

struct PaintView: View {
    let team: Team
    let kit: String
    @Environment(\.dismiss) private var dismiss
    @StateObject private var engine = PaintEngine()
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var completed = false
    @State private var showConfetti = false
    @State private var showFicha = false
    @State private var showGhost = false
    @State private var ghostOffset: CGFloat = 0

    private let threshold: Double = 0.85
    private let brushSize: CGFloat = 63
    private let shirtAspectRatio: CGFloat = 280.0 / 240.0

    var body: some View {
        GeometryReader { geo in
            let currentShirtSize = shirtSize(for: geo.size)
            let currentShirtHeight = currentShirtSize * shirtAspectRatio

            ZStack {
                Color.white.ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack(spacing: 18) {
                        BackButton {
                            saveProgress()
                            dismiss()
                        }
                        FootballBadge(crest: team.crest, size: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(team.name.uppercased()).font(Stadium.headline(24)).lineLimit(1).minimumScaleFactor(0.6)
                            Text(kit == "home" ? "LOCAL" : "VISITANTE")
                                .font(Stadium.type(14)).foregroundStyle(Stadium.lime)
                        }
                        Spacer()
                        ProgressView(value: completed ? 1 : engine.revealPct)
                            .progressViewStyle(.linear)
                            .tint(Stadium.lime).scaleEffect(x: 1, y: 2.4)
                            .frame(width: min(geo.size.width * 0.32, 410))
                        Text("\(completed ? 100 : Int(engine.revealPct * 100))%")
                            .font(Stadium.type(21)).monospacedDigit().frame(width: 66)
                            .accessibilityIdentifier("paint.progress")
                        Button {
                            SoundManager.shared.playTap()
                            engine.reset()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 25, weight: .bold))
                                .frame(width: 58, height: 58)
                                .background(Stadium.panel, in: Circle()).overlay(Circle().stroke(Stadium.line))
                        }
                        .buttonStyle(.plain).disabled(completed)
                        .accessibilityIdentifier("paint.reset").accessibilityLabel("Volver a empezar")
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 36).padding(.vertical, 17)
                    .background(Stadium.ink.ignoresSafeArea(edges: .top))

                    ZStack {
                        ShirtView(team: team, kit: kit, size: currentShirtSize, mode: .gray)

                        ShirtView(team: team, kit: kit, size: currentShirtSize, mode: .color)
                            .mask {
                                if completed { Color.white }
                                else { PaintMaskView(engine: engine, size: currentShirtSize) }
                            }

                        PaintCanvas(engine: engine, brushSize: brushSize)
                            .frame(width: currentShirtSize, height: currentShirtHeight)
                            .contentShape(Rectangle())
                            .allowsHitTesting(!completed)

                        if showGhost && engine.revealPct < 0.10 && !reduced {
                            Image(systemName: "hand.point.up.left.fill").foregroundStyle(Stadium.ink)
                                .allowsHitTesting(false)
                                .font(.system(size: 56))
                                .offset(x: ghostOffset, y: 40)
                                .opacity(0.5)
                                .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: ghostOffset)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Text(completed ? "¡CAMISETA COMPLETA!" : "DESLIZÁ TU DEDO PARA PINTAR")
                        .font(Stadium.type(22))
                        .foregroundColor(Stadium.ink)
                        .padding(.bottom, 26)
                }

                ConfettiView(trigger: $showConfetti)
                    .allowsHitTesting(false)
            }
        }
        .statusBarHidden()
        .task {
            engine.setup(gridSize: ShirtGrid.size)
            guard !reduced else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            if engine.revealPct < 0.1 {
                showGhost = true
                ghostOffset = 60
            }
        }
        .task(id: completed) {
            guard completed else { return }
            do { try await Task.sleep(for: .seconds(reduced ? 0.2 : 1.4)) } catch { return }
            showFicha = true
        }
        .onChange(of: engine.revealPct) { newPct in
            if newPct >= threshold && !completed {
                completePainting()
            }
        }
        .accessibilityHidden(showFicha)
        .fullScreenCover(isPresented: $showFicha) {
            FichaView(team: team, kit: kit) {
                dismiss()
            }
        }
    }

    private func shirtSize(for size: CGSize) -> CGFloat {
        min(size.width * 0.78, (size.height - 166) / shirtAspectRatio, 760)
    }

    private func completePainting() {
        completed = true
        showConfetti = !reduced
        SoundManager.shared.playCelebrate()
        saveProgress()
    }

    private func saveProgress() {
        let progress = ShirtProgress(
            teamId: team.id,
            kit: kit,
            revealed: completed ? ShirtGrid.size * ShirtGrid.size : Int(engine.revealPct * Double(ShirtGrid.size * ShirtGrid.size)),
            total: ShirtGrid.size * ShirtGrid.size
        )
        ProgressStore.shared.save(progress: progress)
    }

}

// MARK: - Paint Engine
class PaintEngine: ObservableObject, @unchecked Sendable {
    @Published var revealPct: Double = 0
    @Published var maskImage: UIImage?

    private var grid: [[Bool]] = []
    private var paintableGrid: [[Bool]] = []
    private var gridSize: Int = 0
    private var paintableCount: Int = 0

    func setup(gridSize: Int) {
        self.gridSize = gridSize
        self.grid = Array(repeating: Array(repeating: false, count: gridSize), count: gridSize)
        self.paintableGrid = Self.makePaintableGrid(gridSize: gridSize)
        self.paintableCount = paintableGrid.flatMap { $0 }.filter { $0 }.count
        updateMask()
    }

    func paint(at point: CGPoint, in size: CGSize, brushSize: CGFloat) {
        let cellW = size.width / CGFloat(gridSize)
        let cellH = size.height / CGFloat(gridSize)
        let brushCells = Int(brushSize / min(cellW, cellH)) + 2
        let centerX = Int(point.x / cellW)
        let centerY = Int(point.y / cellH)

        var changed = false
        for dy in -brushCells...brushCells {
            for dx in -brushCells...brushCells {
                let x = centerX + dx
                let y = centerY + dy
                if x >= 0, x < gridSize, y >= 0, y < gridSize, paintableGrid[y][x] {
                    let cellCenter = CGPoint(x: (CGFloat(x) + 0.5) * cellW, y: (CGFloat(y) + 0.5) * cellH)
                    let dist = hypot(cellCenter.x - point.x, cellCenter.y - point.y)
                    if dist < brushSize * 0.6, !grid[y][x] {
                        grid[y][x] = true
                        changed = true
                    }
                }
            }
        }

        if changed {
            updateProgress()
            updateMask()
        }
    }

    func reset() {
        grid = Array(repeating: Array(repeating: false, count: gridSize), count: gridSize)
        revealPct = 0
        updateMask()
    }

    private func updateProgress() {
        let total = max(paintableCount, 1)
        let revealed = grid.flatMap { $0 }.filter { $0 }.count
        revealPct = Double(revealed) / Double(total)
    }

    private func updateMask() {
        let gridSnapshot = grid
        let gSize = gridSize
        let image = Self.renderMask(grid: gridSnapshot, gridSize: gSize)
        if Thread.isMainThread {
            maskImage = image
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.maskImage = image
            }
        }
    }

    private static func makePaintableGrid(gridSize: Int) -> [[Bool]] {
        guard gridSize > 0 else { return [] }
        return (0..<gridSize).map { y in
            (0..<gridSize).map { x in
                let normalizedPoint = CGPoint(
                    x: (CGFloat(x) + 0.5) / CGFloat(gridSize) * 240,
                    y: (CGFloat(y) + 0.5) / CGFloat(gridSize) * 280
                )
                return ShirtPath.master.contains(normalizedPoint)
            }
        }
    }

    private static func renderMask(grid: [[Bool]], gridSize: Int) -> UIImage? {
        guard gridSize > 0 else { return nil }
        let size = CGSize(width: 600, height: 700)
        UIGraphicsBeginImageContextWithOptions(size, false, 1)
        guard let ctx = UIGraphicsGetCurrentContext() else { return nil }

        let cellW = size.width / CGFloat(gridSize)
        let cellH = size.height / CGFloat(gridSize)

        ctx.setFillColor(UIColor.white.cgColor)
        for y in 0..<gridSize {
            for x in 0..<gridSize {
                if grid[y][x] {
                    let rect = CGRect(x: CGFloat(x) * cellW, y: CGFloat(y) * cellH, width: cellW + 1, height: cellH + 1)
                    ctx.fill(rect)
                }
            }
        }

        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return image
    }
}

enum ShirtGrid {
    static let size = 40
}

// MARK: - Paint Mask View
struct PaintMaskView: View {
    @ObservedObject var engine: PaintEngine
    let size: CGFloat

    var body: some View {
        if let maskImage = engine.maskImage {
            Image(uiImage: maskImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size * (280.0/240.0))
        } else {
            Color.clear
                .frame(width: size, height: size * (280.0/240.0))
        }
    }
}

// MARK: - Paint Canvas (Touch handling)
struct PaintCanvas: UIViewRepresentable {
    @ObservedObject var engine: PaintEngine
    let brushSize: CGFloat

    func makeUIView(context: Context) -> PaintCanvasView {
        let view = PaintCanvasView()
        view.isAccessibilityElement = true
        view.accessibilityLabel = "Lienzo de camiseta"
        view.accessibilityIdentifier = "paint.canvas"
        view.engine = engine
        view.brushSize = brushSize
        return view
    }

    func updateUIView(_ uiView: PaintCanvasView, context: Context) {
        uiView.brushSize = brushSize
    }
}

class PaintCanvasView: UIView {
    var engine: PaintEngine?
    var brushSize: CGFloat = 44

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouch(touches.first)
    }

    private func handleTouch(_ touch: UITouch?) {
        guard let touch = touch, let engine = engine else { return }
        let point = touch.location(in: self)
        engine.paint(at: point, in: bounds.size, brushSize: brushSize)
    }
}
