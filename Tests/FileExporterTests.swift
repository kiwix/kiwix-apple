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

struct FileExporterTests {

    @Test(arguments: [
        ("Hello, World! (2025)", "hello-world-2025"),
        ("Café", "café"),
        ("東京", "東京"),
        ("Москва", "москва"),
        ("العربية", "العربية"),
        ("हिन्दी", "हिन्दी"),
        ("Ελλάδα", "ελλάδα"),
        ("C++ / 東京 2025", "c-東京-2025"),
        ("Cafe\u{0301}", "café"),
        ("\u{0301}Title", "title"),
        ("???", "")
    ])
    func slugifiedFileNamePreservesUnicodeScripts(input: String, expected: String) {
        #expect(input.slugifiedFileName == expected)
    }

    @Test
    func exportFileNameFallsBackWhenTitleStripsToEmpty() throws {
        let articleURL = try #require(URL(string: "zim://1234/A/Sample_Page.html"))
        #expect(FileExporter.exportFileName(articleTitle: "東京", articleURL: articleURL) == "東京")
        #expect(FileExporter.exportFileName(articleTitle: "???", articleURL: articleURL) == "sample-page")
        let rootURL = try #require(URL(string: "zim://1234/"))
        #expect(FileExporter.exportFileName(articleTitle: "???", articleURL: rootURL) == "article")
        #expect(FileExporter.exportFileName(articleTitle: "", articleURL: nil) == "article")
    }

    @Test
    func tempFileFromHandlesEmptyFallbackAndLongUnicodeNames() throws {
        let data = Data("pdf".utf8)
        let dotFileFallback = FileExporter.tempFileFrom(
            exportData: FileExportData(data: data, fileName: "", fileExtension: "pdf")
        )
        let dotURL = try #require(dotFileFallback)
        defer { try? FileManager.default.removeItem(at: dotURL) }
        #expect(dotURL.lastPathComponent == "article.pdf")

        let noExtFallback = FileExporter.tempFileFrom(
            exportData: FileExportData(data: data, fileName: "", fileExtension: nil)
        )
        let noExtURL = try #require(noExtFallback)
        defer { try? FileManager.default.removeItem(at: noExtURL) }
        #expect(noExtURL.lastPathComponent == "article")

        let longTitle = String(repeating: "東京", count: 100)
        let longFile = FileExporter.tempFileFrom(
            exportData: FileExportData(data: data, fileName: longTitle, fileExtension: "pdf")
        )
        let longURL = try #require(longFile)
        defer { try? FileManager.default.removeItem(at: longURL) }
        #expect(longURL.lastPathComponent.hasSuffix(".pdf"))
        #expect(longURL.lastPathComponent.utf8.count <= 255)
    }
}
