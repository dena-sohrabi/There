import SwiftUI

enum MenuClockZones {
    static func shortcuts(entries: [Entry], selected: String, local: TimeZone = .current) -> [String] {
        var identifiers = Set(entries.map(\.timezoneIdentifier))
        identifiers.insert(local.identifier)
        identifiers.insert(selected)
        identifiers.remove("Etc/UTC")
        return identifiers.filter { !$0.isEmpty && TimeZone(identifier: $0) != nil }.sorted()
    }

    /// "Los Angeles", "UTC+5:45" or "Dublin (This Mac)" instead of a raw identifier.
    static func label(for identifier: String, local: TimeZone = .current) -> String {
        guard let zone = TimeZone(identifier: identifier) else { return identifier }
        var label: String
        if ["Etc/UTC", "UTC", "GMT", "Etc/GMT"].contains(identifier) {
            label = "UTC"
        } else if identifier.hasPrefix("GMT") || identifier.hasPrefix("Etc/") {
            label = TimeZoneSearchIndex.offsetTitle(minutes: zone.secondsFromGMT() / 60)
        } else {
            label = identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? identifier
        }
        if identifier == local.identifier { label += " (This Mac)" }
        return label
    }
}

struct MenuClockZoneSearch: View {
    @Binding var isPresented: Bool
    @Binding var selection: String
    @StateObject private var search = SearchCompleter(browseAllZones: true)

    var body: some View {
        CitySearchResults(
            searchCompleter: search,
            isShowingPopover: $isPresented,
            selectedCity: .constant(""),
            selectedTimezone: .constant(nil),
            countryEmoji: .constant(""),
            onZoneSelected: { selection = $0.identifier }
        )
        .onDisappear { search.cancel() }
    }
}
