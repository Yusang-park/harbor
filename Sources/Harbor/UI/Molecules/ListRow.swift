import SwiftUI

/// A row of a table screen. Columns after the first have fixed widths.
struct ListRow: View {
    let cells: [String]
    let widths: [CGFloat]
    var isSelected = false
    var isHeader = false
    var accent: KeyPath<Theme, NSColor>? = nil
    var onSelect: () -> Void = {}

    var body: some View {
        HStack(spacing: 16) {
            ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                Text(cell).lineLimit(1)
                    .foregroundStyle(Color.theme(isHeader ? \.dim : index == 1 && accent != nil ? accent! : index == 0 ? \.text : \.muted))
                    .frame(maxWidth: index == 0 ? .infinity : nil, alignment: .leading)
                    .frame(width: index == 0 ? nil : widths[index - 1], alignment: .leading)
            }
        }
        .font(.mono(isHeader ? 12 : 13))
        .padding(.horizontal, 20)
        .frame(height: isHeader ? 34 : 44)
        .background(isSelected ? Color.theme(\.raised) : .clear)
        .overlay(alignment: .leading) { if isSelected { Color.theme(\.accent).frame(width: 2) } }
        .overlay(alignment: .bottom) { HorizontalLine() }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}
