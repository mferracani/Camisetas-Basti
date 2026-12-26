import SwiftUI

struct CountriesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCountry: Country?

    var body: some View {
        VStack(spacing: 0) {
            StadiumHeader(title: "ELEGÍ UNA SECCIÓN", section: "PINTAR", backID: "countries.back") { dismiss() }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 272), spacing: 20)], spacing: 20) {
                    ForEach(CAMI_DATA.countries) { country in
                        Button {
                            SoundManager.shared.playTap()
                            selectedCountry = country
                        } label: {
                            VStack(alignment: .leading, spacing: 14) {
                                GeometryReader { geo in
                                    FlagView(country: country, width: geo.size.width, height: geo.size.height, rounded: 15)
                                }.aspectRatio(2, contentMode: .fit)
                                HStack {
                                    Text(country.name.uppercased()).font(Stadium.headline(26))
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(Stadium.lime)
                                }
                                CollectionProgress(country: country)
                            }.padding(20)
                        }
                        .buttonStyle(StadiumCard())
                        .accessibilityLabel(country.name)
                        .accessibilityIdentifier("country.\(country.id)")
                    }
                }
                .padding(.vertical, 12)
                .frame(maxWidth: 1200)
                .padding(.horizontal, 38)
            }
        }
        .statusBarHidden()
        .background(StadiumBackdrop())
        .accessibilityElement(children: .contain)
        .accessibilityHidden(selectedCountry != nil)
        .fullScreenCover(item: $selectedCountry) { country in
            TeamsView(country: country)
        }
    }
}
