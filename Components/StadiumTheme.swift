import SwiftUI

enum Stadium {
    static let ink = Color(red: 0.027, green: 0.087, blue: 0.126)
    static let panel = Color(red: 0.068, green: 0.16, blue: 0.206)
    static let line = Color.white.opacity(0.15)
    static let lime = Color(red: 0.79, green: 1, blue: 0.32)
    static let ice = Color(red: 0.54, green: 0.88, blue: 1)
    static let sun = Color(red: 1, green: 0.72, blue: 0.32)
    static let paper = Color(red: 0.94, green: 0.96, blue: 0.96)

    static func type(_ size: CGFloat, _ weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func headline(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.condensed).italic()
    }
}

struct StadiumBackdrop: View {
    var cover = false
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Stadium.ink
                Image("MatchNight")
                    .resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                if cover {
                    LinearGradient(stops: [
                        .init(color: Stadium.ink.opacity(0.97), location: 0),
                        .init(color: Stadium.ink.opacity(0.60), location: 0.38),
                        .init(color: Stadium.ink.opacity(0), location: 0.72)
                    ], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.clear, Stadium.ink.opacity(0.9)],
                                   startPoint: .init(x: 0.5, y: 0.68), endPoint: .bottom)
                } else {
                    LinearGradient(colors: [Stadium.ink.opacity(0.75), Stadium.ink.opacity(0.95), Stadium.ink],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct StadiumButton: ButtonStyle {
    var primary = false
    var height: CGFloat = 64
    var expand = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Stadium.type(height > 70 ? 23 : 18))
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal, height > 70 ? 30 : 22)
            .frame(maxWidth: expand ? .infinity : nil, minHeight: height)
            .foregroundStyle(primary ? Stadium.ink : .white)
            .background(primary ? Stadium.lime : Stadium.panel, in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(primary ? .clear : Stadium.line, lineWidth: 1.5))
            .contentShape(Rectangle())
            .brightness(configuration.isPressed ? -0.1 : 0)
            .scaleEffect(configuration.isPressed && !reduced ? 0.966 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct StadiumBack: View {
    var id = "stadium.back"
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 23, weight: .heavy))
                .frame(width: 58, height: 58)
                .background(Stadium.panel, in: Circle())
                .overlay(Circle().stroke(Stadium.line))
                .foregroundStyle(.white)
        }.buttonStyle(.plain).accessibilityLabel("Volver").accessibilityIdentifier(id)
    }
}

struct StadiumHeader: View {
    let title: String
    let section: String
    var backID = "stadium.back"
    let back: () -> Void

    var body: some View {
        HStack(spacing: 20) {
            BackButton(id: backID, action: back)
            VStack(alignment: .leading, spacing: 1) {
                Text(section).font(Stadium.type(14)).tracking(1.9).foregroundStyle(Stadium.lime)
                Text(title).font(Stadium.headline(41))
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.55)
            }
            Spacer()
        }
        .padding(.horizontal, 38).padding(.top, 21).padding(.bottom, 18)
    }
}

struct StadiumCard: ButtonStyle {
    var selected = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        configuration.label
            .foregroundStyle(.white)
            .background(Stadium.panel.opacity(0.93), in: shape)
            .overlay(shape.stroke(selected ? Stadium.lime : Stadium.line, lineWidth: selected ? 2 : 1))
            .contentShape(shape)
            .brightness(configuration.isPressed ? 0.09 : 0)
            .scaleEffect(configuration.isPressed && !reduced ? 0.98 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct CollectionProgress: View {
    @ObservedObject private var store = ProgressStore.shared
    let country: Country

    var body: some View {
        let teams = CAMI_DATA.teams(for: country.id)
        let count = teams.reduce(0) { value, team in
            value + ["home", "away"].filter { store.progress(for: team.id, kit: $0).isCompleted }.count
        }
        let total = teams.count * 2
        HStack(spacing: 9) {
            Image(systemName: "star.fill").foregroundStyle(Stadium.sun)
            Text("\(count) / \(total)").monospacedDigit().foregroundStyle(.white)
            ProgressView(value: Double(count), total: Double(max(1, total)))
                .tint(Stadium.lime).frame(maxWidth: 148)
        }
        .font(Stadium.type(14))
        .accessibilityElement(children: .ignore).accessibilityLabel("\(count) de \(total) camisetas")
    }
}
