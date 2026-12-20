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

final class ZimRangeTests: XCTestCase {
    func testArchiveReadsInclusiveRange() async throws {
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "test", withExtension: "zim"))
        let metadata = await ZimFileService.getMetaData(url: file)
        let id = try XCTUnwrap(metadata?.fileID)
        let bookmark = await ZimFileService.getFileURLBookmarkData(for: file)
        try await ZimFileService.shared.revalidate(fileURLBookmark: XCTUnwrap(bookmark), for: id)
        addTeardownBlock { await ZimFileService.shared.close(fileID: id) }
        let page = await ZimFileService.shared.getMainPageURL(zimFileID: id)
        let url = try XCTUnwrap(page)

        let content = await ZimFileService.shared.getURLContent(url: url)
        let bytes = try XCTUnwrap(content?.data)
        guard bytes.count >= 8 else { return XCTFail("Expected at least eight bytes in the test page") }

        let provider = ZimContentProvider(for: url)
        let first = await provider.data(from: 0, to: 0)
        XCTAssertEqual(first?.data, bytes.subdata(in: 0..<1))
        let part = await provider.data(from: 2, to: 7)
        XCTAssertEqual(part?.data, bytes.subdata(in: 2..<8))
    }

    func testDirectReadsInclusiveRangeAtFileOffset() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data("xABCDy".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let access = try XCTUnwrap(DirectAccessInfo(path: file.path(percentEncoded: false), offset: 1))
        let provider = ZimDirectContentProvider(directAccess: access, contentSize: 4)
        let first = await provider.data(from: 0, to: 0)
        XCTAssertEqual(first?.data, Data("A".utf8))
        let part = await provider.data(from: 2, to: 3)
        XCTAssertEqual(part?.data, Data("CD".utf8))
    }
}
