import Foundation
import MapKit

// MARK: - Local search index

/// A zone known by its abbreviation, such as EST/EDT.
struct ZoneAbbreviation {
    let standard: String
    /// Nil when the zone doesn't observe daylight saving time
    let daylight: String?
    let fullName: String
    let identifier: String

    init(_ standard: String, _ daylight: String?, _ fullName: String, _ identifier: String) {
        self.standard = standard
        self.daylight = daylight
        self.fullName = fullName
        self.identifier = identifier
    }

    /// The label for the whole year, such as "EST/EDT".
    var title: String {
        [standard, daylight].compactMap { $0 }.joined(separator: "/")
    }

    /// The abbreviation in effect at the date, such as "EDT" in July.
    func label(at date: Date) -> String {
        guard let daylight, TimeZone(identifier: identifier)?.isDaylightSavingTime(for: date) == true else {
            return standard
        }
        return daylight
    }

    /// Clocks saved by earlier versions hold one half of the pair.
    func matches(_ text: String) -> Bool {
        text == title || text == standard || text == daylight
    }
}

/// Time zones that can be found without a network request.
enum TimeZoneSearchIndex {
    static let abbreviations = [
        // North America
        ZoneAbbreviation("EST", "EDT", "Eastern Time", "America/New_York"),
        ZoneAbbreviation("CST", "CDT", "Central Time", "America/Chicago"),
        ZoneAbbreviation("MST", "MDT", "Mountain Time", "America/Denver"),
        ZoneAbbreviation("PST", "PDT", "Pacific Time", "America/Los_Angeles"),
        ZoneAbbreviation("AKST", "AKDT", "Alaska Time", "America/Anchorage"),
        ZoneAbbreviation("HST", nil, "Hawaii Standard Time", "Pacific/Honolulu"),

        // Europe
        ZoneAbbreviation("GMT", nil, "Greenwich Mean Time", "Etc/GMT"),
        ZoneAbbreviation("GMT", "BST", "UK Time", "Europe/London"),
        ZoneAbbreviation("CET", "CEST", "Central European Time", "Europe/Paris"),

        // Asia
        ZoneAbbreviation("IST", nil, "India Standard Time", "Asia/Kolkata"),
        ZoneAbbreviation("JST", nil, "Japan Standard Time", "Asia/Tokyo"),

        // Australia
        ZoneAbbreviation("AEST", "AEDT", "Australian Eastern Time", "Australia/Sydney"),

        // Coordinated Universal Time
        ZoneAbbreviation("UTC", nil, "Coordinated Universal Time", "Etc/UTC"),
    ]

    // Fixed offsets must stay fixed even if a country changes its DST rules.
    static let utcOffsets: [(offset: String, identifier: String)] = {
        let fractions = [-570, -210, 210, 270, 330, 345, 390, 525, 570, 630, 765]
        let minutes = (-12...14).map { $0 * 60 } + fractions
        return minutes.sorted().compactMap { value in
            guard let zone = TimeZone(secondsFromGMT: value * 60) else { return nil }
            let sign = value < 0 ? "-" : "+"
            let remainder = abs(value) % 60
            let suffix = remainder == 0 ? "" : String(format: ":%02d", remainder)
            return ("UTC\(sign)\(abs(value) / 60)\(suffix)", zone.identifier)
        }
    }()

    private static let identifierResultLimit = 15

    /// Known "Region/City" identifiers, lowercased once for matching.
    private static let identifiers: [(searchText: String, result: TimeZoneSearchResult)] =
        TimeZone.knownTimeZoneIdentifiers.compactMap { identifier in
            guard let result = TimeZoneSearchResult(timeZoneIdentifier: identifier) else {
                return nil
            }
            let lowered = identifier.lowercased()
            let name = TimeZone(identifier: identifier)?.localizedName(for: .standard, locale: Locale(identifier: "en")) ?? ""
            return (lowered + "\n" + lowered.replacingOccurrences(of: "_", with: " ") + "\n" + name.lowercased(), result)
        }

    /// Whether the text is one of the abbreviations or UTC offsets, which
    /// have no place (and so no country) behind them.
    static func isAbbreviationOrOffset(_ text: String) -> Bool {
        abbreviations.contains { $0.matches(text) } || utcOffsets.contains { $0.offset == text }
    }

    /// The abbreviation a clock was saved with, or nil for places and offsets.
    static func abbreviation(savedAs text: String, identifier: String) -> ZoneAbbreviation? {
        abbreviations.first { $0.identifier == identifier && $0.matches(text) }
    }

    /// Abbreviation, UTC offset and identifier matches for the query.
    static func results(for query: String) -> [TimeZoneSearchResult] {
        var loweredQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .folding(options: .diacriticInsensitive, locale: nil)
        if loweredQuery.hasPrefix("utc") || loweredQuery.hasPrefix("gmt") {
            let suffix = loweredQuery.dropFirst(3).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "−", with: "-")
            if suffix.first == "+" || suffix.first == "-" {
                loweredQuery = "utc" + suffix
                if loweredQuery.dropFirst(4).count > 1, loweredQuery.dropFirst(4).first == "0",
                   loweredQuery.dropFirst(5).first?.isNumber == true {
                    loweredQuery.remove(at: loweredQuery.index(loweredQuery.startIndex, offsetBy: 4))
                }
                if loweredQuery.hasSuffix(":00") { loweredQuery.removeLast(3) }
            }
        }
        guard !loweredQuery.isEmpty else {
            return []
        }

        var results = abbreviations
            .filter { $0.title.lowercased().contains(loweredQuery) }
            .map { TimeZoneSearchResult(title: $0.title, subtitle: $0.fullName, identifier: $0.identifier, type: .abbreviation) }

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

        // Pressing Return accepts the first item. UTC-1 must precede UTC-12.
        // Either half of a pair counts, so "est" finds EST/EDT before AEST/AEDT.
        let exactIndex = results.firstIndex { $0.title.lowercased() == loweredQuery }
            ?? results.firstIndex { result in
                result.type == .abbreviation
                    && result.title.lowercased().split(separator: "/").contains { $0 == loweredQuery }
            }
        if let index = exactIndex, index > 0 {
            let exact = results.remove(at: index)
            results.insert(exact, at: 0)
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

    var locationName: String {
        guard type == .city, !subtitle.isEmpty, subtitle != title else { return title }
        return "\(title), \(subtitle)"
    }

    init(mapItem: MKMapItem) {
        let placemark = mapItem.placemark
        self.init(
            title: placemark.locality ?? placemark.name ?? "",
            subtitle: placemark.country ?? "",
            identifier: (mapItem.timeZone ?? placemark.timeZone)?.identifier,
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
        let matches = try? await CLGeocoder().reverseGeocodeLocation(location)
        return matches?.first?.timeZone
    }
}

// MARK: - Search completer

@MainActor
final class SearchCompleter: ObservableObject {
    @Published private(set) var isSearching = false
    @Published private(set) var results: [TimeZoneSearchResult] = []
    @Published var queryFragment: String = "" {
        didSet {
            updateResults(for: queryFragment)
        }
    }

    private let timeZoneSearchCompiler = TimeZoneSearchCompiler()
    private let defaultResults: [TimeZoneSearchResult]
    private var searchTask: Task<Void, Never>?

    init(browseAllZones: Bool = false) {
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

        let identifiers = browseAllZones ? defaults + TimeZone.knownTimeZoneIdentifiers : defaults
        defaultResults = Self.uniqued(identifiers.compactMap(TimeZoneSearchResult.init(timeZoneIdentifier:)))
        results = defaultResults
    }

    func cancel() {
        searchTask?.cancel()
        timeZoneSearchCompiler.cancel()
        isSearching = false
    }

    private func updateResults(for query: String) {
        cancel()
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            results = defaultResults
            return
        }

        let localResults = TimeZoneSearchIndex.results(for: trimmedQuery)
        results = localResults
        if localResults.first?.type == .utcOffset { return }

        isSearching = true
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self else { return }
            let mapResults = await self.timeZoneSearchCompiler.mapResults(for: trimmedQuery)
            guard !Task.isCancelled else { return }
            self.results = Self.uniqued(localResults + mapResults.filter { !$0.title.isEmpty })
            self.isSearching = false
        }
    }

    private static func uniqued(_ results: [TimeZoneSearchResult]) -> [TimeZoneSearchResult] {
        var seen = Set<String>()
        return results.filter { seen.insert($0.id).inserted }
    }
}
