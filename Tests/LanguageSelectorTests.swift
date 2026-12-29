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

import Testing
@testable import Kiwix

struct LanguageSelectorTests {
    @Test func preservesSelectedOrder() throws {
        let english = try #require(Language(code: "eng", count: 10))
        let french = try #require(Language(code: "fra", count: 5))
        let spanish = try #require(Language(code: "spa", count: 3))

        let result = Languages.orderedShowing(
            from: [english, french, spanish],
            selectedCodes: ["spa", "fra", "eng"]
        )
        #expect(result.map(\.code) == ["spa", "fra", "eng"])
    }

    @Test func skipsMissingAndDuplicateCodes() throws {
        let english = try #require(Language(code: "eng", count: 10))
        let french = try #require(Language(code: "fra", count: 5))

        let result = Languages.orderedShowing(
            from: [english, french],
            selectedCodes: ["missing", "fra", "eng", "fra"]
        )
        #expect(result.map(\.code) == ["fra", "eng"])
    }

    @Test func handlesEmptyInputs() throws {
        let english = try #require(Language(code: "eng", count: 10))
        #expect(Languages.orderedShowing(from: [], selectedCodes: ["eng"]).isEmpty)
        #expect(Languages.orderedShowing(from: [english], selectedCodes: []).isEmpty)
    }

    @Test func keepsFirstAvailableLanguageForDuplicateCodes() throws {
        let first = try #require(Language(code: "eng", count: 10))
        let duplicate = try #require(Language(code: "eng", count: 1))
        let result = Languages.orderedShowing(from: [first, duplicate], selectedCodes: ["eng"])
        #expect(result.map(\.count) == [10])
    }

    @Test func reorderPreservesUnavailableLanguagesWhenTheyReturn() throws {
        let english = try #require(Language(code: "eng", count: 10))
        let french = try #require(Language(code: "fra", count: 5))
        let spanish = try #require(Language(code: "spa", count: 3))

        let saved = Languages.reorderedCodes(
            showing: [spanish, english],
            selectedCodes: ["eng", "fra", "spa", "eng"]
        )
        #expect(saved == ["spa", "fra", "eng"])
        let reopened = Languages.orderedShowing(from: [english, french, spanish], selectedCodes: saved)
        #expect(reopened.map(\.code) == ["spa", "fra", "eng"])
    }

    @Test func cannotHideLastVisibleLanguageEvenWithStaleCodes() throws {
        let english = try #require(Language(code: "eng", count: 10))
        let remaining = Languages.codesAfterHiding(
            english, showing: [english], selectedCodes: ["eng", "missing", "eng"]
        )
        #expect(remaining == nil)
    }

    @Test func hidingOneLanguagePreservesOtherSelections() throws {
        let english = try #require(Language(code: "eng", count: 10))
        let french = try #require(Language(code: "fra", count: 5))
        let remaining = Languages.codesAfterHiding(
            english, showing: [english, french], selectedCodes: ["eng", "missing", "fra", "eng"]
        )
        #expect(remaining == ["missing", "fra"])
    }
}
