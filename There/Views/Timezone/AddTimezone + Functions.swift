import AppKit
import Foundation
import SwiftUI

extension AddTimezone {
    func saveEntry() {
        guard !isSaving, let selectedTimeZone, !city.isEmpty else { return }
        isSaving = true
        let draft = Entry(
            type: !countryEmoji.isEmpty && image == nil ? .place : .person,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            city: city,
            timezoneIdentifier: selectedTimeZone.identifier,
            flag: countryEmoji.isEmpty ? nil : countryEmoji
        )

        Task {
            defer { isSaving = false }
            do {
                let saved = try await database.saveEntry(draft, newPhoto: image)
                Analytics.capture("timezone_added")
                appState.highlightedEntry = saved.id
                router.cleanActiveRoute()
            } catch {
                appState.prompt = Prompt(title: "Couldn’t save this clock", message: error.localizedDescription)
            }
        }
    }
}
