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

/// Async reading data in chunks via LibZim
/// to be used with ``DataStream``
struct ZimContentProvider: DataProvider {
    
    typealias Element = URLContent
    private let url: URL

    init(for url: URL) {
        self.url = url
    }

    func data(from start: UInt, to end: UInt) async throws -> URLContent? {
        await ZimFileService.shared.getURLContent(url: url, start: start, end: end)
    }
}

/// Async reading data in chunks directly from the file system
/// to be used with ``DataStream``
struct ZimDirectContentProvider: DataProvider {

    typealias Element = URLContent
    private let directAccess: DirectAccessInfo
    private let contentSize: UInt

    init(directAccess: DirectAccessInfo, contentSize: UInt) {
        self.directAccess = directAccess
        self.contentSize = contentSize
    }

    func data(from start: UInt, to end: UInt) async throws -> URLContent? {
        try await withCheckedThrowingContinuation { continuation in
            Task.detached(priority: .utility) {
                do {
                    guard start < contentSize, start <= end else {
                        throw DataStreamError.missingChunk(start: start, end: end)
                    }
                    guard let handle = FileHandle(forReadingAtPath: directAccess.path) else {
                        throw DataStreamError.missingChunk(start: start, end: end)
                    }
                    defer { try? handle.close() }
                    let (seekOffset, seekOverflow) = directAccess.offset.addingReportingOverflow(start)
                    guard !seekOverflow else {
                        throw DataStreamError.missingChunk(start: start, end: end)
                    }
                    try handle.seek(toOffset: UInt64(seekOffset))
                    let remaining = contentSize - start
                    let requestedSpan = end - start
                    let byteCount = remaining - 1 <= requestedSpan ? remaining : requestedSpan + 1
                    guard let dataLength = Int(exactly: byteCount) else {
                        throw DataStreamError.missingChunk(start: start, end: end)
                    }
                    let readData = try handle.read(upToCount: dataLength)
                    guard let data = readData, data.count == dataLength else {
                        throw DataStreamError.truncatedChunk(
                            start: start,
                            end: end,
                            expected: dataLength,
                            actual: readData?.count ?? 0
                        )
                    }
                    let contentEnd = start + UInt(data.count) - 1
                    let content: URLContent? = URLContent(data: data, start: start, end: contentEnd)
                    continuation.resume(returning: content)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
