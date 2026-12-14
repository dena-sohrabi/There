import Foundation
import Testing
@testable import There

struct ReviewFixTests {
    @Test func offsetTitlesMatchTheSearchIndex() {
        #expect(TimeZoneSearchIndex.offsetTitle(minutes: 345) == "UTC+5:45")
        #expect(TimeZoneSearchIndex.offsetTitle(minutes: -210) == "UTC-3:30")
        #expect(TimeZoneSearchIndex.offsetTitle(minutes: 0) == "UTC+0")
        #expect(TimeZoneSearchIndex.utcOffsets.contains { $0.offset == "UTC+5:45" })
    }

    @Test func menuClockLabelsAreReadable() throws {
        let dublin = try #require(TimeZone(identifier: "Europe/Dublin"))
        #expect(MenuClockZones.label(for: "America/Los_Angeles", local: dublin) == "Los Angeles")
        #expect(MenuClockZones.label(for: "GMT+0545", local: dublin) == "UTC+5:45")
        #expect(MenuClockZones.label(for: "Etc/UTC", local: dublin) == "UTC")
        #expect(MenuClockZones.label(for: "Etc/GMT+5", local: dublin) == "UTC-5")
        #expect(MenuClockZones.label(for: "Europe/Dublin", local: dublin) == "Dublin (This Mac)")
    }

    @Test func posixOffsetsShowTheirRealOffset() throws {
        let result = try #require(TimeZoneSearchResult(timeZoneIdentifier: "Etc/GMT+5"))
        #expect(result.title == "UTC-5")
        #expect(result.type == .utcOffset)
        #expect(result.locationName == "UTC-5")
        let utc = try #require(TimeZoneSearchResult(timeZoneIdentifier: "Etc/UTC"))
        #expect(utc.title == "UTC")
    }

    @Test func zoneAliasesHaveTheSameRules() throws {
        let calcutta = try #require(TimeZone(identifier: "Asia/Calcutta"))
        let kolkata = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let paris = try #require(TimeZone(identifier: "Europe/Paris"))
        let chicago = try #require(TimeZone(identifier: "America/Chicago"))
        #expect(calcutta.hasSameRules(as: kolkata))
        #expect(!paris.hasSameRules(as: chicago))
    }

    @Test func appleResultReplacesTheSameCityFromTheZoneList() throws {
        let fromList = try #require(TimeZoneSearchResult(timeZoneIdentifier: "Asia/Tokyo"))
        let offset = TimeZoneSearchResult(title: "UTC+9", subtitle: "", identifier: "GMT+0900", type: .utcOffset)
        let tokyo = TimeZoneSearchResult(title: "Tokyo", subtitle: "Japan", identifier: "Asia/Tokyo", type: .city, countryCode: "JP")
        let osaka = TimeZoneSearchResult(title: "Osaka", subtitle: "Japan", identifier: "Asia/Tokyo", type: .city, countryCode: "JP")
        let merged = SearchCompleter.merged([fromList, offset], [tokyo, osaka])
        #expect(merged.map(\.locationName) == ["Tokyo, Japan", "UTC+9", "Osaka, Japan"])
    }

    @Test func rowsDropTheCountryOnlyToMakeRoom() {
        #expect(EntryRow.place("San Francisco, United States") == "San Francisco")
        #expect(EntryRow.place("UTC+5:45") == "UTC+5:45")
        #expect(EntryRow.place(", Nowhere") == ", Nowhere")
    }

    @Test func weatherLabelKeepsTheCondition() {
        let summary = WeatherSummary(celsius: 4.2, condition: "Rain")
        #expect(summary.label() == summary.temperature() + " Rain")
        #expect(WeatherSummary(celsius: 4.2, condition: "").label() == summary.temperature())
    }

    @Test func temperatureFollowsTheChosenUnit() {
        let summary = WeatherSummary(celsius: 10, condition: "")
        #expect(summary.temperature(in: .celsius).hasPrefix("10"))
        #expect(summary.temperature(in: .celsius).hasSuffix("C"))
        #expect(summary.temperature(in: .fahrenheit).hasPrefix("50"))
        #expect(summary.temperature(in: .fahrenheit).hasSuffix("F"))
    }

    @Test func unplacedClocksSortByNameInManualOrder() {
        let entries = [
            Entry(id: 1, type: .place, name: "Zed", city: "Paris", timezoneIdentifier: "Europe/Paris"),
            Entry(id: 2, type: .place, name: "Amy", city: "Tokyo", timezoneIdentifier: "Asia/Tokyo"),
            Entry(id: 3, type: .place, name: "Bob", city: "Lima", timezoneIdentifier: "America/Lima"),
        ]
        let layout = ClockLayout(order: [3])
        let sorted = ClockReading.sorted(entries, at: Date(), order: .manual, layout: layout)
        #expect(sorted.compactMap(\.id) == [3, 2, 1])
    }
}
