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

import XCTest
@testable import Kiwix

final class LanguageSelectorTests: XCTestCase {

    func testOrderedShowingPreservesSelectedOrder() throws {
        let english = try XCTUnwrap(Language(code: "eng", count: 10))
        let french = try XCTUnwrap(Language(code: "fra", count: 5))
        let spanish = try XCTUnwrap(Language(code: "spa", count: 3))

        let result = LanguageSelector.orderedShowing(
            from: [english, french, spanish],
            selectedCodes: ["spa", "fra", "eng"]
        )
        XCTAssertEqual(result.map(\.code), ["spa", "fra", "eng"])
    }

    func testOrderedShowingSkipsMissingAndDuplicateCodes() throws {
        let english = try XCTUnwrap(Language(code: "eng", count: 10))
        let french = try XCTUnwrap(Language(code: "fra", count: 5))

        let result = LanguageSelector.orderedShowing(
            from: [english, french],
            selectedCodes: ["missing", "fra", "eng", "fra"]
        )
        XCTAssertEqual(result.map(\.code), ["fra", "eng"])
    }

    func testOrderedShowingEmptyInputs() throws {
        let english = try XCTUnwrap(Language(code: "eng", count: 10))

        XCTAssertTrue(LanguageSelector.orderedShowing(from: [], selectedCodes: ["eng"]).isEmpty)
        XCTAssertTrue(LanguageSelector.orderedShowing(from: [english], selectedCodes: []).isEmpty)
    }

    func testOrderedShowingHandlesDuplicateAvailableLanguages() throws {
        let firstEnglish = try XCTUnwrap(Language(code: "eng", count: 10))
        let duplicateEnglish = try XCTUnwrap(Language(code: "eng", count: 1))

        let result = LanguageSelector.orderedShowing(
            from: [firstEnglish, duplicateEnglish],
            selectedCodes: ["eng"]
        )
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.count, 10)
    }
}
