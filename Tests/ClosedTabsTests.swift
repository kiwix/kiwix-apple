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
//  ClosedTabsTests.swift
//  UnitTests

import CoreData
import XCTest
@testable import Kiwix

@MainActor
final class ClosedTabsTests: XCTestCase {

    private var context: NSManagedObjectContext!

    override func setUpWithError() throws {
        try super.setUpWithError()
        guard let model = NSManagedObjectModel.mergedModel(from: [Bundle.main]) else {
            throw XCTSkip("the Core Data model is not available in this test host")
        }
        let container = NSPersistentContainer(name: "DataModel", managedObjectModel: model)
        // the same throw away store the app uses while testing
        let description = NSPersistentStoreDescription(url: URL(fileURLWithPath: "/dev/null"))
        container.persistentStoreDescriptions = [description]
        container.loadPersistentStores { _, error in
            if let error {
                XCTFail("could not load the test store: \(error)")
            }
        }
        context = container.viewContext
    }

    override func tearDownWithError() throws {
        context = nil
        try super.tearDownWithError()
    }

    // MARK: - helpers

    @discardableResult
    private func makeZimFile(isMissing: Bool = false) -> ZimFile {
        let zimFile = ZimFile(context: context)
        zimFile.created = Date()
        zimFile.fileDescription = "a test ZIM file"
        zimFile.fileID = UUID()
        zimFile.languageCode = "eng"
        zimFile.name = "Test ZIM"
        zimFile.persistentID = UUID().uuidString
        zimFile.isMissing = isMissing
        return zimFile
    }

    private func makeTab(zimFile: ZimFile?, title: String?, state: Data?) -> Tab {
        let tab = Tab(context: context)
        tab.created = Date()
        tab.lastOpened = Date()
        tab.title = title
        tab.interactionState = state
        tab.zimFile = zimFile
        return tab
    }

    private func closedTabs() throws -> [ClosedTab] {
        try context.fetch(ClosedTab.fetchRequest(
            sortDescriptors: [NSSortDescriptor(key: "closedAt", ascending: false)]
        ))
    }

    // MARK: - recording

    func testClosingATabKeepsItsStateToBeReopened() throws {
        let zimFile = makeZimFile()
        let state = Data("back forward list".utf8)
        let tab = makeTab(zimFile: zimFile, title: "Science", state: state)

        ClosedTabsService.record(tab: tab, in: context)
        context.delete(tab)
        try context.save()

        let closed = try XCTUnwrap(closedTabs().first)
        XCTAssertEqual(closed.title, "Science")
        XCTAssertEqual(closed.interactionState, state)
        XCTAssertEqual(closed.zimFile, zimFile)
    }

    func testEmptyTabIsNotKept() throws {
        let tab = makeTab(zimFile: nil, title: nil, state: nil)
        ClosedTabsService.record(tab: tab, in: context)
        try context.save()
        XCTAssertTrue(try closedTabs().isEmpty)
    }

    func testTabOfAMissingZimFileIsNotKept() throws {
        let tab = makeTab(zimFile: makeZimFile(isMissing: true), title: "Gone", state: nil)
        ClosedTabsService.record(tab: tab, in: context)
        try context.save()
        XCTAssertTrue(try closedTabs().isEmpty)
    }

    func testOnlyTheLatestOnesAreKept() throws {
        let zimFile = makeZimFile()
        let overTheLimit = ClosedTabsService.maxCount + 3
        for index in 0..<overTheLimit {
            let tab = makeTab(zimFile: zimFile, title: "Tab \(index)", state: nil)
            ClosedTabsService.record(tab: tab,
                                     in: context,
                                     now: Date(timeIntervalSince1970: TimeInterval(index)))
            context.delete(tab)
        }
        try context.save()

        let closed = try closedTabs()
        XCTAssertEqual(closed.count, ClosedTabsService.maxCount)
        // the most recently closed one is kept, the oldest ones are dropped
        XCTAssertEqual(closed.first?.title, "Tab \(overTheLimit - 1)")
        XCTAssertEqual(closed.last?.title, "Tab \(overTheLimit - ClosedTabsService.maxCount)")
    }

    // MARK: - reopening

    func testReopeningRestoresTheTabAndRemovesTheEntry() throws {
        let zimFile = makeZimFile()
        let state = Data("back forward list".utf8)
        let tab = makeTab(zimFile: zimFile, title: "Science", state: state)
        ClosedTabsService.record(tab: tab, in: context)
        context.delete(tab)
        try context.save()

        let closed = try XCTUnwrap(closedTabs().first)
        let reopenedID = try XCTUnwrap(ClosedTabsService.reopen(closed, in: context))
        let reopened = try XCTUnwrap(context.existingObject(with: reopenedID) as? Tab)

        XCTAssertEqual(reopened.title, "Science")
        XCTAssertEqual(reopened.interactionState, state)
        XCTAssertEqual(reopened.zimFile, zimFile)
        // it can only be reopened once
        XCTAssertTrue(try closedTabs().isEmpty)
    }

    func testReopeningTakesTheMostRecentlyClosedTab() throws {
        let zimFile = makeZimFile()
        let older = makeTab(zimFile: zimFile, title: "Older", state: nil)
        ClosedTabsService.record(tab: older, in: context, now: Date(timeIntervalSince1970: 100))
        context.delete(older)
        let newer = makeTab(zimFile: zimFile, title: "Newer", state: nil)
        ClosedTabsService.record(tab: newer, in: context, now: Date(timeIntervalSince1970: 200))
        context.delete(newer)
        try context.save()

        let reopenedID = try XCTUnwrap(ClosedTabsService.reopenMostRecent(in: context))
        let reopened = try XCTUnwrap(context.existingObject(with: reopenedID) as? Tab)
        XCTAssertEqual(reopened.title, "Newer")
        XCTAssertEqual(try closedTabs().count, 1)
    }

    func testNothingToReopen() throws {
        XCTAssertNil(ClosedTabsService.reopenMostRecent(in: context))
    }

    func testClosedTabOfADeletedZimFileIsDropped() throws {
        let zimFile = makeZimFile()
        let tab = makeTab(zimFile: zimFile, title: "Science", state: nil)
        ClosedTabsService.record(tab: tab, in: context)
        context.delete(tab)
        try context.save()

        let closed = try XCTUnwrap(closedTabs().first)
        // the ZIM file goes missing after the tab was closed
        zimFile.isMissing = true
        try context.save()

        XCTAssertNil(ClosedTabsService.reopen(closed, in: context))
        XCTAssertTrue(try closedTabs().isEmpty)
    }

    func testDeletingAZimFileRemovesItsClosedTabs() throws {
        let zimFile = makeZimFile()
        let tab = makeTab(zimFile: zimFile, title: "Science", state: nil)
        ClosedTabsService.record(tab: tab, in: context)
        context.delete(tab)
        try context.save()
        XCTAssertEqual(try closedTabs().count, 1)

        context.delete(zimFile)
        try context.save()
        XCTAssertTrue(try closedTabs().isEmpty)
    }
}
