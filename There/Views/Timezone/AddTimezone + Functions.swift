import AppKit
import Foundation
import SwiftUI

extension AddTimezone {
    func saveEntry() {
        guard let selectedTimeZone = selectedTimeZone, !city.isEmpty else {
            return
        }

        let entry = Entry(
            type: !countryEmoji.isEmpty && image == nil ? .place : .person,
            name: name,
            city: city,
            timezoneIdentifier: selectedTimeZone.identifier,
            flag: image == nil ? countryEmoji : nil,
            photoData: image.flatMap(storeImage)
        )

        Task {
            do {
                try await database.saveEntry(entry)
                router.cleanActiveRoute()
                resetForm()
            } catch {
                print("Failed to save entry \(error)")
            }
        }
    }

    private func storeImage(_ image: NSImage) -> String? {
        do {
            return try database.imageStore.save(image)
        } catch {
            print("Failed to save image: \(error)")
            return nil
        }
    }

    private func resetForm() {
        image = nil
        name = ""
        city = ""
        isShowingPopover = false
        countryEmoji = ""
        selectedTimeZone = nil
    }
}
