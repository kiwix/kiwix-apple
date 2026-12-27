// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
// General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

//
//  HistoryTests.swift
//  UnitTests

import CoreData
import XCTest
@testable import Kiwix

final class HistoryTests: XCTestCase {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return calendar
    }()

    private func date(_ isoString: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: isoString)!
    }

    // MARK: - day keys

    func testDayKeyIsTheLocalDay() {
        // just before midnight, local time
        XCTAssertEqual(
            HistoryDay.key(for: date("2026-12-28T23:59:00+01:00"), calendar: calendar),
            "2026-12-28"
        )
        // the same moment is already the next day in UTC+2, but we are in UTC+1
        XCTAssertEqual(
            HistoryDay.key(for: date("2026-12-29T00:01:00+01:00"), calendar: calendar),
            "2026-12-29"
        )
    }

    func testDayKeysAreSortedChronologically() {
        let earlier = HistoryDay.key(for: date("2026-09-30T10:00:00+02:00"), calendar: calendar)
        let later = HistoryDay.key(for: date("2026-10-01T10:00:00+02:00"), calendar: calendar)
        XCTAssertLessThan(earlier, later)
    }

    func testDayKeyRoundTrip() throws {
        let visited = date("2026-12-28T15:30:00+01:00")
        let key = HistoryDay.key(for: visited, calendar: calendar)
        let startOfDay = try XCTUnwrap(HistoryDay.date(forKey: key, calendar: calendar))
        XCTAssertTrue(calendar.isDate(startOfDay, inSameDayAs: visited))
        XCTAssertEqual(HistoryDay.key(for: startOfDay, calendar: calendar), key)
    }

    // MARK: - section titles

    func testSectionTitleOfToday() {
        let now = date("2026-12-28T09:00:00+01:00")
        let key = HistoryDay.key(for: date("2026-12-28T01:00:00+01:00"), calendar: calendar)
        XCTAssertEqual(
            HistoryDay.title(forKey: key, now: now, calendar: calendar),
            LocalString.history_section_today
        )
    }

    func testSectionTitleOfYesterday() {
        let now = date("2026-12-28T09:00:00+01:00")
        let key = HistoryDay.key(for: date("2026-12-27T23:00:00+01:00"), calendar: calendar)
        XCTAssertEqual(
            HistoryDay.title(forKey: key, now: now, calendar: calendar),
            LocalString.history_section_yesterday
        )
    }

    func testSectionTitleOfAnEarlierDay() {
        let now = date("2026-12-28T09:00:00+01:00")
        let earlier = date("2026-12-20T12:00:00+01:00")
        let key = HistoryDay.key(for: earlier, calendar: calendar)
        let title = HistoryDay.title(forKey: key, now: now, calendar: calendar)
        XCTAssertNotEqual(title, LocalString.history_section_today)
        XCTAssertNotEqual(title, LocalString.history_section_yesterday)
        XCTAssertFalse(title.isEmpty)
        // the raw key should never be displayed for a key we created
        XCTAssertNotEqual(title, key)
    }

    func testSectionTitleOfAnUnknownKey() {
        XCTAssertEqual(HistoryDay.title(forKey: "not-a-day"), "not-a-day")
    }

    // MARK: - URLs

    func testFragmentIsNotPartOfTheRecordedURL() {
        let base = URL(string: "zim://A992BF76-CA94-6B60-A762-9B5BC89B5BBF/A/Science")!
        let withFragment = URL(string: "zim://A992BF76-CA94-6B60-A762-9B5BC89B5BBF/A/Science#History")!
        XCTAssertEqual(HistoryService.withoutFragment(withFragment), base)
        XCTAssertEqual(HistoryService.withoutFragment(base), base)
    }

    func testQueryIsKeptInTheRecordedURL() {
        let url = URL(string: "zim://A992BF76-CA94-6B60-A762-9B5BC89B5BBF/search?q=kiwix")!
        XCTAssertEqual(HistoryService.withoutFragment(url), url)
    }

    // MARK: - listing predicates

    func testListingHidesMissingZimFiles() throws {
        let predicate = try XCTUnwrap(History.buildPredicate(searchText: "", zimFileID: nil))
        XCTAssertTrue(predicate.predicateFormat.contains("isMissing"))
        XCTAssertFalse(predicate.predicateFormat.contains("CONTAINS"))
        XCTAssertFalse(predicate.predicateFormat.contains("fileID"))
    }

    func testListingOfOneZimFileAndSearchTerm() throws {
        let zimFileID = UUID()
        let predicate = try XCTUnwrap(History.buildPredicate(searchText: "kiwix", zimFileID: zimFileID))
        let format = predicate.predicateFormat
        XCTAssertTrue(format.contains("isMissing"))
        XCTAssertTrue(format.contains("CONTAINS"))
        XCTAssertTrue(format.contains("fileID"))
    }
}
