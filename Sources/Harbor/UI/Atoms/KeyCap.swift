import SwiftUI

struct KeyCap: View {
    let keys: String
    var body: some View {
        Text(keys).font(.mono(12)).padding(.horizontal, 8).padding(.vertical, 3).background(Color.theme(\.raised))
    }
}
