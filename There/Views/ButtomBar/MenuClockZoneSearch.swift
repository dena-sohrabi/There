import SwiftUI

enum MenuClockZones {
    static func shortcuts(entries: [Entry], selected: String, local: TimeZone = .current) -> [String] {
        var identifiers = Set(entries.map(\.timezoneIdentifier))
        identifiers.insert(local.identifier)
        identifiers.insert(selected)
        identifiers.remove("Etc/UTC")
        return identifiers.filter { !$0.isEmpty && TimeZone(identifier: $0) != nil }.sorted()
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
