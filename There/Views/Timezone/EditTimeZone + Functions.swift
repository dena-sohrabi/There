import AppKit
import Foundation
import SwiftUI

extension EditTimeZoneView {
    func saveEntry() {
        guard !isSaving, let entry, let selectedTimeZone, !city.isEmpty else { return }
        isSaving = true
        let photoChanged = image !== loadedImage
        let draft = Entry(
            id: entry.id,
            type: !countryEmoji.isEmpty && image == nil ? .place : .person,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            city: city,
            timezoneIdentifier: selectedTimeZone.identifier,
            flag: countryEmoji.isEmpty ? nil : countryEmoji,
            photoData: photoChanged ? nil : entry.photoData
        )

        Task {
            defer { isSaving = false }
            do {
                try await database.saveEntry(draft, newPhoto: photoChanged ? image : nil)
                Analytics.capture("timezone_edited")
                router.cleanActiveRoute()
            } catch {
                saveError = error.localizedDescription
            }
        }
    }
}
