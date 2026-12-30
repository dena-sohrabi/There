//
//  ThereTests.swift
//  ThereTests
//
//  Created by Dena Sohrabi on 9/2/24.
//

import AppKit
import Foundation
import Testing
@testable import There

struct ThereTests {
    @Test func timeDifferenceWithHalfHourOffset() async throws {
        let utc = TimeZone(identifier: "UTC")!
        let calendar = Calendar(identifier: .gregorian)
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = utc
        components.year = 2024
        components.month = 1
        components.day = 1
        components.hour = 12
        components.minute = 0
        let date = calendar.date(from: components)!

        let entry = Entry(type: .person, name: "", city: "Kolkata", timezoneIdentifier: "Asia/Kolkata")
        let difference = entry.timeDifference(at: date, localTimeZone: utc)

        #expect(difference.hours == 5)
        #expect(difference.minutes == 30)
        #expect(difference.dayPeriod == .earlyEvening)
        #expect(entry.timeDifferenceMinutes(at: date, localTimeZone: utc) == 330)
    }

    @Test func timeDifferenceWithNegativeOffset() async throws {
        let utc = TimeZone(identifier: "UTC")!
        let calendar = Calendar(identifier: .gregorian)
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = utc
        components.year = 2024
        components.month = 1
        components.day = 1
        components.hour = 12
        components.minute = 0
        let date = calendar.date(from: components)!

        let entry = Entry(type: .person, name: "", city: "St. John's", timezoneIdentifier: "America/St_Johns")
        let difference = entry.timeDifference(at: date, localTimeZone: utc)

        #expect(difference.hours == -3)
        #expect(difference.minutes == -30)
        #expect(entry.timeDifferenceMinutes(at: date, localTimeZone: utc) == -210)
    }
}

struct ClockReadingTests {
    private let utc = TimeZone.gmt
    private let noon = Date(timeIntervalSince1970: 1_704_110_400)

    private func clock(_ zone: String, name: String = "") -> Entry {
        Entry(type: .place, name: name, city: "City, Region", timezoneIdentifier: zone)
    }

    @Test func sortingUsesCityWhenNameIsBlank() {
        let entry = clock("Europe/Paris", name: "   ")
        #expect(entry.displayName == "City, Region")
        #expect(clock("Europe/Paris", name: " Work ").displayName == "Work")
    }

    @Test func previewUsesSelectedInstantForOffsetsAndSorting() throws {
        let spring = try #require(ISO8601DateFormatter().date(from: "2024-03-10T07:00:00Z"))
        let ny = clock("America/New_York")
        let fixed = clock("GMT-0430")
        let before = spring.addingTimeInterval(-60)
        #expect(ClockReading(entry: ny, date: before, localTimeZone: utc).minutes == -300)
        #expect(ClockReading(entry: ny, date: spring, localTimeZone: utc).minutes == -240)
        #expect(ClockReading.sorted([ny, fixed], at: before, order: .timeAscending).first?.entry == ny)
        #expect(ClockReading.sorted([ny, fixed], at: spring, order: .timeAscending).first?.entry == fixed)
        #expect(ClockReading.sorted([ny, fixed], at: spring, order: .timeDescending).first?.entry == ny)
    }

    @Test func previewUpdatesDayAndIcon() {
        let tokyo = clock("Asia/Tokyo")
        let today = ClockReading(entry: tokyo, date: noon, localTimeZone: utc)
        let tomorrow = ClockReading(entry: tokyo, date: noon.addingTimeInterval(10800), localTimeZone: utc)
        #expect(today.period == .evening)
        #expect(!today.differentDay)
        #expect(today.dayLabel == nil)
        #expect(tomorrow.period == .night)
        #expect(tomorrow.differentDay)
        // Tokyo is at midnight on Jan 2. UTC is still on Jan 1.
        let nextDay = noon.addingTimeInterval(86400)
        let expected = Date.FormatStyle(timeZone: utc).weekday().day().format(nextDay)
        #expect(tomorrow.dayLabel == expected)
        let otherSide = ClockReading(entry: clock("Etc/GMT+12"), date: noon, localTimeZone: TimeZone(secondsFromGMT: 14 * 3600)!)
        #expect(otherSide.differentDay)
        #expect(otherSide.minutes == -1560)
    }

    @Test(arguments: DayPeriod.allCases)
    func everyDayPeriodHasABadge(period: DayPeriod) {
        #expect(NSImage(named: period.rawValue) != nil)
    }

    @Test func invalidZoneIsNotPresentedAsLocalTime() {
        #expect(!ClockReading(entry: clock("Invalid/Zone"), date: noon).isValid)
    }

    @Test func minutePrecision() {
        #expect(ClockReading.offsetText(minutes: 345) == "+5.75 hrs")
        #expect(ClockReading.offsetText(minutes: -45) == "-0.75 hrs")
        #expect(ClockReading.offsetText(minutes: 15) == "+0.25 hrs")
    }
}
