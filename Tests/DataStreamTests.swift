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

final class DataStreamTests: XCTestCase {

    func test_empty_data() async throws {
        let data = Data()
        XCTAssertNil(
            DataStream(
                dataProvider: MockDataProvider(data: data),
                ranges: []
            )
        )
    }

    func test_small_data() async throws {
        let data = Data("small test data".utf8)
        let dataStream = DataStream(
            dataProvider: MockDataProvider(data: data),
            ranges: ByteRanges.rangesFor(contentLength: UInt(data.count),
                                         rangeSize: 256)
        )!
        var outData = Data()
        for try await subData in dataStream {
            outData.append(subData)
        }
        XCTAssertEqual(data, outData)
    }

    func test_small_data_with_large_rangeSize_returns_in_one_chunk() async throws {
        let data = Data("small test data".utf8)
        let dataStream = DataStream(
            dataProvider: MockDataProvider(data: data),
            ranges: ByteRanges.rangesFor(contentLength: UInt(data.count),
                                         rangeSize: 2_000_000)
        )!
        let exp = expectation(description: "data in one chunk")
        exp.expectedFulfillmentCount = 1
        for try await subData in dataStream {
            // make sure the first chunk is already matching the full expected data
            XCTAssertEqual(subData, data)
            exp.fulfill()
        }
        await fulfillment(of: [exp], timeout: 0)
    }

    func test_large_data() async throws {
        var largeString = ""
        let value = UUID().uuidString
        for _ in 0...100_000 {
            largeString.append(value)
        }
        let data = largeString.data(using: .utf8)!
        let dataStream = DataStream(
            dataProvider: MockDataProvider(data: data),
            ranges: ByteRanges.rangesFor(contentLength: UInt(data.count),
                                         rangeSize: 256)
        )!
        var outData = Data()
        for try await subData in dataStream {
            outData.append(subData)
        }
        XCTAssertEqual(data, outData)
    }

    func test_nil_first_chunk_throws_instead_of_ending_stream() async throws {
        let recorder = RangeRecorder()
        let provider = ClosureDataProvider { start, end in
            await recorder.record(start...end)
            return nil
        }
        let dataStream = DataStream(dataProvider: provider, ranges: [0...3, 4...7])!
        var iterator = dataStream.makeAsyncIterator()

        do {
            _ = try await iterator.next()
            XCTFail("Expected DataStreamError.missingChunk to be thrown")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .missingChunk(start: 0, end: 3))
        }

        let afterError = try await iterator.next()
        XCTAssertNil(afterError)
        let recorded = await recorder.ranges
        XCTAssertEqual(recorded, [0...3])
    }

    func test_nil_chunk_mid_stream_throws_and_stops_remaining_ranges() async throws {
        let recorder = RangeRecorder()
        let firstChunk = Data("abcd".utf8)
        let provider = ClosureDataProvider { start, end in
            await recorder.record(start...end)
            return start == 0 ? firstChunk : nil
        }
        let ranges = ByteRanges.rangesFor(contentLength: 9, rangeSize: 4)
        let dataStream = DataStream(dataProvider: provider, ranges: ranges)!

        var received = Data()
        do {
            for try await chunk in dataStream {
                received.append(chunk)
            }
            XCTFail("Expected DataStreamError.missingChunk to be thrown on truncated read")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .missingChunk(start: 4, end: 7))
        }

        XCTAssertEqual(received, firstChunk)
        let recorded = await recorder.ranges
        XCTAssertEqual(recorded, [0...3, 4...7])
    }

    func test_provider_error_propagates_and_stops_remaining_ranges() async throws {
        let recorder = RangeRecorder()
        let provider = ClosureDataProvider { start, end in
            await recorder.record(start...end)
            if start > 0 {
                throw SampleProviderError.readFailed
            }
            return Data("abcd".utf8)
        }
        let dataStream = DataStream(dataProvider: provider, ranges: [0...3, 4...7, 8...9])!
        var iterator = dataStream.makeAsyncIterator()

        let first = try await iterator.next()
        XCTAssertEqual(first, Data("abcd".utf8))

        do {
            _ = try await iterator.next()
            XCTFail("Expected SampleProviderError.readFailed to propagate")
        } catch let error as SampleProviderError {
            XCTAssertEqual(error, .readFailed)
        }

        let afterError = try await iterator.next()
        XCTAssertNil(afterError)
        let recorded = await recorder.ranges
        XCTAssertEqual(recorded, [0...3, 4...7])
    }

    func test_direct_content_provider_reads_valid_chunks() async throws {
        let payload = Data("abcdefghij".utf8)
        let tempURL = try makeTempFile(contents: payload)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let directAccess = try XCTUnwrap(DirectAccessInfo(path: tempURL.path, offset: 0))
        let provider = ZimDirectContentProvider(directAccess: directAccess, contentSize: UInt(payload.count))
        let ranges = ByteRanges.rangesFor(contentLength: UInt(payload.count), rangeSize: 4)
        let dataStream = DataStream(dataProvider: provider, ranges: ranges)!

        var collected = Data()
        var chunkBounds: [(UInt, UInt)] = []
        for try await content in dataStream {
            collected.append(content.data)
            chunkBounds.append((content.start, content.end))
        }

        XCTAssertEqual(collected, payload)
        XCTAssertEqual(chunkBounds.map(\.0), [0, 4, 8])
        XCTAssertEqual(chunkBounds.map(\.1), [3, 7, 9])
    }

    func test_direct_content_provider_missing_file_throws() async throws {
        let missingPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).bin").path
        let directAccess = try XCTUnwrap(DirectAccessInfo(path: missingPath, offset: 0))
        let provider = ZimDirectContentProvider(directAccess: directAccess, contentSize: 10)
        let dataStream = DataStream(dataProvider: provider, ranges: [0...3, 4...7])!

        do {
            for try await _ in dataStream {}
            XCTFail("Expected missing file read to throw")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .missingChunk(start: 0, end: 3))
        }
    }

    func test_direct_content_provider_truncated_file_throws() async throws {
        let tempURL = try makeTempFile(contents: Data("abcdef".utf8))
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let directAccess = try XCTUnwrap(DirectAccessInfo(path: tempURL.path, offset: 0))
        let provider = ZimDirectContentProvider(directAccess: directAccess, contentSize: 10)
        let ranges = ByteRanges.rangesFor(contentLength: 10, rangeSize: 4)
        let dataStream = DataStream(dataProvider: provider, ranges: ranges)!

        var received = Data()
        do {
            for try await content in dataStream {
                received.append(content.data)
            }
            XCTFail("Expected truncated file read to throw")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .truncatedChunk(start: 4, end: 7, expected: 4, actual: 2))
        }

        XCTAssertEqual(received, Data("abcd".utf8))
    }

    func test_direct_content_provider_out_of_bounds_or_large_end_safe() async throws {
        let tempURL = try makeTempFile(contents: Data("abcdefghij".utf8))
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let directAccess = try XCTUnwrap(DirectAccessInfo(path: tempURL.path, offset: 0))
        let provider = ZimDirectContentProvider(directAccess: directAccess, contentSize: 10)

        let clamped = try await provider.data(from: 8, to: UInt.max)
        XCTAssertEqual(clamped?.data, Data("ij".utf8))
        XCTAssertEqual(clamped?.start, 8)
        XCTAssertEqual(clamped?.end, 9)

        do {
            _ = try await provider.data(from: 10, to: 12)
            XCTFail("Expected out-of-range start to throw")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .missingChunk(start: 10, end: 12))
        }

        do {
            _ = try await provider.data(from: 5, to: 2)
            XCTFail("Expected inverted range to throw")
        } catch let error as DataStreamError {
            XCTAssertEqual(error, .missingChunk(start: 5, end: 2))
        }
    }

    private func makeTempFile(contents: Data) throws -> URL {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("datastream-\(UUID().uuidString).bin")
        try contents.write(to: tempURL)
        return tempURL
    }
}

private enum SampleProviderError: Error, Equatable, Sendable {
    case readFailed
}

private actor RangeRecorder {
    private(set) var ranges: [ClosedRange<UInt>] = []

    func record(_ range: ClosedRange<UInt>) {
        ranges.append(range)
    }
}

private struct ClosureDataProvider: DataProvider {
    typealias Element = Data
    let handler: @Sendable (UInt, UInt) async throws -> Data?

    func data(from start: UInt, to end: UInt) async throws -> Data? {
        try await handler(start, end)
    }
}

private struct MockDataProvider: DataProvider {
    typealias Element = Data
    let data: Data

    func data(from start: UInt, to end: UInt) async throws -> Data? {
        let range = Range<Int>(uncheckedBounds: (Int(start), Int(end+1)))
        return data.subdata(in: range)
    }
}
