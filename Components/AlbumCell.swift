import SwiftUI

struct AlbumCell: View {
    let team: Team
    let kit: KitChoice
    let progress: ShirtProgress
    let onTap: () -> Void

    var body: some View {
        let completed = progress.isCompleted
        let mode: ShirtMode = completed ? .color : progress.revealed > 0 ? .partial : .gray
        Button(action: onTap) {
            VStack(spacing: 8) {
                HStack {
                    FootballBadge(crest: team.crest, size: 34)
                    Spacer()
                    Text(kit.label).font(Stadium.type(13)).foregroundStyle(Stadium.ice)
                }
                ShirtView(team: team, kit: kit.id, size: 125, mode: mode, revealPct: progress.pct)
                    .collectible()
                HStack(spacing: 7) {
                    Image(systemName: completed ? "checkmark.circle.fill" : "paintbrush.fill")
                        .foregroundStyle(completed ? Stadium.lime : Stadium.ice)
                    Text(team.name.uppercased()).font(Stadium.type(16)).lineLimit(1).minimumScaleFactor(0.62)
                }
            }
            .padding(16).frame(maxWidth: .infinity)
        }
        .buttonStyle(StadiumCard(selected: completed))
        .accessibilityLabel("\(team.name), \(kit.label)")
        .accessibilityValue(completed ? "Completada" : "\(Int(progress.pct * 100)) por ciento")
        .accessibilityIdentifier("album.\(team.id).\(kit.id)")
    }
}
