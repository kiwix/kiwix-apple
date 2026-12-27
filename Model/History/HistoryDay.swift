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

import Foundation

/// Converts between a visit `Date` and the `HistoryItem.visitedDay` key,
/// which groups the reading history listing into day sections.
///
/// The key is a sortable `yyyy-MM-dd` value in the local calendar, so that
/// a descending sort on it is also a reverse chronological sort.
enum HistoryDay {

    static let keyFormat = "yyyy-MM-dd"

    private static let keyFormatter: DateFormatter = {
        Self.makeKeyFormatter(calendar: Calendar.current)
    }()

    private static func makeKeyFormatter(calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = Self.keyFormat
        // fixed format, independent of the user's locale and calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = calendar.timeZone
        return formatter
    }

    /// The `visitedDay` key of a visit
    /// - Parameters:
    ///   - date: when the article was visited
    ///   - calendar: only the time zone of it is used, to establish the local day
    /// - Returns: eg: `2026-12-28`
    static func key(for date: Date, calendar: Calendar = Calendar.current) -> String {
        if calendar.timeZone == Calendar.current.timeZone {
            return keyFormatter.string(from: date)
        }
        return makeKeyFormatter(calendar: calendar).string(from: date)
    }

    /// Turns a `visitedDay` key back into the start of that day
    static func date(forKey key: String, calendar: Calendar = Calendar.current) -> Date? {
        if calendar.timeZone == Calendar.current.timeZone {
            return keyFormatter.date(from: key)
        }
        return makeKeyFormatter(calendar: calendar).date(from: key)
    }

    /// The section header of a day of reading history
    /// - Parameters:
    ///   - key: a `visitedDay` value
    ///   - now: the current date, to decide what counts as today
    ///   - calendar: the calendar establishing the local day
    /// - Returns: `Today`, `Yesterday` or the formatted date of that day
    static func title(forKey key: String,
                      now: Date = Date(),
                      calendar: Calendar = Calendar.current) -> String {
        guard let date = date(forKey: key, calendar: calendar) else {
            // not a key we created, display it as it is,
            // rather than hiding the entries under an empty header
            return key
        }
        if calendar.isDate(date, inSameDayAs: now) {
            return LocalString.history_section_today
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return LocalString.history_section_yesterday
        }
        return Formatter.dateMedium.string(from: date)
    }
}
