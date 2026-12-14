import CoreLocation
import SwiftUI

struct EntryIcon: View {
    let entry: Entry
    let period: DayPeriod
    @Environment(\.colorScheme) var scheme
    @Environment(\.database) var database

    var backgroundColor: Color {
        if scheme == .dark {
            return Color(NSColor.darkGray)
        } else {
            return Color.white.opacity(0.6)
        }
    }

    var body: some View {
        ZStack {
            if let data = entry.photoData, !data.isEmpty {
                photoIcon(data: data)
            } else {
                defaultIcon
            }
        }
        .frame(width: 45, height: 45)
        .mask {
            Rectangle()
                .overlay(alignment: .bottomTrailing) {
                    Circle()
                        .frame(width: 19, height: 19)
                        .offset(x: 5.5, y: -1.5)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
        }
        .overlay(alignment: .bottomTrailing) {
            Image(period.rawValue)
                .resizable()
                .scaledToFit()
                .frame(width: 14, height: 14)
                .clipShape(Circle())
                .offset(x: 3, y: -4)
                .accessibilityHidden(true)
        }
        .onAppear {
            if entry.photoData == nil && (entry.flag?.isEmpty ?? true) {
                searchForFlag()
            }
        }
    }

    private func photoIcon(data: String) -> some View {
        Group {
            if let image = database.imageStore.image(for: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 45, height: 45)
                    .clipShape(Circle())
            } else {
                defaultIcon
            }
        }
    }

    private var defaultIcon: some View {
        Circle()
            .fill(backgroundColor)
            .frame(width: 45)
            .overlay {
                if let flag = entry.flag, !flag.isEmpty {
                    Text(flag)
                        .font(.largeTitle)
                } else {
                    Image(systemName: "clock")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                }
            }
    }

    /// Entries whose flag was already looked up since launch
    private static var flagLookups: [Int64: String] = [:]

    func searchForFlag() {
        // Abbreviations and UTC offsets are not places, so they have no flag.
        // Look up everything else once: the row appears over and over.
        guard let entryId = entry.id,
              !TimeZoneSearchIndex.isAbbreviationOrOffset(entry.city),
              !entry.timezoneIdentifier.hasPrefix("Etc/"),
              Self.flagLookups[entryId] != entry.city else {
            return
        }

        Self.flagLookups[entryId] = entry.city
        let geocoder = CLGeocoder()
        geocoder.geocodeAddressString(entry.city) { placemarks, _ in
            // Compare rules, not names, so Europe/Kiev still matches Europe/Kyiv.
            if let expected = TimeZone(identifier: entry.timezoneIdentifier),
               let placemark = placemarks?.first(where: { $0.timeZone?.hasSameRules(as: expected) == true }) {
                let countryEmoji = Utils.shared.getCountryEmoji(for: placemark.isoCountryCode ?? "")
                Task {
                    do {
                        try await database.setFlag(countryEmoji.isEmpty ? "🌍" : countryEmoji, forEntryId: entryId, matchingCity: entry.city)
                    } catch {
                        print("Can't find flag \(error)")
                    }
                }
            }
        }
    }
}
