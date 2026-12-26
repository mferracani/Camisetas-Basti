import SwiftUI

struct HomeView: View {
    private enum Destination: String, Identifiable {
        case paint, album, games, tournament, friendly
        var id: String { rawValue }
    }
    @State private var destination: Destination?

    var body: some View {
        GeometryReader { geo in
            let scale = min(1.2, geo.size.width / 1150, geo.size.height / 790)
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                HStack(spacing: 10) {
                    Image(systemName: "tshirt.fill")
                    Text("CAMISETAS").tracking(3.5)
                }
                .font(Stadium.type(max(21, 29 * scale)))
                .foregroundStyle(.white)
                .padding(.leading, 8)
                Text("BASTI")
                    .font(Stadium.headline(155 * scale))
                    .tracking(-5 * scale)
                    .foregroundStyle(Stadium.lime)
                    .padding(.vertical, -14 * scale)
                    .padding(.bottom, 32 * scale)
                VStack(spacing: 14) {
                    Button { open(.friendly) } label: {
                        row("PARTIDO RÁPIDO", "gamecontroller.fill")
                    }
                    .buttonStyle(StadiumButton(primary: true, height: max(68, 84 * scale), expand: true))
                    .accessibilityIdentifier("home.friendly")
                    Button { open(.tournament) } label: {
                        row("TORNEOS", "trophy.fill")
                    }
                    .buttonStyle(StadiumButton(height: max(68, 84 * scale), expand: true))
                    .accessibilityIdentifier("home.tournament")
                }
                .frame(width: max(322, 380 * scale))
                Spacer()
                HStack(spacing: max(24, 44 * scale)) {
                    shortcut("PINTAR", symbol: "paintbrush.fill", to: .paint)
                    shortcut("ÁLBUM", symbol: "rectangle.stack.fill", to: .album)
                    shortcut("JUEGOS", symbol: "puzzlepiece.extension.fill", to: .games)
                }
                .padding(.bottom, max(20, 37 * scale))
            }
            .padding(.horizontal, 0.072 * geo.size.width)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .background(StadiumBackdrop(cover: true))
        .statusBarHidden()
        .accessibilityHidden(destination != nil)
        .fullScreenCover(item: $destination) { screen in
            switch screen {
            case .paint: CountriesView()
            case .album: AlbumView()
            case .games: GamesView()
            case .tournament: TournamentSimulatorView()
            case .friendly:
                if let argentina = CAMI_DATA.team(countryId: "wc26", teamId: "sel_argentina"),
                   let france = CAMI_DATA.team(countryId: "wc26", teamId: "sel_france") {
                    MatchRoom(home: argentina, away: france, knockout: false)
                } else {
                    Button("VOLVER") { destination = nil }.buttonStyle(StadiumButton())
                }
            }
        }
    }

    private func row(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: 15) {
            Image(systemName: symbol).frame(width: 32)
            Text(title)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(Stadium.type(18))
        }
    }

    private func open(_ screen: Destination) {
        SoundManager.shared.playTap()
        destination = screen
    }

    private func shortcut(_ title: String, symbol: String, to screen: Destination) -> some View {
        Button { open(screen) } label: {
            Label(title, systemImage: symbol)
                .font(Stadium.type(18))
                .foregroundStyle(.white)
                .frame(minWidth: 76, minHeight: 60)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.\(screen.rawValue)")
    }
}

#Preview { HomeView() }
