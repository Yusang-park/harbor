import SwiftUI

struct KeyHint: View {
    let keys: String
    var body: some View { Text(keys).font(.mono(11)).foregroundStyle(Color.theme(\.dim)) }
}
