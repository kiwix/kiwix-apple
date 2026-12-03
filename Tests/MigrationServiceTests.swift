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
final class MigrationServiceTests: XCTestCase {

    func test_no_migrations() {
        let service = MigrationService(migrations: [])
        XCTAssertTrue(service.migrateAll(using: MockUserDefaults()))
    }

    func test_one_successful_migration() {
        var migrationCount = 0
        let successMigration = Migration(userDefaultsKey: "success") {
            migrationCount += 1
            return true
        }
        let service = MigrationService(migrations: [successMigration])
        let mockUserDefaults = MockUserDefaults()
        XCTAssertTrue(service.migrateAll(using: mockUserDefaults))
        XCTAssertEqual(migrationCount, 1)
        // doing it again should also succeed
        XCTAssertTrue(service.migrateAll(using: mockUserDefaults))
        // but should be processed only one time
        XCTAssertEqual(migrationCount, 1)
    }

    func test_already_migrated() {
        var migrationCount = 0
        let testKey = "already_processed"
        let migration = Migration(userDefaultsKey: testKey, migration: {
            migrationCount += 1
            return true
        })
        let service = MigrationService(migrations: [migration])
        let savedAsDone = [testKey: true]
        XCTAssertTrue(service.migrateAll(using: MockUserDefaults(values: savedAsDone)))
        XCTAssertEqual(migrationCount, 0)
    }

    func test_one_failing_migration() {
        let failingMigration = Migration(userDefaultsKey: "failing") {
            return false
        }
        let service = MigrationService(migrations: [failingMigration])
        XCTAssertFalse(service.migrateAll(using: MockUserDefaults()))
    }

    func test_a_mix_of_successful_and_failing_migrations() {
        var failingMigrationCount = 0
        let failingMigration = Migration(userDefaultsKey: "failing") {
            failingMigrationCount += 1
            return false
        }
        var successMigrationCount = 0
        let successMigration = Migration(userDefaultsKey: "success") {
            successMigrationCount += 1
            return true
        }
        let service = MigrationService(migrations: [failingMigration, successMigration])
        let mockUserDefaults = MockUserDefaults()
        XCTAssertFalse(service.migrateAll(using: mockUserDefaults))
        XCTAssertEqual(failingMigrationCount, 1)
        XCTAssertEqual(successMigrationCount, 1)
        // by running it again, it should re-process only the failed one
        XCTAssertFalse(service.migrateAll(using: mockUserDefaults))
        XCTAssertEqual(failingMigrationCount, 2)
        XCTAssertEqual(successMigrationCount, 1)
    }

    func test_schemeToZIM_migrates_kiwix_bookmarks() throws {
        let context = try makeInMemoryContext()
        let kiwixBookmark = makeBookmark(
            in: context,
            url: URL(string: "kiwix://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Article")!
        )
        let zimBookmark = makeBookmark(
            in: context,
            url: URL(string: "zim://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Other")!
        )
        try context.save()

        let defaults = MockUserDefaults()
        let service = MigrationService(migrations: [Migrations.schemeToZIM(using: context)])

        XCTAssertTrue(service.migrateAll(using: defaults))
        XCTAssertTrue(defaults.bool(forKey: "migrate_scheme_to_zim"))
        XCTAssertEqual(
            kiwixBookmark.articleURL,
            URL(string: "zim://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Article")!
        )
        XCTAssertEqual(
            zimBookmark.articleURL,
            URL(string: "zim://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Other")!
        )
    }

    func test_schemeToZIM_returns_false_and_retries_after_save_failure() throws {
        let context = try makeInMemoryContext()
        let kiwixBookmark = makeBookmark(
            in: context,
            url: URL(string: "kiwix://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Article")!
        )
        try context.save()

        context.shouldFailSave = true
        let defaults = MockUserDefaults()
        let service = MigrationService(migrations: [Migrations.schemeToZIM(using: context)])

        XCTAssertFalse(service.migrateAll(using: defaults))
        XCTAssertFalse(defaults.bool(forKey: "migrate_scheme_to_zim"))
        XCTAssertFalse(context.hasChanges)
        XCTAssertEqual(
            kiwixBookmark.articleURL,
            URL(string: "kiwix://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Article")!
        )

        context.shouldFailSave = false
        XCTAssertTrue(service.migrateAll(using: defaults))
        XCTAssertTrue(defaults.bool(forKey: "migrate_scheme_to_zim"))
        XCTAssertEqual(
            kiwixBookmark.articleURL,
            URL(string: "zim://64C3EA1A-5161-2B94-1F50-606DA5EC0035/wb/Article")!
        )
    }

    private func makeInMemoryContext() throws -> FailingSaveContext {
        let model = try XCTUnwrap(Database.shared.viewContext.persistentStoreCoordinator?.managedObjectModel)
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        try coordinator.addPersistentStore(
            ofType: NSInMemoryStoreType,
            configurationName: nil,
            at: nil,
            options: nil
        )
        let context = FailingSaveContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        return context
    }

    private func makeBookmark(in context: NSManagedObjectContext, url: URL) -> Bookmark {
        let bookmark = Bookmark(context: context)
        bookmark.articleURL = url
        bookmark.title = "Test"
        bookmark.created = Date(timeIntervalSince1970: 0)
        return bookmark
    }

}

private enum SaveFailure: Error {
    case simulated
}

private final class FailingSaveContext: NSManagedObjectContext {
    var shouldFailSave = false

    override func save() throws {
        if shouldFailSave {
            throw SaveFailure.simulated
        }
        try super.save()
    }
}

private final class MockUserDefaults: UserDefaulting {
    private var values: [String: Bool]

    init(values: [String: Bool] = [:]) {
        self.values = values
    }

    func bool(forKey defaultName: String) -> Bool {
        values[defaultName] ?? false
    }
    
    func setValue(_ value: Any?, forKey key: String) {
        values[key] = (value as? Bool) ?? false
    }
}
