import CoreLocation
import Foundation
import Testing
@testable import There

struct FeatureTests {
    private let winter = Date(timeIntervalSince1970: 1_704_110_400)
    private let summer = Date(timeIntervalSince1970: 1_719_835_200)
    private let entries = [
        Entry(id: 1, type: .person, name: "Lily", city: "Zurich, Switzerland", timezoneIdentifier: "Europe/Zurich", photoData: "private.png"),
        Entry(id: 2, type: .place, name: "", city: "Shanghai", timezoneIdentifier: "Asia/Shanghai"),
        Entry(id: 3, type: .place, name: "", city: "UTC", timezoneIdentifier: "Etc/UTC"),
    ]

    @MainActor @Test func menuClockFollowsDateAndZone() throws {
        #expect(TimeFormatting.menuClock(winter, identifier: "") == nil)
        #expect(TimeFormatting.menuClock(winter, identifier: "invalid") == nil)
        for identifier in ["Etc/UTC", "Asia/Tehran", "GMT+0330"] {
            let title = try #require(TimeFormatting.menuClock(winter, identifier: identifier))
            #expect(title == TimeFormatting.shortTime(winter, timeZoneIdentifier: identifier))
        }
        for (date, hours) in [(winter, 1), (summer, 2)] {
            let title = try #require(TimeFormatting.menuClock(date, identifier: "Europe/Zurich"))
            #expect(title == TimeFormatting.shortTime(date.addingTimeInterval(Double(hours * 3600)), timeZoneIdentifier: "Etc/UTC"))
        }
    }

    @MainActor @Test func menuClockSearchWorksWithoutSavedClocks() async throws {
        let search = SearchCompleter(browseAllZones: true)
        defer { search.cancel() }
        #expect(search.results.contains { $0.identifier == "Asia/Tehran" })
        #expect(search.results.contains { $0.identifier == "America/New_York" })
        #expect(Set(search.results.map(\.id)).count == search.results.count)
        search.queryFragment = "Tehran"
        let result = try #require(search.results.first)
        let zone = try #require(await result.getTimeZone())
        #expect(zone.identifier == "Asia/Tehran")
        #expect(TimeFormatting.menuClock(winter, identifier: zone.identifier) != nil)
        search.queryFragment = ""
        #expect(search.results.contains { $0.identifier == "Europe/Zurich" })
    }

    @Test func menuClockShortcutsPreserveCustomSelection() throws {
        let local = try #require(TimeZone(identifier: "Europe/Zurich"))
        #expect(MenuClockZones.shortcuts(entries: [], selected: "", local: local) == ["Europe/Zurich"])
        let choices = MenuClockZones.shortcuts(entries: entries, selected: "Asia/Tehran", local: local)
        #expect(choices == ["Asia/Shanghai", "Asia/Tehran", "Europe/Zurich"])
    }

    @Test func partialSearchAndOffsets() async throws {
        for query in ["zurich", "Zürich", "zuri"] {
            let result = try #require(TimeZoneSearchIndex.results(for: query).first)
            #expect(await result.getTimeZone()?.identifier == "Europe/Zurich")
        }
        #expect(TimeZoneSearchIndex.results(for: "Chin").contains { $0.identifier == "Asia/Shanghai" })
        let china = try #require(TimeZone(identifier: "Asia/Shanghai"))
        #expect(entries[0].timeDifference(at: winter, localTimeZone: china).hours == -7)
        #expect(entries[0].timeDifference(at: summer, localTimeZone: china).hours == -6)
    }

    @Test func movingWithinGroupPersistsAndCleansDeletedClocks() throws {
        var layout = ClockLayout(groups: [1: "Team", 3: "Team"])
        let readings = ClockReading.sorted(entries, at: winter, order: .timeDescending)
        #expect(readings.compactMap(\.id) == [2, 1, 3])
        layout.move(1, by: 1, in: readings)
        let restored = try JSONDecoder().decode(ClockLayout.self, from: JSONEncoder().encode(layout))
        let ordered = ClockReading.sorted(entries, at: winter, order: .manual, layout: restored)
        let sections = restored.sections(ordered)
        #expect(sections.map(\.name) == ["Team", ""])
        #expect(sections.map { $0.clocks.compactMap(\.id) } == [[3, 1], [2]])
        layout.retain([1, 2])
        #expect(layout.groups == [1: "Team"])
        #expect(layout.order == [2, 1])
    }

    @Test func raycastExportDoesNotContainPhotoOrDatabaseID() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "clocks.json")
        try RaycastExport.write(entries, layout: ClockLayout(groups: [1: "Team"]), to: url)
        let data = try Data(contentsOf: url)
        let clocks = try JSONDecoder().decode([[String: String]].self, from: data)
        #expect(clocks.first == ["name": "Lily", "city": "Zurich, Switzerland", "zone": "Europe/Zurich", "group": "Team"])
        #expect(clocks.count == 3)
        try RaycastExport.remove(at: url)
        try RaycastExport.remove(at: url)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func weatherPrivacyAndProviderResponses() throws {
        let coordinate = CLLocationCoordinate2D(latitude: 47.37688, longitude: 8.54169)
        #expect(WeatherCity(entries[2]) == nil)
        #expect(WeatherCity(entries[0])?.city == "Zurich, Switzerland")
        #expect(throws: URLError.self) { try WeatherProvider.off.request(for: coordinate, key: "") }
        let samples: [(WeatherProvider, String)] = [
            (.meteo, #"{"current":{"temperature_2m":4.2,"weather_code":61}}"#),
            (.openWeather, #"{"main":{"temp":4.2},"weather":[{"description":"Rain"}]}"#),
            (.weatherAPI, #"{"current":{"temp_c":4.2,"condition":{"text":"Rain"}}}"#),
        ]
        for (provider, data) in samples {
            let request = try provider.request(for: coordinate, key: "testkey")
            let url = try #require(request.url?.absoluteString)
            #expect(url.contains("47.38") && url.contains("8.54"))
            #expect(url.contains("testkey") == provider.needsKey)
            #expect(try provider.decode(Data(data.utf8)) == WeatherSummary(celsius: 4.2, condition: "Rain"))
            #expect(throws: DecodingError.self) { try provider.decode(Data("{}".utf8)) }
        }
    }

    @MainActor @Test func weatherSyncKeepsLocalEightAcrossDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let before = try #require(ISO8601DateFormatter().date(from: "2024-03-09T13:00:00Z"))
        let after = try #require(WeatherStore.nextSync(after: before, calendar: calendar))
        #expect(after.timeIntervalSince(before) == 23 * 3600)
        #expect(calendar.component(.hour, from: after) == 8)
    }
}
