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

@MainActor
final class WebKitHandlerTests: XCTestCase {

    func testStopBeforeHandlingSuppressesUnsupportedURLError() async throws {
        let handler = KiwixURLSchemeHandler()
        let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        let released = expectation(description: "Handler released the stopped task")
        do {
            let task = StoppedTask(url: try XCTUnwrap(URL(string: "https://example.org")), released: released)
            handler.webView(webView, start: task)
            handler.webView(webView, stop: task)
        }
        await fulfillment(of: [released], timeout: 5)
    }

    func testStopOnErrorResponseSuppressesFinish() async throws {
        let handler = KiwixURLSchemeHandler()
        let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        let received = expectation(description: "Received 404 response")
        let released = expectation(description: "Handler released the stopped task")
        do {
            let task = StoppedTask(url: try XCTUnwrap(URL(string: "zim://missing/item")), released: released)
            task.onResponse = { task, response in
                XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 404)
                handler.webView(webView, stop: task)
                received.fulfill()
            }
            handler.webView(webView, start: task)
        }
        await fulfillment(of: [received, released], timeout: 5)
    }

    func testStopDuringReadDiscardsChunkAndEndsStream() async throws {
        let provider = RecordingProvider()
        provider.stopAt = 1
        var received: [Data] = []

        try await writeContent(from: provider) { received.append($0) }

        XCTAssertEqual(provider.reads, [0, 1])
        XCTAssertEqual(received, [Data([0])])
    }

    func testStoppedTaskDoesNotStartReading() async throws {
        let provider = RecordingProvider()
        provider.active = false

        try await writeContent(from: provider) { _ in XCTFail("Received data after stop") }

        XCTAssertTrue(provider.reads.isEmpty)
    }

    func testStopOnDeliveryPreventsNextRead() async throws {
        let provider = RecordingProvider()

        try await writeContent(from: provider) { _ in provider.active = false }

        XCTAssertEqual(provider.reads, [0])
    }

    func testActiveTaskReceivesAllChunksInOrder() async throws {
        let provider = RecordingProvider()
        var received: [Data] = []

        try await writeContent(from: provider) { received.append($0) }

        XCTAssertEqual(provider.reads, [0, 1, 2])
        XCTAssertEqual(received, [Data([0]), Data([1]), Data([2])])
    }

    private func writeContent(from provider: RecordingProvider, receive: (Data) -> Void) async throws {
        let stream = try XCTUnwrap(DataStream(dataProvider: provider, ranges: [0...0, 1...1, 2...2]))
        try await KiwixURLSchemeHandler.writeContent(
            from: stream,
            isActive: { provider.active },
            receive: receive
        )
    }
}

@MainActor
private final class RecordingProvider: DataProvider {
    var active = true
    var stopAt: UInt?
    var reads: [UInt] = []

    func data(from start: UInt, to end: UInt) async -> URLContent? {
        reads.append(start)
        if start == stopAt { active = false }
        return URLContent(data: Data([UInt8(start)]), start: start, end: end)
    }
}

private final class StoppedTask: NSObject, WKURLSchemeTask {
    let request: URLRequest
    private let released: XCTestExpectation
    var onResponse: ((StoppedTask, URLResponse) -> Void)?

    init(url: URL, released: XCTestExpectation) {
        request = URLRequest(url: url)
        self.released = released
    }

    deinit {
        released.fulfill()
    }

    func didReceive(_ response: URLResponse) {
        guard let onResponse else { return XCTFail("Received response after stop") }
        onResponse(self, response)
    }

    func didReceive(_ data: Data) { XCTFail("Received data after stop") }
    func didFinish() { XCTFail("Finished after stop") }
    func didFailWithError(_ error: Error) { XCTFail("Failed after stop: \(error)") }
}
