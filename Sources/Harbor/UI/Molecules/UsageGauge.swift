import SwiftUI

/// A plan limit in the top row: name, a short bar and the percentage used.
struct UsageGauge: View {
    let meter: UsageStore.Meter

    private var color: KeyPath<Theme, NSColor> { meter.percent >= 90 ? \.red : meter.percent >= 70 ? \.yellow : \.green }

    var body: some View {
        HStack(spacing: 8) {
            Text(meter.name).foregroundStyle(Color.theme(\.muted))
            ZStack(alignment: .leading) {
                Color.theme(\.raised)
                Color.theme(color).frame(width: 56 * CGFloat(min(meter.percent, 100)) / 100)
            }
            .frame(width: 56, height: 4)
            Text("\(meter.percent)%").monospacedDigit()
        }
        .font(.mono(12))
    }
}
