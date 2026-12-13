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

import os
import WebKit

final class KiwixURLSchemeHandler: NSObject, WKURLSchemeHandler {
    static let ZIMScheme = "zim"
    @MainActor private var startedTasks: [Int: Bool] = [:]

    // MARK: Life cycle

    @MainActor
    private func startFor(_ hashValue: Int) {
        startedTasks[hashValue] = true
    }

    @MainActor
    private func isStartedFor(_ hashValue: Int) -> Bool {
        startedTasks[hashValue] != nil
    }

    @MainActor
    private func stopFor(_ hashValue: Int) {
        startedTasks.removeValue(forKey: hashValue)
    }

    @MainActor
    private func stopAll() {
        startedTasks.removeAll()
    }

    @MainActor
    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        stopFor(urlSchemeTask.hash)
    }

    @MainActor
    func didFailProvisionalNavigation() {
        stopAll()
    }

    @MainActor
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard isStartedFor(urlSchemeTask.hash) == false else { return }
        startFor(urlSchemeTask.hash)
        Task { @MainActor in
            await handle(task: urlSchemeTask)
        }
    }

    @MainActor
    private func handle(task urlSchemeTask: WKURLSchemeTask) async {
        let request = urlSchemeTask.request
        guard let url = request.url?.updatedToZIMSheme(), url.isZIMURL else {
            urlSchemeTask.didFailWithError(URLError(.unsupportedURL))
            stopFor(urlSchemeTask.hash)
            return
        }
        guard let metaData = await contentMetaData(for: url) else {
            sendHTTPErrorResponse(urlSchemeTask, url: url, status: .code404)
            return
        }
        let requestedRange: ClosedRange<UInt>?
        do {
            requestedRange = try ByteRanges.requestedRange(in: request, contentLength: metaData.size)
        } catch ByteRanges.RequestError.unsatisfiable {
            sendHTTPErrorResponse(urlSchemeTask, url: url, status: .code416,
                                  headers: ["Content-Range": "bytes */\(metaData.size)"])
            return
        } catch {
            sendHTTPErrorResponse(urlSchemeTask, url: url, status: .code400)
            return
        }

        guard let dataStream = await dataStream(for: url, metaData: metaData, requestedRange: requestedRange) else {
            sendHTTPErrorResponse(urlSchemeTask, url: url, status: .code404)
            return
        }
        
        // send the headers
        guard isStartedFor(urlSchemeTask.hash) else { return }
        guard let responseHeaders = HTTPSuccess.response(
            url: url,
            metaData: metaData,
            requestedRange: requestedRange
        ) else {
            urlSchemeTask.didFailWithError(URLError(.badServerResponse, userInfo: ["url": url]))
            stopFor(urlSchemeTask.hash)
            return
        }
        urlSchemeTask.didReceive(responseHeaders)

        // send the data
        do {
            try await writeContent(to: urlSchemeTask, from: dataStream)
            guard isStartedFor(urlSchemeTask.hash) else { return }
            urlSchemeTask.didFinish()
        } catch {
            guard isStartedFor(urlSchemeTask.hash) else { return }
            urlSchemeTask.didFailWithError(URLError(.badServerResponse, userInfo: ["url": url]))
        }
        stopFor(urlSchemeTask.hash)
    }

    // MARK: Reading content

    private func dataStream(
        for url: URL,
        metaData: URLContentMetaData,
        requestedRange: ClosedRange<UInt>?
    ) async -> DataStream<URLContent>? {
        let dataProvider: any DataProvider<URLContent>
        let ranges: [ClosedRange<UInt>] = rangesForDataStreaming(metaData, requestedRange: requestedRange)
        if metaData.isMediaType, let directAccess = await directAccessInfo(for: url) {
            dataProvider = ZimDirectContentProvider(directAccess: directAccess,
                                                    contentSize: metaData.size)
        } else {
            dataProvider = ZimContentProvider(for: url)
        }
        return DataStream(dataProvider: dataProvider, ranges: ranges)
    }
    
    /// The list of ranges we should use to stream data
    /// - Parameter metaData: the URLContentMetaData from the ZIM file content
    /// - Returns: If the data is larger than 2MB, it returns the "chunks" that should be read,
    /// otherwise returns a single chunk for the requested bytes.
    private func rangesForDataStreaming(
        _ metaData: URLContentMetaData,
        requestedRange: ClosedRange<UInt>?
    ) -> [ClosedRange<UInt>] {
        let size2MB: UInt = 2_097_152 // 2MB
        if let requested = requestedRange {
            return ByteRanges.rangesFor(
                contentLength: requested.fullRangeSize,
                rangeSize: size2MB,
                start: requested.lowerBound
            )
        } else {
            return ByteRanges.rangesFor(contentLength: metaData.size, rangeSize: size2MB)
        }
    }

    private func contentMetaData(for url: URL) async -> URLContentMetaData? {
        await ZimFileService.shared.getContentMetaData(url: url)
    }

    private func directAccessInfo(for url: URL) async -> DirectAccessInfo? {
        await ZimFileService.shared.getDirectAccessInfo(url: url)
    }

    // MARK: Writing content
    
    private func writeContent(
        to urlSchemeTask: WKURLSchemeTask,
        from dataStream: DataStream<URLContent>
    ) async throws {
        for try await urlContent in dataStream {
            await MainActor.run {
                guard isStartedFor(urlSchemeTask.hash) else { return }
                urlSchemeTask.didReceive(urlContent.data)
            }
        }
    }

    // MARK: Error response

    @MainActor
    private func sendHTTPErrorResponse(
        _ urlSchemeTask: WKURLSchemeTask,
        url: URL,
        status: StatusCode,
        headers: [String: String]? = nil
    ) {
        guard isStartedFor(urlSchemeTask.hash) else { return }
        if let response = HTTPURLResponse(
            url: url,
            statusCode: status.rawValue,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) {
            urlSchemeTask.didReceive(response)
            urlSchemeTask.didFinish()
        } else {
            urlSchemeTask.didFailWithError(URLError(.badServerResponse, userInfo: ["url": url]))
        }
        stopFor(urlSchemeTask.hash)
    }

    private enum StatusCode: Int {
        case code400 = 400
        case code404 = 404
        case code416 = 416
    }
}
