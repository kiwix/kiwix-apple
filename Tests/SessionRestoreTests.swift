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

#if os(macOS)
import CoreGraphics
import Foundation
import Testing
@testable import Kiwix

@MainActor
struct SessionRestoreTests {

    @Test
    func readSessionFromPathWithSpacesAndNonASCII() throws {
        let dirName = "Kiwix Test Café 100% \(UUID().uuidString)"
        let dirURL = FileManager.default.temporaryDirectory
            .appending(path: dirName, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dirURL) }

        let sessionURL = dirURL.appending(path: "session.json", directoryHint: .notDirectory)
        let frameData = try JSONEncoder().encode(CGRect(x: 0, y: 0, width: 800, height: 600))
        let frameJSON = try #require(String(data: frameData, encoding: .utf8))
        let json = """
        [
          {
            "frame": \(frameJSON),
            "identifier": "win-1",
            "keyWindowId": "win-1",
            "menuItemId": "menu-1",
            "otherTabIds": ["win-1"],
            "selectedTabId": "win-1"
          }
        ]
        """
        try Data(json.utf8).write(to: sessionURL)

        let states = SessionRestore.readSessionFrom(file: sessionURL)
        #expect(states.count == 1)
        #expect(states.first?.identifier == "win-1")
        #expect(states.first?.menuItemId == "menu-1")
    }
}
#endif
