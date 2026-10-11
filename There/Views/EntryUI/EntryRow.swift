import SwiftUI

struct EntryRow: View {
    let entry: Entry
    let currentDate: Date
    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var router: Router
    @Binding var timeOffset: Double

    var body: some View {
        HStack {
            EntryIcon(entry: entry)
            VStack(alignment: .leading) {
                Text(entry.name.isEmpty ? entry.city : entry.name)
                    .font(.title3)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Text(entry.city)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(.leading, 6)
            Spacer()
            VStack(alignment: .trailing) {
                HStack(spacing: 0) {
                    Text(formattedTime(timeZoneIdentifier: entry.timezoneIdentifier))
                        .monospaced()
                        .font(.body)
                        .contentTransition(.numericText())
                }
                Text(formatTimeDifference())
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
        .onTapGesture {
            router.setActiveRoute(to: .editTimeZone(entryId: entry.id))
        }
    }

    private func formattedTime(timeZoneIdentifier: String) -> String {
        let offsetDate = currentDate.addingTimeInterval(timeOffset * 3600)
        return TimeFormatting.shortTime(offsetDate, timeZoneIdentifier: timeZoneIdentifier)
    }

    private func formatTimeDifference() -> String {
        Self.timeDifferenceText(minutes: entry.timeDifferenceMinutes(at: currentDate))
    }

    static func timeDifferenceText(minutes: Int) -> String {
        if minutes == 0 {
            return "same time"
        }

        return String(format: "%+.1f hrs", Double(minutes) / 60.0)
    }
}
