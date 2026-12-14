import AppKit
import Foundation
import GRDB
import os.log

struct AppDatabase {
    init(_ dbWriter: any DatabaseWriter, imageStore: ImageStore = .shared) throws {
        self.dbWriter = dbWriter
        self.imageStore = imageStore
        try migrator.migrate(dbWriter)
    }

    let dbWriter: any DatabaseWriter
    let imageStore: ImageStore
}

// MARK: - Database Configuration

extension AppDatabase {
    private static let sqlLogger = OSLog(subsystem: Bundle.main.bundleIdentifier ?? "pm.there.There", category: "SQL")

    public static func makeConfiguration(_ base: Configuration = Configuration()) -> Configuration {
        var config = base

        if ProcessInfo.processInfo.environment["SQL_TRACE"] != nil {
            config.prepareDatabase { db in
                db.trace {
                    os_log("%{public}@", log: sqlLogger, type: .debug, String(describing: $0))
                }
            }
        }

        return config
    }
}

// MARK: - Database Migrations

extension AppDatabase {
    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("add entry") { db in
            try db.create(table: Entry.databaseTableName) { t in
                t.primaryKey("id", .integer).notNull()
                t.column(Entry.Columns.type.rawValue, .text).notNull()
                t.column(Entry.Columns.name.rawValue, .text).notNull()
                t.column(Entry.Columns.city.rawValue, .text).notNull()
                t.column(Entry.Columns.timezoneIdentifier.rawValue, .text).notNull()
                t.column(Entry.Columns.flag.rawValue, .text)
                t.column(Entry.Columns.photoData.rawValue, .text)
            }
        }

        return migrator
    }
}

// MARK: - Database Access: Writes

extension AppDatabase {
    /// The environment falls back to the in-memory preview database. In the
    /// app, saving there would silently lose data, so stop in debug builds.
    private func checkNotPreview() {
        #if DEBUG
        if dbWriter === AppDatabase.preview.dbWriter,
           ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" {
            assertionFailure("Saved to the preview database. Set \\.database from DatabaseView.")
        }
        #endif
    }

    /// A newly staged photo belongs to the entry only once its write commits.
    @discardableResult
    func saveEntry(_ draft: Entry, newPhoto: NSImage?) async throws -> Entry {
        checkNotPreview()
        var entry = draft
        let staged = try newPhoto.map(imageStore.save)
        if let staged { entry.photoData = staged }
        do {
            return try await saveEntry(entry)
        } catch {
            if let staged { imageStore.delete(staged) }
            throw error
        }
    }

    /// Inserts or updates the entry and returns it with its id set.
    ///
    /// When the entry's photo was replaced or removed, the previous photo
    /// file is deleted.
    @discardableResult
    func saveEntry(_ entry: Entry) async throws -> Entry {
        checkNotPreview()
        let (saved, replacedPhoto) = try await dbWriter.write { db -> (Entry, String?) in
            let previousPhoto = try entry.id.flatMap { try Entry.fetchOne(db, id: $0) }?.photoData
            let saved = try entry.saveAndFetch(db)
            return (saved, previousPhoto != saved.photoData ? previousPhoto : nil)
        }

        if let replacedPhoto {
            imageStore.delete(replacedPhoto)
        }
        return saved
    }

    /// Deletes the entry and its photo file.
    func deleteEntry(id: Int64) async throws {
        checkNotPreview()
        let photo = try await dbWriter.write { db -> String? in
            let entry = try Entry.fetchOne(db, id: id)
            try entry?.delete(db)
            return entry?.photoData
        }

        if let photo {
            imageStore.delete(photo)
        }
    }

    /// Deletes all entries and their photo files.
    func deleteAllEntries() async throws {
        checkNotPreview()
        let photos = try await dbWriter.write { db -> [String] in
            let photos = try Entry.fetchAll(db).compactMap(\.photoData)
            try Entry.deleteAll(db)
            return photos
        }

        photos.forEach(imageStore.delete)
    }

    /// Sets the flag of an existing entry.
    func setFlag(_ flag: String, forEntryId id: Int64, matchingCity city: String) async throws {
        checkNotPreview()
        try await dbWriter.write { db in
            guard var entry = try Entry.fetchOne(db, id: id), entry.city == city,
                  entry.flag?.isEmpty != false else { return }
            entry.flag = flag
            try entry.update(db)
        }
    }
}

// MARK: - Database Access: Reads

extension AppDatabase {
    var reader: DatabaseReader {
        dbWriter
    }

    func entry(id: Int64) async throws -> Entry? {
        try await reader.read { db in
            try Entry.fetchOne(db, id: id)
        }
    }
}
