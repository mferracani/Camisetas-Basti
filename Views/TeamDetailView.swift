import SwiftUI

struct TeamDetailView: View {
    let country: Country
    let team: Team
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = ProgressStore.shared
    @State private var selection: KitChoice?

    var body: some View {
        GeometryReader { geo in
            let shirtSize = min(314, geo.size.height * 0.34)
            VStack(spacing: 0) {
                StadiumHeader(title: team.name.uppercased(), section: country.name.uppercased(), backID: "kit.back") { dismiss() }
                Spacer()
                HStack(spacing: 18) {
                    FootballBadge(crest: team.crest, size: min(88, geo.size.height * 0.1),
                                  flag: country.id == "wc26" ? nationalFlag(for: team) : nil)
                    Text("TOCÁ UNA CAMISETA PARA PINTAR")
                        .font(Stadium.type(20)).foregroundStyle(.white)
                }
                .padding(.bottom, 26)
                HStack(spacing: 34) {
                    ForEach(KitChoice.allCases) { choice in
                        let progress = store.progress(for: team.id, kit: choice.id)
                        Button {
                            SoundManager.shared.playTap()
                            selection = choice
                        } label: {
                            VStack(spacing: 12) {
                                Text(choice.label).font(Stadium.headline(30)).foregroundStyle(.white)
                                ShirtView(team: team, kit: choice.id, size: shirtSize, mode: progress.isCompleted ? .color : .gray)
                                    .collectible()
                                Label(progress.isCompleted ? "REPINTAR" : "PINTAR",
                                      systemImage: progress.isCompleted ? "arrow.counterclockwise" : "paintbrush.fill")
                                    .font(Stadium.type(18))
                                    .padding(.horizontal, 34).frame(height: 56)
                                    .foregroundStyle(Stadium.ink).background(Stadium.lime, in: Capsule())
                            }
                            .padding(21)
                            .frame(width: shirtSize * 1.40)
                        }
                        .buttonStyle(StadiumCard(selected: progress.isCompleted))
                        .accessibilityIdentifier("kit.\(choice.id)")
                        .accessibilityLabel(choice.label)
                    }
                }
                Spacer()
                Spacer()
            }
        }
        .background(StadiumBackdrop())
        .statusBarHidden()
        .accessibilityElement(children: .contain)
        .accessibilityHidden(selection != nil)
        .fullScreenCover(item: $selection) { choice in PaintView(team: team, kit: choice.id) }
    }
}

enum KitChoice: String, Identifiable, CaseIterable {
    case home, away
    var id: String { rawValue }
    var label: String { self == .home ? "LOCAL" : "VISITANTE" }
}
