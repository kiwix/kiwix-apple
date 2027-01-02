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
import Testing
@testable import Kiwix

@MainActor
struct FilePathTests {
    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "Kiwix Café 100% literal%20 \(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @Test
    func createAndUpdateCookies() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "zimCookies.json")
        let id = UUID()
        for value in ["first", "updated"] {
            let expected = [id: value]
            await CookiePersistenceInFiles.saveToFile(expected, fileURL: file)
            let data = try Data(contentsOf: file)
            let stored = try JSONDecoder().decode([UUID: String].self, from: data)
            #expect(stored == expected)
            let persistence = CookiePersistenceInFiles(fileURL: file)
            #expect(persistence.load() == expected)
        }
    }

    @Test
    func moveDiagnosticFile() throws {
        let source = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: source) }
        let folder = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let destination = folder.appending(path: "diag.test")
        try DownloadDiagnostics.writeAndMoveTestFile(
            tempDir: source.path(percentEncoded: false), destination: destination
        )
        let data = try Data(contentsOf: destination)
        #expect(data == Data("test".utf8))
        let remaining = try FileManager.default.contentsOfDirectory(atPath: source.path(percentEncoded: false))
        #expect(remaining.isEmpty)
    }

    @Test
    func preserveExistingDiagnosticDestination() throws {
        let source = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: source) }
        let folder = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let destination = folder.appending(path: "diag.test")
        let original = Data("existing".utf8)
        try original.write(to: destination)
        let tempDir = source.path(percentEncoded: false)
        #expect(throws: (any Error).self) {
            try DownloadDiagnostics.writeAndMoveTestFile(tempDir: tempDir, destination: destination)
        }
        let data = try Data(contentsOf: destination)
        #expect(data == original)
        let remaining = try FileManager.default.contentsOfDirectory(atPath: tempDir)
        #expect(remaining.isEmpty)
    }
}
