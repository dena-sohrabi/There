import Foundation

enum RaycastExport {
    struct Clock: Codable {
        let name: String
        let city: String
        let zone: String
        let group: String?
    }

    static var file: URL {
        URL.applicationSupportDirectory.appending(path: "Raycast/clocks.json")
    }

    static func write(_ entries: [Entry], layout: ClockLayout, to url: URL = file) throws {
        let clocks = entries.compactMap { entry -> Clock? in
            guard TimeZone(identifier: entry.timezoneIdentifier) != nil else { return nil }
            return Clock(name: entry.displayName, city: entry.location, zone: entry.timezoneIdentifier,
                         group: entry.id.flatMap { layout.groups[$0] })
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(clocks).write(to: url, options: .atomic)
    }

    static func remove(at url: URL = file) throws {
        do { try FileManager.default.removeItem(at: url) }
        catch CocoaError.fileNoSuchFile { return }
    }
}
