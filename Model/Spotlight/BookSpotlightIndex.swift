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
import UniformTypeIdentifiers

enum BookSpotlightError: Error {
    case indexingUnavailable
}

struct BookSpotlightItem: Sendable {
    let id: UUID
    let title: String
}

protocol BookSearchIndex: Sendable {
    var isAvailable: Bool { get }

    func indexBooks(_ books: [BookSpotlightItem]) async throws

    func deleteBooks(_ ids: [String]) async throws
}

private actor SystemBookSearchIndex: BookSearchIndex {
    private let index = CSSearchableIndex(name: "Books")

    nonisolated var isAvailable: Bool {
        CSSearchableIndex.isIndexingAvailable()
    }

    func indexBooks(_ books: [BookSpotlightItem]) async throws {
        try await index.indexSearchableItems(
            books.map { BookSpotlightIndex.makeItem(for: $0) }
        )
    }

    func deleteBooks(_ ids: [String]) async throws {
        try await index.deleteSearchableItems(withIdentifiers: ids)
    }
}

actor BookSpotlightIndex {
    static let shared = BookSpotlightIndex()

    private let index: any BookSearchIndex
    private let defaults: UserDefaults
    private let skipIndexing: Bool
    private let idsKey = "spotlightIndexedBookIDs"
    private var lastOperation: Task<Void, Error>?

    private init() {
        index = SystemBookSearchIndex()
        defaults = .standard
        skipIndexing = Self.isRunningTests
    }

    init(index: any BookSearchIndex, defaults: sending UserDefaults) {
        self.index = index
        self.defaults = defaults
        skipIndexing = false
    }

    /// Tests must not modify the real Spotlight index
    private static let isRunningTests: Bool = {
        let process = ProcessInfo.processInfo
        return process.arguments.contains("testing")
            || process.environment["XCTestConfigurationFilePath"] != nil
    }()

    private var trackedIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: idsKey) ?? []) }
        set { defaults.set(Array(newValue), forKey: idsKey) }
    }

    func indexBook(_ book: BookSpotlightItem) async throws {
        try await enqueue { actor in
            try await actor.index.indexBooks([book])
            actor.trackedIDs.insert(book.id.uuidString)
        }
    }

    func removeBook(id: UUID) async throws {
        try await enqueue { actor in
            try await actor.index.deleteBooks([id.uuidString])
            actor.trackedIDs.remove(id.uuidString)
        }
    }

    func reindexBooks(_ books: [BookSpotlightItem]) async throws {
        try await enqueue { actor in
            let currentIDs = Set(books.map(\.id.uuidString))
            let staleIDs = actor.trackedIDs.subtracting(currentIDs)

            try await actor.index.indexBooks(books)
            actor.trackedIDs.formUnion(currentIDs)

            try await actor.index.deleteBooks(Array(staleIDs))
            actor.trackedIDs.subtract(staleIDs)
        }
    }

    private func enqueue(
        _ operation: @escaping @Sendable (isolated BookSpotlightIndex) async throws -> Void
    ) async throws {
        if skipIndexing { return }
        guard index.isAvailable else {
            throw BookSpotlightError.indexingUnavailable
        }

        let previous = lastOperation
        let task = Task {
            _ = await previous?.result
            try await operation(self)
        }
        lastOperation = task
        try await task.value
    }

    static func makeItem(for book: BookSpotlightItem) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = book.title
        attributes.displayName = book.title

        let item = CSSearchableItem(
            uniqueIdentifier: book.id.uuidString,
            domainIdentifier: "books",
            attributeSet: attributes
        )
        item.expirationDate = .distantFuture
        return item
    }
}
