import SwiftUI

struct SplashView: View {
    let onComplete: () -> Void
    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    private let team = Team(id: "splash", name: "Basti", short: "CB",
                            home: Kit(pattern: .stripesV, colors: ["#75AADB", "#FFFFFF"]),
                            away: Kit(pattern: .solid, colors: ["#163549"]),
                            crest: Crest(shape: .shield, text: "CB", colors: ["#D0FF52", "#0B2233"]))

    var body: some View {
        GeometryReader { geo in
            let unit = min(1.24, geo.size.height / 790, geo.size.width / 1150)
            Button {
                SoundManager.shared.playTap()
                onComplete()
            } label: {
                HStack(spacing: 74 * unit) {
                    ShirtView(team: team, kit: "home", size: 330 * unit, mode: .color, matchNumber: 10)
                        .rotationEffect(.degrees(ready || reduced ? -9 : -14))
                        .scaleEffect(ready || reduced ? 1 : 0.78)
                        .shadow(color: .black.opacity(0.55), radius: 28, y: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("CAMISETAS").tracking(5).font(Stadium.type(33 * unit))
                            .padding(.leading, 9)
                        Text("BASTI").font(Stadium.headline(159 * unit)).tracking(-4)
                            .foregroundStyle(Stadium.lime).padding(.top, -16 * unit)
                        Label("TOCÁ PARA JUGAR", systemImage: "hand.tap.fill")
                            .font(Stadium.type(max(18, 22 * unit)))
                            .frame(minHeight: 66 * unit).padding(.horizontal, 28 * unit)
                            .foregroundStyle(Stadium.ink).background(Stadium.lime, in: Capsule())
                            .padding(.top, 20 * unit)
                    }.foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Tocá para jugar").accessibilityIdentifier("splash.enter")
            .background(StadiumBackdrop())
        }
        .statusBarHidden()
        .onAppear {
            withAnimation(reduced ? nil : .spring(response: 0.52, dampingFraction: 0.74)) { ready = true }
        }
    }
}
