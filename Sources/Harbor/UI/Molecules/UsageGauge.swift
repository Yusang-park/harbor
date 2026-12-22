import SwiftUI

/// One usage figure, short: "C 62%" for Claude's five hours, "C주 81%" for its week, "X 24%" for Codex.
struct UsageGauge: View {
    let meter: UsageStore.Meter

    private var color: KeyPath<Theme, NSColor> { meter.percent >= 90 ? \.red : meter.percent >= 70 ? \.yellow : \.text }

    var body: some View {
        HStack(spacing: 5) {
            Text(meter.short).foregroundStyle(Color.theme(\.dim))
            Text("\(meter.percent)%").monospacedDigit().foregroundStyle(Color.theme(color))
        }
        .font(.mono(12))
        .help(meter.name)
    }
}
