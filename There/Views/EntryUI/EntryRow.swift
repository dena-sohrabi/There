import SwiftUI

struct EntryRow: View {
    let reading: ClockReading
    let weather: WeatherSummary?
    private var entry: Entry { reading.entry }
    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var router: Router

    var body: some View {
        HStack {
            EntryIcon(entry: entry, period: reading.period)
            VStack(alignment: .leading) {
                Text(entry.name.isEmpty ? entry.location(at: reading.date) : entry.name)
                    .font(.title3)
                    .fontWeight(.medium)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(entry.location(at: reading.date))
                    if let weather {
                        Text(weather.label).font(.caption)
                            .layoutPriority(1)
                            .help(weather.label)
                    }
                }
                .font(.body)
                .foregroundColor(.secondary)
                .lineLimit(1)
            }
            .padding(.leading, 6)
            Spacer()
            VStack(alignment: .trailing) {
                HStack(spacing: 0) {
                    Text(formattedTime())
                        .monospaced()
                        .font(.body)
                        .contentTransition(.numericText())
                }
                Text(reading.isValid ? ClockReading.offsetText(minutes: reading.minutes) : "")
                    .monospaced()
                    .font(.callout)
                    .foregroundColor(.gray)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isHovered ? scheme == .dark ? Color.white.opacity(0.1) : Color.white.opacity(0.6) : Color.clear)
        .cornerRadius(8)
        .onHover { isHovered in
            withAnimation(.easeInOut(duration: 0.1)) {
                self.isHovered = isHovered
            }
        }
        .accessibilityValue(reading.dayLabel ?? "")
        .onTapGesture {
            router.setActiveRoute(to: .editTimeZone(entryId: entry.id))
        }
    }

    private func formattedTime() -> String {
        guard reading.isValid else { return "—" }
        return TimeFormatting.shortTime(reading.date, timeZoneIdentifier: entry.timezoneIdentifier)
    }
}
