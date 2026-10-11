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
