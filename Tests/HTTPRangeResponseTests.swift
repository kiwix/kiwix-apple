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

final class HTTPRangeResponseTests: XCTestCase {
    private let url = URL(string: "zim://example/video")!
    private let metadata = URLContentMetaData(mime: "video/mp4", size: 4, zimTitle: "Test", lastModified: nil)

    func testPartialResponseUsesInclusiveBounds() throws {
        for range: ClosedRange<UInt> in [0...0, 2...3] {
            let response = try XCTUnwrap(HTTPSuccess.response(url: url, metaData: metadata, requestedRange: range))
            XCTAssertEqual(response.statusCode, 206)
            XCTAssertEqual(response.value(forHTTPHeaderField: "Content-Length"), String(range.count))
            let expected = "bytes \(range.lowerBound)-\(range.upperBound)/4"
            XCTAssertEqual(response.value(forHTTPHeaderField: "Content-Range"), expected)
        }
    }

    func testFullResponseHasNoContentRange() throws {
        let response = try XCTUnwrap(HTTPSuccess.response(url: url, metaData: metadata, requestedRange: nil))
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.value(forHTTPHeaderField: "Content-Length"), "4")
        XCTAssertNil(response.value(forHTTPHeaderField: "Content-Range"))
    }

    func testInvalidRangeReturnsBadRequest() throws {
        let error = KiwixURLSchemeHandler.HTTPError.range(.invalid, contentLength: 4)
        let response = try XCTUnwrap(error.response(for: url))
        XCTAssertEqual(response.statusCode, 400)
        XCTAssertNil(response.value(forHTTPHeaderField: "Content-Range"))
    }

    func testUnsatisfiableRangeReportsContentLength() throws {
        let error = KiwixURLSchemeHandler.HTTPError.range(.unsatisfiable, contentLength: 4)
        let response = try XCTUnwrap(error.response(for: url))
        XCTAssertEqual(response.statusCode, 416)
        XCTAssertEqual(response.value(forHTTPHeaderField: "Content-Range"), "bytes */4")
    }
}
