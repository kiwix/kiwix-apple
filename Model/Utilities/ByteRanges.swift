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

    static func length(of range: ClosedRange<UInt>) -> UInt {
        range.upperBound - range.lowerBound + 1
    }

    static func requestedRange(
        in request: URLRequest,
        contentLength: UInt
    ) throws(RequestError) -> ClosedRange<UInt>? {
        guard request.httpMethod == "GET", let header = request.value(forHTTPHeaderField: "Range") else {
            return nil
        }
        let parts = header.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].lowercased() == "bytes", !parts[1].contains(",") else {
            // Unsupported unit or multipart request.
            // https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Range#syntax
            return nil
        }
        let bounds = parts[1].split(separator: "-", omittingEmptySubsequences: false)
        guard bounds.count == 2 else { throw RequestError.invalid }

        let start: UInt
        let end: UInt
        if bounds[0].isEmpty {
            let suffix = try bytePosition(bounds[1])
            start = contentLength - min(suffix, contentLength)
            end = .max
        } else {
            start = try bytePosition(bounds[0])
            if bounds[1].isEmpty {
                end = .max
            } else {
                end = try bytePosition(bounds[1])
            }
            guard start <= end else { throw RequestError.invalid }
        }

        guard start < contentLength else { throw RequestError.unsatisfiable }
        return start...min(end, contentLength - 1)
    }

    private static func bytePosition(_ value: Substring) throws(RequestError) -> UInt {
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
