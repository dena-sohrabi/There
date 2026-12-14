import Foundation

/// Formats times for display, reusing one formatter per time zone.
@MainActor
enum TimeFormatting {
    private static var formatters: [String: DateFormatter] = [:]
    private static var observers: [NSObjectProtocol] = []

    /// The hour and minute of the date in the system's 12 or 24-hour style.
    ///
    /// - Parameter timeZoneIdentifier: The time zone to show the date in.
    ///   The system time zone is used when nil or unknown.
    static func shortTime(_ date: Date, timeZoneIdentifier: String? = nil) -> String {
        formatter(timeZoneIdentifier: timeZoneIdentifier).string(from: date)
    }

    static func menuClock(_ date: Date, identifier: String) -> String? {
        guard !identifier.isEmpty, TimeZone(identifier: identifier) != nil else { return nil }
        return shortTime(date, timeZoneIdentifier: identifier)
    }

    static func eachMinute(_ update: (Date) -> Void) async {
        while !Task.isCancelled {
            let now = Date()
            update(now)
            let seconds = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
            do { try await Task.sleep(for: .seconds(60 - seconds)) } catch { return }
        }
    }

    private static func formatter(timeZoneIdentifier: String?) -> DateFormatter {
        observeSystemChangesIfNeeded()

        let key = timeZoneIdentifier ?? ""
        if let formatter = formatters[key] {
            return formatter
        }

        let formatter = DateFormatter()
        let locale = Locale.current
        formatter.locale = locale
        formatter.timeZone = timeZoneIdentifier.flatMap { TimeZone(identifier: $0) } ?? .current

        // Generate the best hour and minute format for the current locale
        if let formatString = DateFormatter.dateFormat(fromTemplate: "j:mm", options: 0, locale: locale) {
            formatter.dateFormat = formatString
        } else {
            formatter.timeStyle = .short
        }

        formatters[key] = formatter
        return formatter
    }

    /// Formatters capture the locale and system time zone, so drop them when
    /// either changes.
    private static func observeSystemChangesIfNeeded() {
        guard observers.isEmpty else { return }

        let names: [Notification.Name] = [NSLocale.currentLocaleDidChangeNotification, .NSSystemTimeZoneDidChange]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    formatters.removeAll()
                }
            }
        }
    }
}

/// All labels and sorting use the same instant, including during a DST transition.
struct ClockReading: Identifiable {
    let entry: Entry
    let date: Date
    let minutes: Int
    let period: DayPeriod
    let differentDay: Bool
    let isValid: Bool

    var id: Int64? { entry.id }

    init(entry: Entry, date: Date, localTimeZone: TimeZone = .current) {
        self.entry = entry
        self.date = date
        let difference = entry.timeDifference(at: date, localTimeZone: localTimeZone)
        minutes = difference.hours * 60 + difference.minutes
        period = difference.dayPeriod
        isValid = TimeZone(identifier: entry.timezoneIdentifier) != nil

        // Shift both wall clocks into UTC so an intervening DST change can't
        // move the comparison across midnight.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let here = date.addingTimeInterval(TimeInterval(localTimeZone.secondsFromGMT(for: date)))
        differentDay = !calendar.isDate(here, inSameDayAs: here.addingTimeInterval(TimeInterval(minutes * 60)))
    }

    // SwiftUI Text(date, format:) applies its environment time zone. Format
    // first so VoiceOver reports the date in the same zone as the time.
    var dayLabel: String? {
        guard differentDay, let zone = TimeZone(identifier: entry.timezoneIdentifier) else { return nil }
        return Date.FormatStyle(timeZone: zone).weekday().day().format(date)
    }

    static func sorted(_ entries: [Entry], at date: Date, order: SortOrder, layout: ClockLayout = ClockLayout()) -> [ClockReading] {
        let ranks = Dictionary(layout.order.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: min)
        return entries.map { ClockReading(entry: $0, date: date) }.sorted {
            if order == .manual {
                // Clocks added since the last move have no rank yet. Order
                // them by name below the placed ones so they don't shuffle.
                let lhs = $0.id.flatMap { ranks[$0] } ?? .max, rhs = $1.id.flatMap { ranks[$0] } ?? .max
                if lhs != rhs { return lhs < rhs }
                return $0.entry.displayName.localizedCaseInsensitiveCompare($1.entry.displayName) == .orderedAscending
            }
            if $0.isValid != $1.isValid { return $0.isValid }
            if $0.minutes != $1.minutes {
                return order == .timeAscending ? $0.minutes < $1.minutes : $0.minutes > $1.minutes
            }
            return $0.entry.displayName.localizedCaseInsensitiveCompare($1.entry.displayName) == .orderedAscending
        }
    }

    static func offsetText(minutes: Int) -> String {
        guard minutes != 0 else { return "same time" }
        // Retain the original format, adding precision for quarter-hour zones.
        return String(format: minutes % 30 == 0 ? "%+.1f hrs" : "%+.2f hrs", Double(minutes) / 60)
    }
}

struct ClockLayout: Codable, Equatable {
    var groups: [Int64: String] = [:]
    var order: [Int64] = []

    var names: [String] {
        Set(groups.values).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func sections(_ readings: [ClockReading]) -> [(name: String, clocks: [ClockReading])] {
        let grouped = Dictionary(grouping: readings) { reading in
            reading.id.flatMap { groups[$0] } ?? ""
        }
        return (names + [""]).compactMap { name in grouped[name].map { (name, $0) } }
    }

    mutating func move(_ id: Int64, by step: Int, in readings: [ClockReading]) {
        var ids = readings.compactMap(\.id)
        let peers = ids.indices.filter { groups[ids[$0]] == groups[id] }
        guard let index = peers.firstIndex(where: { ids[$0] == id }), peers.indices.contains(index + step) else { return }
        ids.swapAt(peers[index], peers[index + step])
        order = ids
    }

    mutating func retain(_ ids: Set<Int64>) {
        groups = groups.filter { ids.contains($0.key) }
        order.removeAll { !ids.contains($0) }
    }
}
