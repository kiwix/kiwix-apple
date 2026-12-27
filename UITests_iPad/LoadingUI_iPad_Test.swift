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
@MainActor final class LoadingUI_iPad_Test: XCTestCase {
    
    func testClearApp() throws {
        let app = XCUIApplication()
        app.launchArguments = ["ui-test"]
        app.activate()
        
        if !XCUIDevice.shared.orientation.isLandscape {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        
        if !app.buttons["opened"].exists {
            // show sidebar if needed
            app.navigationBars.buttons.firstMatch.tap()
        }
        
        let closeAllBtn = app.buttons["close-all-tabs-menu-button"]
        if closeAllBtn.exists {
            closeAllBtn.tap()
            let closeBtn = app.buttons["close-all-tabs-button"]
            closeBtn.tap()
        }
        print("Finished: \(#function)")
        
        app.terminate()
        
        try launchingViaURL(app)
    }

    func launchingViaURL(_ app: XCUIApplication) throws {
        let app = XCUIApplication()
        app.launchArguments = ["ui-test"]
        openTestZIM(app)
        
        switchToAnotherPage(app)
        
        // open another tab as well
        let openMainPageButton = app.buttons["Open Main Page"]
        app.buttons["opened"].tap()
        app.buttons["Open: Kiwix iOS #1835 reproduction"].tap()
        Wait.inApp(app, forElement: openMainPageButton, timeout: 120)
        openMainPageButton.tap()
        // wait for the page to load
        print(app.state.rawValue)
        let webView = app.webViews.firstMatch
        Wait.inApp(app, forElement: webView)
        let installLink = app.links["Test A"].firstMatch
        Wait.inApp(app, forElement: installLink, timeout: 180)

        print("Finished: \(#function)")
        
        app.terminate()
        
        try afterRelaunch(app)
    }
    
    func afterRelaunch(_ app: XCUIApplication) throws {
        app.activate()
        
        assertMainPageSelected(app)
        switchToAnotherPage(app)
        
        app.buttons["bookmarks"].tap()
        app.buttons["history"].tap()
        app.buttons["opened"].tap()
        app.buttons["categories"].tap()
        app.buttons["downloads"].tap()
        app.buttons["hotspot"].tap()
        app.buttons["settings"].tap()
        app.buttons["donation"].tap()
        app.buttons["close_payment_button"].tap()
        
        print("Finished: \(#function)")
        
        app.terminate()
        
        try foregroundViaDeeplink(app)
    }
    
    func foregroundViaDeeplink(_ app: XCUIApplication) throws {
        app.activate()
        XCUIDevice.shared.press(.home)
        XCUIDevice.shared.press(.home)

        openTestZIM(app)
        assertMainPageSelected(app)
        
        print("Finished: \(#function)")
    }
    
    // MARK: helpers
    
    private func openTestZIM(_ app: XCUIApplication) {
        let testURL = Bundle.init(for: LoadingUI_iPad_Test.self).url(
            forResource: "test",
            withExtension: "zim",
            subdirectory: nil,
            localization: nil
        )
        XCTAssertNotNil(testURL)
        app.open(testURL!)
        print(app.wait(for: .runningForeground, timeout: 30))
    }
    
    private func assertMainPageSelected(_ app: XCUIApplication) {
        print(app.wait(for: .runningForeground, timeout: 30))
        print(app.state.rawValue)
        let zimFileTab = app.collectionViews["Sidebar"].cells.buttons["Kiwix iOS issue #1835 reproduction"].firstMatch
        Wait.inApp(app, forElement: zimFileTab, timeout: 120)
        XCTAssert(zimFileTab.isSelected)
    }
    
    private func switchToAnotherPage(_ app: XCUIApplication) {
        print(app.wait(for: .runningForeground, timeout: 30))
        print(app.state.rawValue)
        let webView = app.webViews.firstMatch
        Wait.inApp(app, forElement: webView)
        let installLink = app.links["Test A"].firstMatch
        Wait.inApp(app, forElement: installLink, timeout: 180)
        installLink.tap()
        Wait.inApp(app, forElement: webView)
        // make sure that the page is loaded
        Wait.inApp(app, forElement: app.links["« index"].firstMatch, timeout: 180)
    }
}
