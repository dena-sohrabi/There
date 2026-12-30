import AppKit
import Foundation
import GRDB
import Testing
@testable import There

struct AppDatabaseTests {
    let directory: URL
    let imageStore: ImageStore
    let database: AppDatabase

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        imageStore = ImageStore(directory: directory.appendingPathComponent("Photos", isDirectory: true), legacyDirectory: directory)
        database = try AppDatabase(DatabaseQueue(configuration: AppDatabase.makeConfiguration()), imageStore: imageStore)
    }

    private func makeImage(width: Int, height: Int) -> NSImage {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let image = NSImage(size: NSSize(width: width, height: height))
        image.addRepresentation(rep)
        return image
    }

    private func fileExists(_ reference: String) -> Bool {
        imageStore.url(for: reference).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    @Test func saveEntryInsertsAndUpdates() async throws {
        var entry = try await database.saveEntry(Entry(type: .place, name: "Office", city: "London", timezoneIdentifier: "Europe/London"))
        let id = try #require(entry.id)

        entry.name = "HQ"
        try await database.saveEntry(entry)

        let fetched = try await database.entry(id: id)
        #expect(fetched?.name == "HQ")
        #expect(try await database.reader.read { try Entry.fetchCount($0) } == 1)
    }

    @Test func migrationClearsOnlyGuessedFlags() async throws {
        let queue = try DatabaseQueue()
        let before = try AppDatabase(queue, imageStore: imageStore)
        for (city, zone, flag) in [("EST", "America/New_York", "🇦🇺"), ("UTC+5:30", "Asia/Kolkata", "🇺🇸"),
                                   ("London, United Kingdom", "Europe/London", "🇬🇧")] {
            try await before.saveEntry(Entry(type: .place, name: "", city: city, timezoneIdentifier: zone, flag: flag))
        }
        // Put the database back to how version 2.1 left it
        try await queue.write { try $0.execute(sql: "DELETE FROM grdb_migrations WHERE identifier = 'clear guessed flags'") }

        _ = try AppDatabase(queue, imageStore: imageStore)
        let flags = try await queue.read { try Entry.order(Entry.Columns.id).fetchAll($0).map(\.flag) }
        #expect(flags == [nil, nil, "🇬🇧"])

        // It runs once, so a flag picked afterwards stays
        var entry = try #require(try await before.entry(id: 1))
        entry.flag = "🇺🇸"
        try await before.saveEntry(entry)
        _ = try AppDatabase(queue, imageStore: imageStore)
        #expect(try await before.entry(id: 1)?.flag == "🇺🇸")
    }

    @Test func imageStoreDownscalesAndStoresFileName() throws {
        let reference = try imageStore.save(makeImage(width: 1024, height: 512))

        #expect(!reference.contains("/"))
        #expect(fileExists(reference))
        let image = try #require(imageStore.image(for: reference))
        #expect(Int(image.size.width) == ImageStore.maxPixelSize)
        #expect(Int(image.size.height) == ImageStore.maxPixelSize / 2)
    }

    @Test func imageStoreResolvesLegacyAbsoluteURLs() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("legacy.png")
        let rep = try #require(makeImage(width: 10, height: 10).representations.first as? NSBitmapImageRep)
        try #require(rep.representation(using: .png, properties: [:])).write(to: fileURL)

        // The file is still where the reference points
        #expect(imageStore.image(for: fileURL.absoluteString) != nil)

        // The container moved: only the file name still matches
        let moved = "file:///old/container/legacy.png"
        #expect(imageStore.url(for: moved)?.path == fileURL.path)

        imageStore.delete(moved)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func replacingPhotoDeletesPreviousFile() async throws {
        let first = try imageStore.save(makeImage(width: 20, height: 20))
        var entry = try await database.saveEntry(Entry(type: .person, name: "Dena", city: "Tehran", timezoneIdentifier: "Asia/Tehran", photoData: first))

        // Saving without changing the photo keeps the file
        entry.name = "Dena S"
        try await database.saveEntry(entry)
        #expect(fileExists(first))

        let second = try imageStore.save(makeImage(width: 20, height: 20))
        entry.photoData = second
        try await database.saveEntry(entry)
        #expect(!fileExists(first))
        #expect(fileExists(second))

        entry.photoData = nil
        try await database.saveEntry(entry)
        #expect(!fileExists(second))
    }

    @Test func deletingEntriesDeletesPhotos() async throws {
        let first = try imageStore.save(makeImage(width: 20, height: 20))
        let second = try imageStore.save(makeImage(width: 20, height: 20))
        let entry = try await database.saveEntry(Entry(type: .person, name: "A", city: "Paris", timezoneIdentifier: "Europe/Paris", photoData: first))
        try await database.saveEntry(Entry(type: .person, name: "B", city: "Tokyo", timezoneIdentifier: "Asia/Tokyo", photoData: second))

        try await database.deleteEntry(id: try #require(entry.id))
        #expect(!fileExists(first))
        #expect(fileExists(second))

        try await database.deleteAllEntries()
        #expect(!fileExists(second))
        #expect(try await database.reader.read { try Entry.fetchCount($0) } == 0)
    }

    @Test func setFlagUpdatesOnlyTheFlag() async throws {
        let entry = try await database.saveEntry(Entry(type: .person, name: "A", city: "Paris", timezoneIdentifier: "Europe/Paris"))
        let id = try #require(entry.id)

        try await database.setFlag("🇫🇷", forEntryId: id, matchingCity: entry.city)

        let fetched = try await database.entry(id: id)
        #expect(fetched?.flag == "🇫🇷")
        #expect(fetched?.name == "A")
    }
}

extension AppDatabaseTests {
    @Test func staleFlagDoesNotOverwriteNewCity() async throws {
        var entry = try await database.saveEntry(Entry(type: .place, name: "", city: "Paris", timezoneIdentifier: "Europe/Paris"))
        let id = try #require(entry.id)
        entry.city = "Tokyo"
        entry.timezoneIdentifier = "Asia/Tokyo"
        try await database.saveEntry(entry)
        try await database.setFlag("🇫🇷", forEntryId: id, matchingCity: "Paris")
        #expect(try await database.entry(id: id)?.flag == nil)
    }

    @Test func failedPhotoReplacementPreservesOldFileAndCleansNewOne() async throws {
        let original = try imageStore.save(makeImage(width: 16, height: 16))
        let entry = try await database.saveEntry(Entry(type: .person, name: "A", city: "Paris", timezoneIdentifier: "Europe/Paris", photoData: original))
        try await database.dbWriter.write { db in
            try db.execute(sql: "CREATE TRIGGER failUpdate BEFORE UPDATE ON entry BEGIN SELECT RAISE(ABORT, 'test'); END")
        }
        do {
            try await database.saveEntry(entry, newPhoto: makeImage(width: 24, height: 24))
            Issue.record("Expected a failed update")
        } catch is DatabaseError {}
        let folder = directory.appendingPathComponent("Photos")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [original])
        let id = try #require(entry.id)
        #expect(try await database.entry(id: id)?.photoData == original)
    }
}

extension AppDatabaseTests {
    @Test func photoCleanupStaysInsidePhotoStorage() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("keep.png")
        try Data([1]).write(to: file)
        let store = ImageStore(directory: directory.appendingPathComponent("Photos"), legacyDirectory: directory.appendingPathComponent("Legacy"))
        store.delete(file.absoluteString)
        store.delete("../keep.png")
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(store.url(for: "..") == nil)
        #expect(store.url(for: "db.sqlite") == nil)
    }
}
