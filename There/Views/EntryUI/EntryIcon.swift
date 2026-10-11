import CoreLocation
import SwiftUI

struct EntryIcon: View {
    let entry: Entry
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
        Group {
            if let data = entry.photoData, !data.isEmpty {
                photoIcon(data: data)
            } else if entry.flag != nil {
                placeIcon
            } else {
                defaultIcon
            }
        }
        .overlay(alignment: .bottomTrailing) {
            timeIcon
        }
        .onAppear {
            if entry.flag?.isEmpty ?? true {
                searchForFlag()
            }
        }
    }

    private var placeIcon: some View {
        Circle()
            .fill(backgroundColor)
            .frame(width: 45)
            .overlay {
                if let flag = entry.flag {
                    Text(flag)
                        .font(.largeTitle)
                } else {
                    Image(systemName: "clock")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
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

    private var timeIcon: some View {
        Image(entry.timeIcon)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 14, height: 14)
            .background(
                TransparentBackgroundView()
                    .frame(width: 18, height: 18)
                    .cornerRadius(50)
            )
            .padding(.bottom, 4)
            .padding(.trailing, -3)
    }

    /// Entries whose flag was already looked up since launch
    private static var flagLookups = Set<Int64>()

    func searchForFlag() {
        // Abbreviations and UTC offsets are not places, so they have no flag.
        // Look up everything else once: the row appears over and over.
        guard let entryId = entry.id,
              !TimeZoneSearchIndex.isAbbreviationOrOffset(entry.city),
              Self.flagLookups.insert(entryId).inserted else {
            return
        }

        let geocoder = CLGeocoder()
        geocoder.geocodeAddressString(entry.city) { placemarks, _ in
            if let placemark = placemarks?.first, placemark.timeZone != nil {
                let countryEmoji = Utils.shared.getCountryEmoji(for: placemark.isoCountryCode ?? "")
                Task {
                    do {
                        try await database.setFlag(countryEmoji.isEmpty ? "🌍" : countryEmoji, forEntryId: entryId)
                    } catch {
                        print("Can't find flag \(error)")
                    }
                }
            }
        }
    }
}
