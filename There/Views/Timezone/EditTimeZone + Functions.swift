import AppKit
import Foundation
import SwiftUI

extension EditTimeZoneView {
    func saveEntry() {
        guard let selectedTimeZone = selectedTimeZone, !city.isEmpty else {
            return
        }

        guard let entry = entry else {
            router.cleanActiveRoute()
            return
        }

        var photoData = entry.photoData
        if image !== loadedImage {
            if let image = image {
                do {
                    photoData = try database.imageStore.save(image)
                } catch {
                    print("Failed to save image: \(error)")
                }
            } else {
                photoData = nil
            }
        }

        let updatedEntry = Entry(
            id: entry.id,
            type: !countryEmoji.isEmpty && image == nil ? .place : .person,
            name: name,
            city: city,
            timezoneIdentifier: selectedTimeZone.identifier,
            flag: image == nil ? countryEmoji : nil,
            photoData: photoData
        )

        Task {
            do {
                try await database.saveEntry(updatedEntry)
                router.cleanActiveRoute()
            } catch {
                print("Failed to save entry \(error)")
            }
        }
    }
}
