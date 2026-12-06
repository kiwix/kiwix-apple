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

// swiftlint:disable:next type_name
final class LoadingUI_iPhone_Test: XCTestCase {

    @MainActor
    func testLaunchingApp_onIPhone() throws {
        if !XCUIDevice.shared.orientation.isPortrait {
            XCUIDevice.shared.orientation = .portrait
        }
        
        let app = XCUIApplication()
        app.launchArguments = ["ui-test"]
        app.activate()
        let tabBar = app.tabBars.firstMatch
        let exploreButton = tabBar.buttons["Explore"]
        Wait.inApp(app, forElement: exploreButton)
        XCTAssertTrue(exploreButton.isSelected)
        
        tabBar.buttons["Downloads"].tap()
        tabBar.buttons["Library"].tap()
        tabBar.buttons["Hotspot"].tap()
        exploreButton.tap()
        app.buttons["Done"].tap()
        
        XCTAssertFalse(app.buttons["Go Back"].isEnabled)
        XCTAssertFalse(app.buttons["Search in page"].isEnabled)
        XCTAssertFalse(app.buttons["List"].isEnabled)
        XCTAssertTrue(app.buttons["More"].isEnabled)
        
        app.buttons["More"].firstMatch.tap()
        
        XCTAssertFalse(app.buttons["Random Page"].isEnabled)
        XCTAssertFalse(app.buttons["Share"].isEnabled)
        XCTAssertTrue(app.buttons["Show Bookmarks"].isEnabled)
    }
}
