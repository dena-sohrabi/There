//
//  ThereTests.swift
//  ThereTests
//
//  Created by Dena Sohrabi on 9/2/24.
//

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
