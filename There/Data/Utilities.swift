import Foundation
import SwiftUI

/// A flag that can be picked for a clock. Flags are system emoji, so no
/// images ship with the app.
struct CountryFlag: Identifiable {
    let id: String
    let name: String
    let emoji: String

    /// Every region with a flag, sorted by name in the user's language.
    static let all: [CountryFlag] = Locale.Region.isoRegions
        .map(\.identifier)
        // The eurozone and Outlying Oceania have codes but no flag emoji.
        .filter { $0.count == 2 && !["EZ", "QO"].contains($0) }
        .compactMap { code in
            let emoji = Utils.shared.getCountryEmoji(for: code)
            guard !emoji.isEmpty, let name = Locale.current.localizedString(forRegionCode: code) else { return nil }
            return CountryFlag(id: code, name: name, emoji: emoji)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

    /// Flags matching a country name or an exact two-letter code.
    static func matching(_ query: String) -> [CountryFlag] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return all }
        let exact = all.filter { $0.id.caseInsensitiveCompare(query) == .orderedSame }
        return exact + all.filter { flag in
            flag.name.localizedStandardContains(query) && !exact.contains { $0.id == flag.id }
        }
    }
}

class Utils {
    public static let shared = Utils()
    func selectPhoto() -> NSImage? {
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.jpeg, .png]
        openPanel.allowsMultipleSelection = false
        openPanel.prompt = "Select Image"
        if openPanel.runModal() == .OK, let url = openPanel.url {
            return NSImage(contentsOf: url)
        } else {
            return nil
        }
    }

    /// Converts a two-letter country code to its corresponding emoji flag.
    ///
    /// - Parameter countryCode: ISO 3166-1 alpha-2 country code.
    /// - Returns: Emoji representation of the country's flag, or an empty
    ///   string when the code is not two letters.
    func getCountryEmoji(for countryCode: String) -> String {
        // Unicode offset for Regional Indicator Symbols
        let base: UInt32 = 127397

        let letters = countryCode.uppercased().unicodeScalars
        guard letters.count == 2, letters.allSatisfy({ ("A" ... "Z").contains($0) }) else {
            return ""
        }

        // Convert each letter to its corresponding Regional Indicator Symbol
        return letters.compactMap { UnicodeScalar(base + $0.value) }.map { String($0) }.joined()
    }
}
