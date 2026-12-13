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

enum ByteRanges {
    enum RequestError: Error {
        case invalid
        case unsatisfiable
    }

    static func requestedRange(in request: URLRequest, contentLength: UInt) throws -> ClosedRange<UInt>? {
        guard request.httpMethod == "GET",
              let header = request.value(forHTTPHeaderField: "Range"),
              header.prefix(6).lowercased() == "bytes=",
              !header.contains(",") else {
            // Serve the full response for unsupported units and multipart requests.
            return nil
        }
        let bounds = header.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard bounds.count == 2 else { throw RequestError.invalid }

        if bounds[0].isEmpty {
            let suffix = try bytePosition(bounds[1])
            guard suffix > 0, contentLength > 0 else { throw RequestError.unsatisfiable }
            return (contentLength - min(suffix, contentLength))...(contentLength - 1)
        }

        let start = try bytePosition(bounds[0])
        let end = bounds[1].isEmpty ? UInt.max : try bytePosition(bounds[1])
        guard start <= end else { throw RequestError.invalid }
        guard start < contentLength else { throw RequestError.unsatisfiable }
        return start...min(end, contentLength - 1)
    }

    private static func bytePosition(_ value: Substring) throws -> UInt {
        guard !value.isEmpty, value.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            throw RequestError.invalid
        }
        // A decimal position may exceed UInt, but cannot address a byte beyond the item.
        return UInt(value) ?? .max
    }

    static func rangesFor(contentLength: UInt, rangeSize size: UInt, start: UInt = 0) -> [ClosedRange<UInt>] {
        guard size > 0 else {
            return []
        }
        let end = start + contentLength
        return stride(from: start, to: end, by: UInt.Stride(size)).map { point in
            let endOfRange = min(end - 1, point + size - 1)
            return point...endOfRange
        }
    }
}
