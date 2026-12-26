import SwiftUI

struct AlbumView: View {
    private struct Page: Identifiable {
        let team: Team
        let kit: KitChoice
        var id: String { "\(team.id).\(kit.id)" }
    }

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = ProgressStore.shared
    @State private var selectedCountry = CAMI_DATA.countries[0]
    @State private var page: Page?

    private var pages: [Page] {
        CAMI_DATA.teams(for: selectedCountry.id).flatMap { team in
            KitChoice.allCases.map { Page(team: team, kit: $0) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                StadiumHeader(title: "ÁLBUM", section: "MIS CAMISETAS", backID: "album.back") { dismiss() }
                CollectionProgress(country: selectedCountry).fixedSize().padding(.trailing, 40)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(CAMI_DATA.countries) { country in
                        let selected = country.id == selectedCountry.id
                        Button {
                            SoundManager.shared.playTap()
                            selectedCountry = country
                        } label: {
                            Text("\(country.flag)  \(country.name.uppercased())")
                        }
                        .buttonStyle(StadiumButton(primary: selected, height: 56))
                        .accessibilityIdentifier("album.\(country.id)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 38)
            }
            .fixedSize(horizontal: false, vertical: true).padding(.bottom, 12)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 4), spacing: 16) {
                    ForEach(pages) { item in
                        AlbumCell(team: item.team, kit: item.kit,
                                  progress: store.progress(for: item.team.id, kit: item.kit.id)) {
                            SoundManager.shared.playTap()
                            page = item
                        }
                    }
                }
                .frame(maxWidth: 1220).padding(.horizontal, 38).padding(.vertical, 12)
            }.id(selectedCountry.id)
        }
        .background(StadiumBackdrop()).statusBarHidden()
        .accessibilityElement(children: .contain)
        .accessibilityHidden(page != nil)
        .fullScreenCover(item: $page) { page in PaintView(team: page.team, kit: page.kit.id) }
    }
}
