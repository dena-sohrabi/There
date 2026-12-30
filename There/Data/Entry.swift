import Foundation
import GRDB
import SwiftUI

enum EntryType: String, Codable {
    case place
    case person
}

enum DayPeriod: String, CaseIterable {
    case earlyMorning = "early-morning"
    case lateMorning = "late-morning"
    case earlyAfternoon = "early-afternoon"
    case lateAfternoon = "late-afternoon"
    case earlyEvening = "early-evening"
    case evening
    case night
}

struct Entry: Codable, Equatable, Identifiable, FetchableRecord, PersistableRecord {
    var id: Int64?
    var type: EntryType
    var name: String
    var city: String
    var timezoneIdentifier: String
    var flag: String?
    var photoData: String?

    enum Columns: String, ColumnExpression {
        case id, type, name, city, timezoneIdentifier, flag, photoData
    }

    init(id: Int64? = nil, type: EntryType, name: String, city: String, timezoneIdentifier: String, flag: String? = nil, photoData: String? = nil) {
        self.id = id
        self.type = type
        self.name = name
        self.city = city
        self.timezoneIdentifier = timezoneIdentifier
        self.flag = flag
        self.photoData = photoData
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case id, type, name, city, timezoneIdentifier, flag, photoData
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? location : trimmed
    }

    private var zoneAbbreviation: ZoneAbbreviation? {
        TimeZoneSearchIndex.abbreviation(savedAs: city, identifier: timezoneIdentifier)
    }

    /// The saved place, or both abbreviations of a zone, such as "EST/EDT".
    var location: String {
        zoneAbbreviation?.title ?? city
    }

    /// The saved place, or the zone abbreviation in effect at the date.
    func location(at date: Date) -> String {
        zoneAbbreviation?.label(at: date) ?? city
    }

    func timeDifference(at date: Date, localTimeZone: TimeZone = .current) -> (hours: Int, minutes: Int, dayPeriod: DayPeriod) {
        let calendar = Calendar.current

        guard let entryTimeZone = TimeZone(identifier: timezoneIdentifier) else {
            return (0, 0, .night)
        }

        let differenceInSeconds = entryTimeZone.secondsFromGMT(for: date) - localTimeZone.secondsFromGMT(for: date)
        let hours = differenceInSeconds / 3600
        let minutes = (differenceInSeconds % 3600) / 60
        let entryHour = calendar.dateComponents(in: entryTimeZone, from: date).hour ?? 0

        return (hours, minutes, Self.dayPeriod(for: entryHour))
    }

    func timeDifferenceMinutes(at date: Date, localTimeZone: TimeZone = .current) -> Int {
        guard let entryTimeZone = TimeZone(identifier: timezoneIdentifier) else {
            return 0
        }

        return (entryTimeZone.secondsFromGMT(for: date) - localTimeZone.secondsFromGMT(for: date)) / 60
    }

    private static func dayPeriod(for hour: Int) -> DayPeriod {
        switch hour {
        case 5 ..< 8:
            return .earlyMorning
        case 8 ..< 12:
            return .lateMorning
        case 12 ..< 15:
            return .earlyAfternoon
        case 15 ..< 17:
            return .lateAfternoon
        case 17 ..< 19:
            return .earlyEvening
        case 19 ..< 22:
            return .evening
        default:
            return .night
        }
    }
}
