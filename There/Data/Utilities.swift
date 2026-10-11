import Foundation
import SwiftUI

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
