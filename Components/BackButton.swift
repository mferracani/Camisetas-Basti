import SwiftUI

struct BackButton: View {
    var id = "stadium.back"
    let action: () -> Void
    var body: some View {
        StadiumBack(id: id) {
            SoundManager.shared.playTap()
            action()
        }
    }
}
