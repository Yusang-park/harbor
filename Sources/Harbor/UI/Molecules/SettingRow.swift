import SwiftUI

struct SettingRow<Value: View>: View {
    let title: String
    @ViewBuilder let value: Value

    var body: some View {
        VStack(spacing: 0) {
            HStack { Text(title); Spacer(); value }.padding(.horizontal, 14).frame(height: 45)
            HorizontalLine()
        }
        .contentShape(Rectangle())
    }
}

struct SettingSection<Rows: View>: View {
    let title: String
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.mono(15)).fontWeight(.bold).padding(.bottom, 12)
            HorizontalLine()
            rows
        }
    }
}
