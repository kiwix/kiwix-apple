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

import WebKit
import XCTest
@testable import Kiwix

final class ZimRangeTests: XCTestCase, WKNavigationDelegate {
    private let loaded = XCTestExpectation(description: "Loaded test ZIM")

    @MainActor
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded.fulfill()
    }

    @MainActor
    func testRangeResponse() async throws {
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "test", withExtension: "zim"))
        let metadata = await ZimFileService.getMetaData(url: file)
        let id = try XCTUnwrap(metadata?.fileID)
        let bookmark = await ZimFileService.getFileURLBookmarkData(for: file)
        try await ZimFileService.shared.revalidate(fileURLBookmark: XCTUnwrap(bookmark), for: id)
        addTeardownBlock { await ZimFileService.shared.close(fileID: id) }
        let page = await ZimFileService.shared.getMainPageURL(zimFileID: id)
        let url = try XCTUnwrap(page)
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(KiwixURLSchemeHandler(), forURLScheme: "zim")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.load(URLRequest(url: url))
        await fulfillment(of: [loaded], timeout: 10)

        let content = await ZimFileService.shared.getURLContent(url: url)
        let bytes = try XCTUnwrap(content?.data)
        let size = bytes.count
        guard size >= 8 else { return XCTFail("Expected at least eight bytes in the test page") }
        for (header, expected) in [
            ("bytes=0-0", 0...0),
            ("bytes=2-7", 2...7),
            ("bytes=\(size - 3)-", (size - 3)...(size - 1)),
            ("bytes=-5", (size - 5)...(size - 1)),
            ("bytes=\(size - 1)-\(size + 10)", (size - 1)...(size - 1))
        ] {
            let response = try await fetch(header, in: webView)
            XCTAssertEqual(response["status"] as? Int, 206, header)
            XCTAssertEqual(response["length"] as? String, String(expected.count), header)
            let contentRange = "bytes \(expected.lowerBound)-\(expected.upperBound)/\(size)"
            XCTAssertEqual(response["range"] as? String, contentRange, header)
            XCTAssertEqual(response["body"] as? [UInt8], Array(bytes[expected]), header)
        }

        let response = try await fetch("bytes=\(size)-", in: webView)
        XCTAssertEqual(response["status"] as? Int, 416)
        XCTAssertEqual(response["range"] as? String, "bytes */\(size)")
        XCTAssertEqual(response["body"] as? [UInt8], [])
    }

    @MainActor
    private func fetch(_ range: String, in webView: WKWebView) async throws -> [String: Any] {
        let result = try await webView.callAsyncJavaScript("""
            const response = await fetch(location.href, {headers: {Range: range}, cache: 'no-store'});
            return {
                status: response.status,
                length: response.headers.get('Content-Length'),
                range: response.headers.get('Content-Range'),
                body: Array.from(new Uint8Array(await response.arrayBuffer()))
            };
            """, arguments: ["range": range], contentWorld: .page)
        return try XCTUnwrap(result as? [String: Any])
    }
}
