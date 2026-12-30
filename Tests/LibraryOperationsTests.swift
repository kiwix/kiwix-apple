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

import CoreData
import XCTest
@testable import Kiwix

@MainActor
final class LibraryOperationsTests: XCTestCase {

    func testReValidateContinuesWhenBookmarkBecomesNil() async throws {
        let context = try makeInMemoryContext()
        insertZimFile(into: context, name: "First", isMissing: true)
        insertZimFile(into: context, name: "Second", isMissing: false)
        insertZimFile(into: context, name: "Third", isMissing: true)
        try context.save()

        let fetched = try context.fetch(ZimFile.fetchRequest(predicate: ZimFile.Predicate.isDownloaded()))
        XCTAssertEqual(fetched.count, 3)
        let first = fetched[0]
        let skipped = fetched[1]
        let last = fetched[2]

        var revalidatedIDs: [UUID] = []
        await LibraryOperations.reValidate(context: context) { _, fileID in
            revalidatedIDs.append(fileID)
            if fileID == first.fileID {
                skipped.fileURLBookmark = nil
            }
            return nil
        }

        XCTAssertEqual(revalidatedIDs, [first.fileID, last.fileID])
        XCTAssertFalse(first.isMissing)
        XCTAssertFalse(last.isMissing)
        XCTAssertFalse(context.hasChanges)
    }

    func testReValidateRefreshesBookmarksAndMarksErrorsMissing() async throws {
        struct UnreadableError: Error {}

        let context = try makeInMemoryContext()
        let valid = insertZimFile(into: context, name: "Valid", bookmark: Data("stale".utf8), isMissing: true)
        let missing = insertZimFile(into: context, name: "Missing", isMissing: false)
        let unreadable = insertZimFile(into: context, name: "Unreadable", isMissing: false)
        try context.save()

        let refreshedBookmark = Data("fresh".utf8)
        await LibraryOperations.reValidate(context: context) { _, fileID in
            switch fileID {
            case valid.fileID:
                return refreshedBookmark
            case missing.fileID:
                throw ZimFileOpenError.missing
            default:
                throw UnreadableError()
            }
        }

        XCTAssertFalse(valid.isMissing)
        XCTAssertEqual(valid.fileURLBookmark, refreshedBookmark)
        XCTAssertTrue(missing.isMissing)
        XCTAssertTrue(unreadable.isMissing)
        XCTAssertFalse(context.hasChanges)
    }

    private func makeInMemoryContext() throws -> NSManagedObjectContext {
        let model = try XCTUnwrap(Database.shared.viewContext.persistentStoreCoordinator?.managedObjectModel)
        let container = NSPersistentContainer(name: "DataModel", managedObjectModel: model)
        let description = try XCTUnwrap(container.persistentStoreDescriptions.first)
        description.url = URL(fileURLWithPath: "/dev/null")
        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        if let loadError {
            throw loadError
        }
        return container.viewContext
    }

    @discardableResult
    private func insertZimFile(
        into context: NSManagedObjectContext,
        name: String,
        bookmark: Data = Data("bookmark".utf8),
        isMissing: Bool = false
    ) -> ZimFile {
        let zimFile = ZimFile(context: context)
        zimFile.fileID = UUID()
        zimFile.name = name
        zimFile.fileDescription = ""
        zimFile.languageCode = "eng"
        zimFile.persistentID = name
        zimFile.created = Date(timeIntervalSince1970: 0)
        zimFile.fileURLBookmark = bookmark
        zimFile.isMissing = isMissing
        return zimFile
    }
}
