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
import CoreSpotlight
import Testing
@testable import Kiwix

struct BookSpotlightIndexTests {

    @Test
    func itemUsesBookIDAndTitle() {
        let book = BookSpotlightItem(
            id: UUID(),
            title: "Kiwix Spotlight Testbook 543"
        )

        let item = BookSpotlightIndex.makeItem(for: book)

        #expect(item.uniqueIdentifier == book.id.uuidString)
        #expect(item.domainIdentifier == "books")
        #expect(item.attributeSet.title == book.title)
        #expect(item.attributeSet.displayName == book.title)
        #expect(item.expirationDate == Date.distantFuture)
    }

    @Test
    func removalAndReimportPreserveOtherBooks() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }

        let original = BookSpotlightItem(id: UUID(), title: "Original")
        let book = BookSpotlightItem(id: UUID(), title: "Testbook 543")

        try await fixture.service.indexBook(original)
        try await fixture.service.indexBook(book)
        try await fixture.check([original, book])

        try await fixture.service.removeBook(id: book.id)
        try await fixture.check([original])

        try await fixture.service.indexBook(book)
        try await fixture.check([original, book])
    }

    @Test
    func reindexUpdatesTitlesAndRemovesOnlyStaleBooks() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }

        let old = BookSpotlightItem(id: UUID(), title: "Old title")
        let stale = BookSpotlightItem(id: UUID(), title: "Removed book")
        let updated = BookSpotlightItem(id: old.id, title: "New title")
        let added = BookSpotlightItem(id: UUID(), title: "New book")

        try await fixture.service.reindexBooks([old, stale])
        try await fixture.check([old, stale])

        try await fixture.service.reindexBooks([updated, added])
        try await fixture.check([updated, added])

        let deleted = await fixture.fake.deletedIDs
        #expect(deleted == [stale.id.uuidString])
    }

    @Test
    func emptyLibraryClearsTrackedBooks() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }

        let book = BookSpotlightItem(id: UUID(), title: "Last book")

        try await fixture.service.indexBook(book)
        try await fixture.check([book])

        try await fixture.service.reindexBooks([])
        try await fixture.check([])
    }

    @Test
    func unavailableIndexDoesNotTrackBook() async throws {
        let fixture = try Fixture(available: false)
        defer { fixture.cleanUp() }

        let book = BookSpotlightItem(
            id: UUID(),
            title: "Testbook 543"
        )

        await #expect(throws: BookSpotlightError.indexingUnavailable) {
            try await fixture.service.indexBook(book)
        }

        try await fixture.check([])
    }

    @Test
    func failedRemovalIsRetriedOnReindex() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }

        let book = BookSpotlightItem(
            id: UUID(),
            title: "Testbook 543"
        )

        try await fixture.service.indexBook(book)
        try await fixture.check([book])

        await fixture.fake.failNextDelete()

        await #expect(throws: FakeIndex.Failure.deletion) {
            try await fixture.service.removeBook(id: book.id)
        }

        try await fixture.check([book])

        try await fixture.service.reindexBooks([])
        try await fixture.check([])

        let deleted = await fixture.fake.deletedIDs
        #expect(deleted == [book.id.uuidString])
    }
}
private struct Fixture {
    let suite: String
    let fake: FakeIndex
    let service: BookSpotlightIndex

    init(available: Bool = true) throws {
        suite = "BookSpotlightIndexTests." + UUID().uuidString
        fake = FakeIndex(isAvailable: available)
        let defaults = try #require(UserDefaults(suiteName: suite))
        service = BookSpotlightIndex(index: fake, defaults: defaults)
    }

    func check(
        _ books: [BookSpotlightItem],
        at location: SourceLocation = #_sourceLocation
    ) async throws {
        let expected = Dictionary(
            uniqueKeysWithValues: books.map {
                ($0.id.uuidString, $0.title)
            }
        )

        let actual = await fake.books
        #expect(actual == expected, sourceLocation: location)

        let storage = try #require(UserDefaults(suiteName: suite))
        let ids = storage.stringArray(forKey: "spotlightIndexedBookIDs") ?? []

        #expect(ids.sorted() == expected.keys.sorted(), sourceLocation: location)
    }

    func cleanUp() {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    }
}

private actor FakeIndex: BookSearchIndex {
    enum Failure: Error {
        case deletion
    }

    let isAvailable: Bool
    private var shouldFailDelete = false
    private(set) var books: [String: String] = [:]
    private(set) var deletedIDs: [String] = []

    init(isAvailable: Bool) {
        self.isAvailable = isAvailable
    }

    func failNextDelete() {
        shouldFailDelete = true
    }

    func indexBooks(_ items: [BookSpotlightItem]) {
        for item in items {
            books[item.id.uuidString] = item.title
        }
    }

    func deleteBooks(_ ids: [String]) throws {
        if shouldFailDelete {
            shouldFailDelete = false
            throw Failure.deletion
        }

        deletedIDs.append(contentsOf: ids)

        for id in ids {
            books.removeValue(forKey: id)
        }
    }
}
