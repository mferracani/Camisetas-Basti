import SwiftUI

struct TeamsView: View {
    let country: Country
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTeam: Team?
    @State private var showWorldCupFixture = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                StadiumHeader(title: country.name.uppercased(), section: "PINTAR", backID: "teams.back") { dismiss() }
                CollectionProgress(country: country).fixedSize().padding(.trailing, 40)
            }
            ScrollView {
                VStack(spacing: 22) {
                    if country.id == "wc26" {
                        Button {
                            SoundManager.shared.playTap()
                            showWorldCupFixture = true
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: "trophy.fill").font(.title).foregroundStyle(Stadium.sun)
                                Text("FIXTURE MUNDIAL").font(Stadium.headline(24))
                                Text("GRUPOS Y LLAVES").font(Stadium.type(14)).foregroundStyle(Stadium.ice)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Stadium.lime)
                            }.padding(22)
                        }.buttonStyle(StadiumCard()).accessibilityIdentifier("teams.fixture")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 183), spacing: 18)], spacing: 18) {
                        ForEach(CAMI_DATA.teams(for: country.id)) { team in
                            TeamCard(country: country, team: team) {
                                SoundManager.shared.playTap()
                                selectedTeam = team
                            }
                        }
                    }
                }
                .frame(maxWidth: 1220)
                .padding(.horizontal, 38)
                .padding(.vertical, 10)
            }
        }
        .statusBarHidden()
        .background(StadiumBackdrop())
        .accessibilityElement(children: .contain)
        .accessibilityHidden(selectedTeam != nil || showWorldCupFixture)
        .fullScreenCover(item: $selectedTeam) { team in
            TeamDetailView(country: country, team: team)
        }
        .fullScreenCover(isPresented: $showWorldCupFixture) { WorldCupFixtureView() }
    }
}

private struct TeamCard: View {
    let country: Country
    let team: Team
    let action: () -> Void
    @ObservedObject private var store = ProgressStore.shared

    var body: some View {
        let home = store.progress(for: team.id, kit: "home").isCompleted
        let away = store.progress(for: team.id, kit: "away").isCompleted
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ShirtView(team: team, kit: "home", size: 118, mode: home ? .color : .gray)
                        .collectible()
                    FootballBadge(crest: team.crest, size: 56, flag: country.id == "wc26" ? nationalFlag(for: team) : nil)
                        .shadow(color: .black.opacity(0.22), radius: 5, y: 3)
                        .offset(x: 16)
                }
                Text(team.name.uppercased())
                    .font(Stadium.type(16)).lineLimit(2).minimumScaleFactor(0.72)
                    .multilineTextAlignment(.center).frame(height: 40)
                HStack(spacing: 8) {
                    Image(systemName: home ? "checkmark.circle.fill" : "circle")
                    Image(systemName: away ? "checkmark.circle.fill" : "circle")
                }
                .foregroundStyle(Stadium.lime).font(Stadium.type(15))
            }
            .frame(maxWidth: .infinity).padding(16)
        }
        .buttonStyle(StadiumCard(selected: home && away))
        .accessibilityIdentifier("team.\(team.id)")
        .accessibilityLabel(team.name)
        .accessibilityValue("\((home ? 1 : 0) + (away ? 1 : 0)) de 2 camisetas")
    }
}

func nationalFlag(for team: Team) -> String {
    switch team.id {
    case "sel_argentina": return "🇦🇷"
    case "sel_brazil": return "🇧🇷"
    case "sel_uruguay": return "🇺🇾"
    case "sel_mexico": return "🇲🇽"
    case "sel_usa": return "🇺🇸"
    case "sel_saudi_arabia": return "🇸🇦"
    case "sel_algeria": return "🇩🇿"
    case "sel_australia": return "🇦🇺"
    case "sel_austria": return "🇦🇹"
    case "sel_spain": return "🇪🇸"
    case "sel_england": return "🏴"
    case "sel_france": return "🇫🇷"
    case "sel_germany": return "🇩🇪"
    case "sel_italy": return "🇮🇹"
    case "sel_south_korea": return "🇰🇷"
    case "sel_bosnia": return "🇧🇦"
    case "sel_cape_verde": return "🇨🇻"
    case "sel_canada": return "🇨🇦"
    case "sel_colombia": return "🇨🇴"
    case "sel_curacao": return "🇨🇼"
    case "sel_egypt": return "🇪🇬"
    case "sel_ecuador": return "🇪🇨"
    case "sel_ghana": return "🇬🇭"
    case "sel_japan": return "🇯🇵"
    case "sel_jordan": return "🇯🇴"
    case "sel_netherlands": return "🇳🇱"
    case "sel_croatia": return "🇭🇷"
    case "sel_belgium": return "🇧🇪"
    case "sel_portugal": return "🇵🇹"
    default: return "🏳️"
    }
}
