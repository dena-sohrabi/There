import Foundation
import GRDB

extension AppDatabase {
    // Used only for previews. The app injects the opened on-disk database.
    static let preview = try! AppDatabase(DatabaseQueue())

    static func open() throws -> AppDatabase {
        let files = FileManager.default
        let support = try files.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                    appropriateFor: nil, create: true)
        let directory = support.appendingPathComponent("Database", isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("db.sqlite")
        return try AppDatabase(DatabasePool(path: url.path, configuration: makeConfiguration()))
    }
}
