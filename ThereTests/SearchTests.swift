import Foundation
import Testing
@testable import There

struct SearchTests {
    @Test func identifierResultsResolveWithoutGeocoding() async throws {
        let results = TimeZoneSearchIndex.results(for: "new york")
        let newYork = try #require(results.first { $0.identifier == "America/New_York" })

        #expect(newYork.title == "New York")
        #expect(newYork.subtitle == "America")
        #expect(newYork.type == .city)
        #expect(await newYork.getTimeZone()?.identifier == "America/New_York")
    }

    @Test func utcDefaultResolves() async throws {
        let utc = try #require(TimeZoneSearchResult(timeZoneIdentifier: "Etc/UTC"))
        #expect(await utc.getTimeZone() != nil)
    }

    @Test func abbreviationsAndOffsetsMatch() async throws {
        let pst = try #require(TimeZoneSearchIndex.results(for: "pst").first)
        #expect(pst.title == "PST")
        #expect(pst.type == .abbreviation)
        #expect(await pst.getTimeZone()?.identifier == "America/Los_Angeles")

        let offsets = TimeZoneSearchIndex.results(for: "UTC+5")
        #expect(offsets.map(\.title) == ["UTC+5", "UTC+5:30", "UTC+5:45"])
        #expect(offsets.allSatisfy { $0.type == .utcOffset })
    }

    @Test func identifierMatchesAreLimited() {
        let results = TimeZoneSearchIndex.results(for: "america")
        #expect(results.count == 15)
        #expect(TimeZoneSearchIndex.results(for: "   ").isEmpty)
    }

    @Test func resultIdsAreStableAcrossSearches() {
        let first = TimeZoneSearchIndex.results(for: "paris")
        let second = TimeZoneSearchIndex.results(for: "paris")

        #expect(!first.isEmpty)
        #expect(first.map(\.id) == second.map(\.id))
        #expect(first == second)
        #expect(Set(first.map(\.id)).count == first.count)
    }

    @Test func abbreviationsAndOffsetsAreNotPlaces() {
        #expect(TimeZoneSearchIndex.isAbbreviationOrOffset("EST"))
        #expect(TimeZoneSearchIndex.isAbbreviationOrOffset("UTC+3"))
        #expect(!TimeZoneSearchIndex.isAbbreviationOrOffset("Paris, France"))
    }

    @Test func countryEmoji() {
        #expect(Utils.shared.getCountryEmoji(for: "fr") == "🇫🇷")
        #expect(Utils.shared.getCountryEmoji(for: "US") == "🇺🇸")
        #expect(Utils.shared.getCountryEmoji(for: "") == "")
        #expect(Utils.shared.getCountryEmoji(for: "1!") == "")
        #expect(Utils.shared.getCountryEmoji(for: "日本") == "")
    }

    @Test func flagsMatchByNameOrCode() throws {
        #expect(CountryFlag.all.count > 240)
        #expect(Set(CountryFlag.all.map(\.id)).count == CountryFlag.all.count)
        #expect(CountryFlag.matching("us").first?.emoji == "🇺🇸")
        #expect(CountryFlag.matching(" ").count == CountryFlag.all.count)
        #expect(CountryFlag.matching("zzzz").isEmpty)
        let japan = try #require(Locale.current.localizedString(forRegionCode: "JP"))
        #expect(CountryFlag.matching(japan.lowercased()).first?.emoji == "🇯🇵")
    }

    @Test func timeDifferenceText() {
        #expect(ClockReading.offsetText(minutes: 0) == "same time")
        #expect(ClockReading.offsetText(minutes: 330) == "+5.5 hrs")
        #expect(ClockReading.offsetText(minutes: -210) == "-3.5 hrs")
        #expect(ClockReading.offsetText(minutes: 60) == "+1.0 hrs")
    }

    @Test @MainActor func shortTimeUsesTheGivenTimeZone() {
        let date = Date(timeIntervalSince1970: 1_704_110_400) // 2024-01-01 12:00 UTC
        let utc = TimeFormatting.shortTime(date, timeZoneIdentifier: "Etc/UTC")
        let kolkata = TimeFormatting.shortTime(date, timeZoneIdentifier: "Asia/Kolkata")

        #expect(utc.contains("12:00"))
        #expect(kolkata.contains("5:30"))
        // Cached formatters keep giving the same answer
        #expect(TimeFormatting.shortTime(date, timeZoneIdentifier: "Etc/UTC") == utc)
    }
}

extension SearchTests {
    @Test func exactOffsetComesBeforeLongerPrefixes() {
        #expect(TimeZoneSearchIndex.results(for: "UTC-1").first?.title == "UTC-1")
    }

    @Test func fractionalOffsetsAreFixedAndRoundTrip() throws {
        for (query, minutes) in [("UTC +05:45", 345), ("GMT−03:30", -210), ("UTC+13:00", 780), ("UTC+12:45", 765)] {
            let result = try #require(TimeZoneSearchIndex.results(for: query).first)
            let zone = try #require(result.identifier.flatMap(TimeZone.init(identifier:)))
            for instant in [Date(timeIntervalSince1970: 1_609_459_200), Date(timeIntervalSince1970: 1_625_097_600)] {
                #expect(zone.secondsFromGMT(for: instant) == minutes * 60)
            }
        }
    }

    @MainActor @Test func queryNeverShowsPreviousResultsDuringDebounce() {
        let search = SearchCompleter()
        let defaults = search.results
        search.queryFragment = "Paris"
        #expect(search.results.first?.title == "Paris")
        search.queryFragment = "zzzzzzzzzzzz"
        #expect(search.results.isEmpty)
        #expect(search.isSearching)
        search.queryFragment = "UTC+5:45"
        #expect(search.results.first?.title == "UTC+5:45")
        #expect(!search.isSearching)
        search.queryFragment = ""
        #expect(search.results == defaults)
    }
}
