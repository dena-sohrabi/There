import Foundation
import MapKit

// MARK: - Local search index

/// Time zones that can be found without a network request.
enum TimeZoneSearchIndex {
    static let abbreviations: [(abbreviation: String, fullName: String, identifier: String)] = [
        // North America
        ("EST", "Eastern Standard Time", "America/New_York"),
        ("EDT", "Eastern Daylight Time", "America/New_York"),
        ("CST", "Central Standard Time", "America/Chicago"),
        ("CDT", "Central Daylight Time", "America/Chicago"),
        ("MST", "Mountain Standard Time", "America/Denver"),
        ("MDT", "Mountain Daylight Time", "America/Denver"),
        ("PST", "Pacific Standard Time", "America/Los_Angeles"),
        ("PDT", "Pacific Daylight Time", "America/Los_Angeles"),
        ("AKST", "Alaska Standard Time", "America/Anchorage"),
        ("AKDT", "Alaska Daylight Time", "America/Anchorage"),
        ("HST", "Hawaii Standard Time", "Pacific/Honolulu"),

        // Europe
        ("GMT", "Greenwich Mean Time", "Etc/GMT"),
        ("BST", "British Summer Time", "Europe/London"),
        ("CET", "Central European Time", "Europe/Paris"),
        ("CEST", "Central European Summer Time", "Europe/Paris"),

        // Asia
        ("IST", "India Standard Time", "Asia/Kolkata"),
        ("JST", "Japan Standard Time", "Asia/Tokyo"),

        // Australia
        ("AEST", "Australian Eastern Standard Time", "Australia/Sydney"),
        ("AEDT", "Australian Eastern Daylight Time", "Australia/Sydney"),

        // Coordinated Universal Time
        ("UTC", "Coordinated Universal Time", "Etc/UTC"),
    ]

    static let utcOffsets: [(offset: String, identifier: String)] = [
        ("UTC+0", "Etc/GMT"),
        ("UTC-1", "Etc/GMT+1"),
        ("UTC-2", "Etc/GMT+2"),
        ("UTC-3", "Etc/GMT+3"),
        ("UTC-4", "Etc/GMT+4"),
        ("UTC-5", "Etc/GMT+5"),
        ("UTC-6", "Etc/GMT+6"),
        ("UTC-7", "Etc/GMT+7"),
        ("UTC-8", "Etc/GMT+8"),
        ("UTC-9", "Etc/GMT+9"),
        ("UTC-10", "Etc/GMT+10"),
        ("UTC-11", "Etc/GMT+11"),
        ("UTC-12", "Etc/GMT+12"),
        ("UTC+1", "Etc/GMT-1"),
        ("UTC+2", "Etc/GMT-2"),
        ("UTC+3", "Etc/GMT-3"),
        ("UTC+4", "Etc/GMT-4"),
        ("UTC+5", "Etc/GMT-5"),
        ("UTC+5:30", "Asia/Kolkata"),
        ("UTC+6", "Etc/GMT-6"),
        ("UTC+7", "Etc/GMT-7"),
        ("UTC+8", "Etc/GMT-8"),
        ("UTC+9", "Etc/GMT-9"),
        ("UTC+10", "Etc/GMT-10"),
        ("UTC+11", "Etc/GMT-11"),
        ("UTC+12", "Etc/GMT-12"),
        ("UTC+13", "Pacific/Apia"),
        ("UTC+14", "Pacific/Kiritimati"),
    ]

    private static let identifierResultLimit = 15

    /// Known "Region/City" identifiers, lowercased once for matching.
    private static let identifiers: [(searchText: String, result: TimeZoneSearchResult)] =
        TimeZone.knownTimeZoneIdentifiers.compactMap { identifier in
            guard let result = TimeZoneSearchResult(timeZoneIdentifier: identifier) else {
                return nil
            }
            let lowered = identifier.lowercased()
            return (lowered + "\n" + lowered.replacingOccurrences(of: "_", with: " "), result)
        }

    /// Whether the text is one of the abbreviations or UTC offsets, which
    /// have no place (and so no country) behind them.
    static func isAbbreviationOrOffset(_ text: String) -> Bool {
        abbreviations.contains { $0.abbreviation == text } || utcOffsets.contains { $0.offset == text }
    }

    /// Abbreviation, UTC offset and identifier matches for the query.
    static func results(for query: String) -> [TimeZoneSearchResult] {
        let loweredQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !loweredQuery.isEmpty else {
            return []
        }

        var results = abbreviations
            .filter { $0.abbreviation.lowercased().contains(loweredQuery) }
            .map { TimeZoneSearchResult(title: $0.abbreviation, subtitle: $0.fullName, identifier: $0.identifier, type: .abbreviation) }

        results += utcOffsets
            .filter { $0.offset.lowercased().contains(loweredQuery) }
            .map { TimeZoneSearchResult(title: $0.offset, subtitle: "Coordinated Universal Time Offset", identifier: $0.identifier, type: .utcOffset) }

        var identifierMatches = 0
        for (searchText, result) in identifiers where searchText.contains(loweredQuery) {
            results.append(result)
            identifierMatches += 1
            if identifierMatches == identifierResultLimit {
                break
            }
        }

        return results
    }
}

// MARK: - Map search

@MainActor
final class TimeZoneSearchCompiler {
    private var activeSearch: MKLocalSearch?

    func cancel() {
        activeSearch?.cancel()
        activeSearch = nil
    }

    /// Cities matching the query, from Apple Maps.
    func mapResults(for query: String) async -> [TimeZoneSearchResult] {
        cancel()

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .address

        let search = MKLocalSearch(request: request)
        activeSearch = search

        let mapItems: [MKMapItem] = await withCheckedContinuation { continuation in
            search.start { response, _ in
                continuation.resume(returning: response?.mapItems ?? [])
            }
        }

        if activeSearch === search {
            activeSearch = nil
        }
        return mapItems.map(TimeZoneSearchResult.init(mapItem:))
    }
}

// MARK: - Search result

struct TimeZoneSearchResult: Identifiable, Equatable {
    let title: String
    let subtitle: String
    let identifier: String?
    let type: TimeZoneSearchResultType
    /// ISO 3166-1 alpha-2 country code, when the result is a known place
    let countryCode: String?
    let region: CLRegion?
    let coordinate: CLLocation?

    /// Stable across searches, so lists can tell which rows changed
    var id: String {
        "\(type)|\(title)|\(subtitle)|\(identifier ?? "")"
    }

    init(title: String, subtitle: String, identifier: String?, type: TimeZoneSearchResultType, countryCode: String? = nil, region: CLRegion? = nil, coordinate: CLLocation? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.identifier = identifier
        self.type = type
        self.countryCode = countryCode
        self.region = region
        self.coordinate = coordinate
    }

    /// A result for a "Region/City" time zone identifier.
    init?(timeZoneIdentifier identifier: String) {
        let components = identifier.split(separator: "/")
        guard components.count >= 2, let location = components.last, let region = components.first else {
            return nil
        }
        self.init(title: location.replacingOccurrences(of: "_", with: " "), subtitle: String(region), identifier: identifier, type: .city)
    }

    init(mapItem: MKMapItem) {
        let placemark = mapItem.placemark
        self.init(
            title: placemark.locality ?? placemark.name ?? "",
            subtitle: placemark.country ?? "",
            identifier: placemark.timeZone?.identifier,
            type: .city,
            countryCode: placemark.isoCountryCode,
            region: placemark.region,
            coordinate: placemark.location
        )
    }

    static func == (lhs: TimeZoneSearchResult, rhs: TimeZoneSearchResult) -> Bool {
        lhs.id == rhs.id && lhs.countryCode == rhs.countryCode && lhs.region == rhs.region
    }

    func getTimeZone() async -> TimeZone? {
        if let timeZone = identifier.flatMap({ TimeZone(identifier: $0) }) {
            return timeZone
        }

        switch type {
        case .city:
            if let coordinate = coordinate {
                return await TimeZone.timeZone(for: coordinate)
            }
            if let region = region as? CLCircularRegion {
                let location = CLLocation(latitude: region.center.latitude, longitude: region.center.longitude)
                return await TimeZone.timeZone(for: location)
            }
            return nil
        case .abbreviation, .utcOffset:
            return nil
        }
    }
}

enum TimeZoneSearchResultType {
    case city
    case abbreviation
    case utcOffset
}

extension TimeZone {
    static func timeZone(for location: CLLocation) async -> TimeZone? {
           let geocoder = CLGeocoder()
           do {
               let placemarks = try await geocoder.reverseGeocodeLocation(location)
               return placemarks.first?.timeZone
           } catch {
               print("Geocoding error: \(error.localizedDescription)")
               return nil
           }
       }
}

// MARK: - Search completer

@MainActor
final class SearchCompleter: ObservableObject {
    @Published var results: [TimeZoneSearchResult] = []
    @Published var queryFragment: String = "" {
        didSet {
            updateResults(for: queryFragment)
        }
    }

    private let timeZoneSearchCompiler = TimeZoneSearchCompiler()
    private let defaultResults: [TimeZoneSearchResult]
    private var searchTask: Task<Void, Never>?

    init() {
        let defaults = [
            TimeZone.current.identifier,
            "Etc/UTC",
            "Europe/London",
            "Europe/Paris",
            "America/New_York",
            "America/Chicago",
            "America/Denver",
            "America/Los_Angeles",
            "Asia/Tokyo",
            "Asia/Kolkata",
            "Australia/Sydney",
        ]

        defaultResults = Self.uniqued(defaults.compactMap(TimeZoneSearchResult.init(timeZoneIdentifier:)))
        results = defaultResults
    }

    private func updateResults(for query: String) {
        searchTask?.cancel()
        timeZoneSearchCompiler.cancel()

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            results = defaultResults
            return
        }

        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self else { return }

            // Local matches need no network, so show them right away
            let localResults = TimeZoneSearchIndex.results(for: trimmedQuery)
            if !localResults.isEmpty {
                self.results = localResults
            }

            let mapResults = await self.timeZoneSearchCompiler.mapResults(for: trimmedQuery)
            guard !Task.isCancelled else { return }
            self.results = Self.uniqued(localResults + mapResults)
        }
    }

    private static func uniqued(_ results: [TimeZoneSearchResult]) -> [TimeZoneSearchResult] {
        var seen = Set<String>()
        return results.filter { seen.insert($0.id).inserted }
    }
}
