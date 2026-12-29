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

final class TabCacheTests: XCTestCase {
    private final class Model {}

    @MainActor
    func testSwitchingTabsReusesBothModels() {
        let cache = TabCache<Int, Model>()
        let first = cache.model(for: 1) { Model() }
        let second = cache.model(for: 2) { Model() }

        XCTAssertFalse(first === second)
        XCTAssertTrue(cache.model(for: 1) { Model() } === first)
        XCTAssertTrue(cache.model(for: 2) { Model() } === second)
    }

    @MainActor
    func testCloseReturnsModelOnceAndAllowsImmediateReplacement() {
        let cache = TabCache<Int, Model>()
        let original = cache.model(for: 1) { Model() }

        XCTAssertTrue(cache.remove(1) === original)
        XCTAssertNil(cache.remove(1))
        let replacement = cache.model(for: 1) { Model() }
        XCTAssertFalse(replacement === original)
    }

    @MainActor
    func testBulkRemovalReturnsOnlyClosedModelsOnce() {
        let cache = TabCache<Int, Model>()
        let first = cache.model(for: 1) { Model() }
        let kept = cache.model(for: 2) { Model() }
        let last = cache.model(for: 3) { Model() }

        let removed = cache.removeAll(except: [2])
        XCTAssertEqual(removed.count, 2)
        XCTAssertTrue(removed.contains { $0 === first })
        XCTAssertTrue(removed.contains { $0 === last })
        XCTAssertTrue(cache.removeAll(except: [2]).isEmpty)
        XCTAssertTrue(cache.model(for: 2) { Model() } === kept)
        XCTAssertTrue(cache.removeAll(except: []).first === kept)
    }
}
