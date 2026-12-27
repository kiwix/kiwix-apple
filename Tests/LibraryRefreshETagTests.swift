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

//
//  LibraryRefreshETagTests.swift
//  UnitTests

import CoreData
import XCTest
@testable import Kiwix

/// The eTag of the catalog may only be stored once the catalog was saved.
/// Stored earlier, the server answers the next refresh with a 304, and the
/// app reports success although it never loaded that catalog. See: #1920
@MainActor
final class LibraryRefreshETagTests: XCTestCase {

    private let oldETag = "\"old-etag\""
    private let newETag = "\"new-etag\""
    private var defaults: TestDefaults!

    override func setUpWithError() throws {
        try super.setUpWithError()
        CatalogStub.reset()
        defaults = TestDefaults()
        defaults.setup()
        defaults[.libraryETag] = oldETag
        try resetDB()
    }

    override func tearDownWithError() throws {
        CatalogStub.reset()
        defaults = nil
        try resetDB()
        try super.tearDownWithError()
    }

    // MARK: - the eTag follows the saved catalog

    func testETagIsStoredOnceTheCatalogIsSaved() async throws {
        CatalogStub.responses = [.success(body: Self.catalogFeed, eTag: newETag)]

        let viewModel = makeViewModel()
        await viewModel.start(isUserInitiated: true)

        XCTAssertEqual(viewModel.state, .complete)
        XCTAssertEqual(defaults[.libraryETag], newETag)
        XCTAssertEqual(try zimFileCount(), 1)
    }

    func testETagIsNotStoredWhenTheCatalogCannotBeParsed() async throws {
        CatalogStub.responses = [.success(body: Data("not a catalog".utf8), eTag: newETag)]

        let viewModel = makeViewModel()
        await viewModel.start(isUserInitiated: true)

        XCTAssertEqual(viewModel.state, .error)
        XCTAssertEqual(defaults[.libraryETag], oldETag, "the eTag of a catalog we could not read must not be kept")
    }

    func testTheCatalogIsDownloadedAgainAfterAFailedRefresh() async throws {
        // 1) the catalog arrives, but cannot be parsed
        CatalogStub.responses = [.success(body: Data("not a catalog".utf8), eTag: newETag)]
        await makeViewModel().start(isUserInitiated: true)
        XCTAssertEqual(try zimFileCount(), 0)

        // 2) the next refresh still asks with the eTag of the last catalog we saved,
        // so the server sends the catalog again, instead of answering 304
        CatalogStub.responses = [.success(body: Self.catalogFeed, eTag: newETag)]
        let secondViewModel = makeViewModel()
        await secondViewModel.start(isUserInitiated: true)

        XCTAssertEqual(CatalogStub.sentETags, [oldETag, oldETag])
        XCTAssertEqual(secondViewModel.state, .complete)
        XCTAssertEqual(defaults[.libraryETag], newETag)
        XCTAssertEqual(try zimFileCount(), 1)
    }

    // MARK: - recovering from an eTag stored by an earlier version

    func testStaleETagOfAnEmptyLibraryIsDropped() async throws {
        // the eTag of a refresh that failed after the download is already stored,
        // so the server reports that nothing changed, while nothing was ever saved
        CatalogStub.responses = [.notModified]

        let viewModel = makeViewModel()
        await viewModel.start(isUserInitiated: true)

        XCTAssertEqual(viewModel.state, .error, "an empty library must not be reported as complete")
        XCTAssertEqual(defaults[.libraryETag], "", "a 304 over an empty library means the stored eTag is of no use")
    }

    func testNotModifiedIsCompleteWithACatalogInPlace() async throws {
        CatalogStub.responses = [.success(body: Self.catalogFeed, eTag: newETag), .notModified]
        await makeViewModel().start(isUserInitiated: true)

        let secondViewModel = makeViewModel()
        await secondViewModel.start(isUserInitiated: true)

        XCTAssertEqual(secondViewModel.state, .complete)
        XCTAssertEqual(defaults[.libraryETag], newETag, "a 304 over a saved catalog keeps its eTag")
    }

    func testRetrieveErrorKeepsTheStoredETag() async throws {
        CatalogStub.responses = [.status(500)]

        let viewModel = makeViewModel()
        await viewModel.start(isUserInitiated: true)

        XCTAssertEqual(viewModel.state, .error)
        XCTAssertEqual(defaults[.libraryETag], oldETag)
    }

    // MARK: - helpers

    private func makeViewModel() -> LibraryViewModel {
        LibraryViewModel(
            urlSession: CatalogStub.session(),
            processFactory: { LibraryProcess(defaultState: .initial) },
            defaults: defaults,
            categories: CategoriesStub()
        )
    }

    private func zimFileCount() throws -> Int {
        try Database.shared.viewContext.count(for: ZimFile.fetchRequest(predicate: nil))
    }

    private func resetDB() throws {
        _ = try Database.shared.viewContext.execute(
            NSBatchDeleteRequest(
                fetchRequest: NSFetchRequest(entityName: ZimFile.entity().name!)
            )
        )
        Database.shared.viewContext.reset()
    }

    private static let catalogFeed = Data("""
    <feed xmlns="http://www.w3.org/2005/Atom"
          xmlns:dc="http://purl.org/dc/terms/"
          xmlns:opds="http://opds-spec.org/2010/catalog">
      <entry>
        <id>urn:uuid:1ec90eab-5724-492b-9529-893959520de4</id>
        <title>Best of Wikipedia</title>
        <updated>2023-01-07T00:00:00Z</updated>
        <summary>A selection of the best 50,000 Wikipedia articles</summary>
        <language>eng</language>
        <name>wikipedia_en_top</name>
        <flavour>maxi</flavour>
        <category>wikipedia</category>
        <tags>wikipedia;_category:wikipedia;_pictures:yes;_videos:no;_details:yes;_ftindex:yes</tags>
        <articleCount>50001</articleCount>
        <mediaCount>566835</mediaCount>
        <link type="text/html" href="/content/wikipedia_en_top_maxi_2023-01"/>
        <author><name>Wikipedia</name></author>
        <publisher><name>Kiwix</name></publisher>
        <dc:issued>2023-01-07T00:00:00Z</dc:issued>
        <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim"
          href="https://download.kiwix.org/zim/wikipedia/wikipedia_en_top_maxi_2023-01.zim.meta4" length="6515656704"/>
      </entry>
    </feed>
    """.utf8)
}

/// Empty categories, so the refresh takes the branch that looks at the saved ZIM files
private struct CategoriesStub: CategoriesProtocol {
    func has(category: Category, inLanguages langCodes: Set<String>) -> Bool { false }
    func save(_ dictionary: [Category: Set<String>]) { }
    func allCategories() -> [Category] { [] }
}

/// Answers the catalog requests of the tests, and records the eTags they sent
private class CatalogStub: URLProtocol {

    enum Response {
        case success(body: Data, eTag: String?)
        case notModified
        case status(Int)
    }

    nonisolated(unsafe) static var responses: [Response] = []
    nonisolated(unsafe) static var sentETags: [String] = []

    static func reset() {
        responses = []
        sentETags = []
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CatalogStub.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if let eTag = request.value(forHTTPHeaderField: "If-None-Match") {
            Self.sentETags.append(eTag)
        }
        let response = Self.responses.isEmpty ? Response.status(500) : Self.responses.removeFirst()
        switch response {
        case let .success(body, eTag):
            var headers: [String: String] = [:]
            if let eTag {
                headers["Etag"] = eTag
            }
            reply(statusCode: 200, headers: headers, body: body)
        case .notModified:
            reply(statusCode: 304, headers: [:], body: Data())
        case let .status(code):
            reply(statusCode: code, headers: [:], body: Data())
        }
    }

    override func stopLoading() { }

    private func reply(statusCode: Int, headers: [String: String], body: Data) {
        guard let url = request.url,
              let response = HTTPURLResponse(
                url: url,
                statusCode: statusCode,
                httpVersion: "HTTP/1.1",
                headerFields: headers
              ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }
}
