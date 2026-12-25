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
//  NavigationViewModelTest.swift
//  UnitTests

#if os(iOS)
import CoreData
#endif
import XCTest
@testable import Kiwix

final class NavigationViewModelTest: XCTestCase {

    func testCloseByNavItem() throws {
        let noItems: [Int] = []
        XCTAssertNil(noItems.closeBy { $0 == 1 })

        let onlyItem = [1]
        XCTAssertNil(onlyItem.closeBy { $0 == 1 })
        XCTAssertEqual(onlyItem.closeBy { $0 == 9 }, 1)

        let items = [1, 2, 3, 4, 5]
        XCTAssertEqual(items.closeBy { $0 == 1 }, 2)
        XCTAssertEqual(items.closeBy { $0 == 2 }, 1)
        XCTAssertEqual(items.closeBy { $0 == 3 }, 2)
        XCTAssertEqual(items.closeBy { $0 == 4 }, 3)
        XCTAssertEqual(items.closeBy { $0 == 5 }, 4)
        XCTAssertEqual(items.closeBy { $0 == 9 }, 5)
    }

#if os(iOS)
    @MainActor
    func testDeallocatesAndStopsObservingOpenURLAfterRelease() async throws {
        let center = NotificationCenter()
        let recorder = LoadRecorder()

        let weakBox = await createAndReleaseObservedViewModel(center: center, recorder: recorder)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(weakBox.value)

        let url = try XCTUnwrap(URL(string: "zim://example/index.html"))
        center.post(name: .openURL, object: nil, userInfo: ["url": url, "inNewTab": false])
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(recorder.entries.isEmpty)
    }

    @MainActor
    func testReobservingOpeningFilesDoesNotDuplicateOpenURLHandling() async throws {
        let center = NotificationCenter()
        let recorder = LoadRecorder()
        let navigation = NavigationViewModel(
            notificationCenter: center,
            loadURL: { tabID, url in
                recorder.entries.append((tabID, url))
            }
        )
        let tabID = try XCTUnwrap(
            try Database.shared.viewContext.fetch(Tab.fetchRequestEmptyTabs()).first?.objectID
        )
        navigation.currentItem = .tab(objectID: tabID)
        navigation.observeOpeningFiles()
        try await Task.sleep(for: .milliseconds(100))
        navigation.observeOpeningFiles()
        try await Task.sleep(for: .milliseconds(100))

        let url = try XCTUnwrap(URL(string: "zim://example/article"))
        center.post(name: .openURL, object: nil, userInfo: ["url": url, "inNewTab": false])

        for _ in 0..<40 where recorder.entries.isEmpty {
            try await Task.sleep(for: .milliseconds(25))
        }
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(recorder.entries.count, 1)
        XCTAssertEqual(recorder.entries.first?.tabID, tabID)
        XCTAssertEqual(recorder.entries.first?.url, url)
    }

    @MainActor
    func testMalformedOpenURLNotificationDoesNotStopObserver() async throws {
        let center = NotificationCenter()
        let recorder = LoadRecorder()
        let navigation = NavigationViewModel(
            notificationCenter: center,
            loadURL: { tabID, url in
                recorder.entries.append((tabID, url))
            }
        )
        let tabID = try XCTUnwrap(
            try Database.shared.viewContext.fetch(Tab.fetchRequestEmptyTabs()).first?.objectID
        )
        navigation.currentItem = .tab(objectID: tabID)
        navigation.observeOpeningFiles()
        try await Task.sleep(for: .milliseconds(100))

        center.post(name: .openURL, object: nil, userInfo: [:])
        try await Task.sleep(for: .milliseconds(50))

        let url = try XCTUnwrap(URL(string: "zim://example/after-invalid"))
        center.post(name: .openURL, object: nil, userInfo: ["url": url, "inNewTab": false])

        for _ in 0..<40 where recorder.entries.isEmpty {
            try await Task.sleep(for: .milliseconds(25))
        }

        XCTAssertEqual(recorder.entries.map(\.url), [url])
    }

    @MainActor
    private func createAndReleaseObservedViewModel(
        center: NotificationCenter,
        recorder: LoadRecorder
    ) async -> WeakBox<NavigationViewModel> {
        let navigation = NavigationViewModel(
            notificationCenter: center,
            loadURL: { tabID, url in
                recorder.entries.append((tabID, url))
            }
        )
        navigation.observeOpeningFiles()
        try? await Task.sleep(for: .milliseconds(100))
        return WeakBox(navigation)
    }
#endif

}

#if os(iOS)
@MainActor
private final class LoadRecorder {
    var entries: [(tabID: NSManagedObjectID, url: URL)] = []
}

@MainActor
private final class WeakBox<Object: AnyObject> {
    weak var value: Object?

    init(_ value: Object) {
        self.value = value
    }
}
#endif
