import SwiftUI

struct FichaView: View {
    let team: Team
    let kit: String
    let onFinish: () -> Void
    @State private var showContent = false
    @State private var showConfetti = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var kitData: Kit { kit == "away" ? team.away : team.home }

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 1100, geo.size.height / 790, 1.2)
            HStack(spacing: 58 * scale) {
                ShirtView(team: team, kit: kit, size: 370 * scale, mode: .color)
                    .collectible()
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 16)
                    .scaleEffect(showContent || reduced ? 1 : 0.8)
                VStack(alignment: .leading, spacing: 14) {
                    Text("¡GENIAL!").font(Stadium.headline(76 * scale)).foregroundStyle(Stadium.lime)
                    Text("DESCUBRISTE LA CAMISETA").font(Stadium.type(20 * scale)).foregroundStyle(Stadium.ice)
                    HStack(spacing: 14) {
                        FootballBadge(crest: team.crest, size: 62 * scale)
                        Text(team.name.uppercased()).font(Stadium.headline(35 * scale))
                            .lineLimit(2).minimumScaleFactor(0.62)
                    }.padding(.vertical, 12)
                    HStack(spacing: 12) {
                        Label(kit == "home" ? "LOCAL" : "VISITANTE", systemImage: "tshirt.fill")
                        let color = kitData.colors.first ?? "#FFFFFF"
                        Circle().fill(Color(hex: color)).frame(width: 22, height: 22)
                            .overlay(Circle().stroke(.white, lineWidth: 1.4))
                        Text(ColorName.spanishName(for: color).uppercased())
                    }.font(Stadium.type(16 * scale))
                    Button {
                        SoundManager.shared.playTap()
                        onFinish()
                    } label: { Label("SEGUIR", systemImage: "checkmark") }
                    .buttonStyle(StadiumButton(primary: true, height: 74))
                    .padding(.top, 26).accessibilityIdentifier("paint.continue")
                }
                .foregroundStyle(.white).frame(width: 428 * scale, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(StadiumBackdrop()).statusBarHidden()
        .overlay(ConfettiView(trigger: $showConfetti).allowsHitTesting(false))
        .onAppear {
            SoundManager.shared.playSuccess()
            withAnimation(reduced ? nil : .spring(response: 0.5, dampingFraction: 0.72)) { showContent = true }
            showConfetti = !reduced
        }
    }
}
