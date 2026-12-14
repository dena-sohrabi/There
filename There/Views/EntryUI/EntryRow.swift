import SwiftUI

struct EntryRow: View {
    let reading: ClockReading
    let weather: WeatherSummary?
    var highlighted = false
    private var entry: Entry { reading.entry }
    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var router: Router
    @AppStorage(TemperatureUnit.storageKey) private var temperatureUnit = TemperatureUnit.automatic

    var body: some View {
        HStack {
            EntryIcon(entry: entry, period: reading.period)
            VStack(alignment: .leading) {
                Text(entry.displayName)
                    .font(.title3)
                    .fontWeight(.medium)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    // The flag already shows the country, so weather gets its room.
                    Text(weather == nil ? entry.city : Self.place(entry.city))
                        .help(entry.city)
                    if let weather {
                        let label = weather.label(in: temperatureUnit)
                        Text(label).font(.caption)
                            .layoutPriority(1)
                            .help(label)
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: weather)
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
        .background(background)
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

    private var background: Color {
        if highlighted { return Color.accentColor.opacity(0.2) }
        guard isHovered else { return .clear }
        return scheme == .dark ? Color.white.opacity(0.1) : Color.white.opacity(0.6)
    }

    /// "San Francisco" from "San Francisco, United States".
    nonisolated static func place(_ city: String) -> String {
        let first = city.split(separator: ",", maxSplits: 1).first.map(String.init) ?? city
        let trimmed = first.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? city : trimmed
    }

    private func formattedTime() -> String {
        guard reading.isValid else { return "—" }
        return TimeFormatting.shortTime(reading.date, timeZoneIdentifier: entry.timezoneIdentifier)
    }
}
