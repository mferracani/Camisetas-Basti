import SwiftUI

struct GamesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected: MiniGame?

    private enum MiniGame: String, CaseIterable, Identifiable {
        case guess = "ADIVINÁ"
        case memory = "MEMORIA"
        var id: String { rawValue }
        var description: String { self == .guess ? "¿DE QUÉ EQUIPO ES?" : "EMPAREJÁ LAS CAMISETAS" }
        var symbol: String { self == .guess ? "questionmark.circle.fill" : "rectangle.on.rectangle.angled" }
        var color: Color { self == .guess ? Stadium.ice : Stadium.lime }
    }

    var body: some View {
        VStack(spacing: 0) {
            StadiumHeader(title: "JUEGOS", section: "CAMISETAS BASTI") { dismiss() }
            HStack(spacing: 28) {
                ForEach(MiniGame.allCases) { game in
                    Button {
                        SoundManager.shared.playTap()
                        selected = game
                    } label: {
                        VStack(alignment: .leading, spacing: 16) {
                            Image(systemName: game.symbol).font(.system(size: 76, weight: .heavy))
                                .foregroundStyle(game.color)
                            Text(game.rawValue).font(Stadium.headline(43))
                            Text(game.description).font(Stadium.type(16)).foregroundStyle(.white.opacity(0.83))
                            Text("PRÓXIMAMENTE").font(Stadium.type(14)).foregroundStyle(game.color)
                                .padding(.horizontal, 17).frame(height: 38)
                                .background(game.color.opacity(0.12), in: Capsule()).padding(.top, 18)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(38)
                    }
                    .buttonStyle(StadiumCard())
                }
            }
            .frame(maxWidth: 920, maxHeight: .infinity)
            .padding(.horizontal, 32).padding(.bottom, 74)
        }
        .background(StadiumBackdrop()).statusBarHidden()
        .accessibilityHidden(selected != nil)
        .fullScreenCover(item: $selected) { game in
            VStack(spacing: 18) {
                StadiumHeader(title: game.rawValue, section: "JUEGOS") { selected = nil }
                Spacer()
                Image(systemName: game.symbol).foregroundStyle(game.color).font(.system(size: 92, weight: .heavy))
                Text("PRÓXIMAMENTE").font(Stadium.headline(46)).foregroundStyle(.white)
                Spacer()
            }.background(StadiumBackdrop()).statusBarHidden()
        }
    }
}
