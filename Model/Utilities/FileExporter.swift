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

struct FileExportData {
    let data: Data
    let fileName: String
    let fileExtension: String?

    init(data: Data, fileName: String, fileExtension: String? = "pdf") {
        self.data = data
        self.fileName = fileName
        self.fileExtension = fileExtension
    }
}

enum FileExporter {
    private static let defaultFileName = "article"
    private static let maxFileNameUTF8Bytes = 255

    static func exportFileName(articleTitle: String?, articleURL: URL? = nil) -> String {
        let candidates = [
            articleTitle,
            articleURL?.deletingPathExtension().lastPathComponent
        ]
        return candidates
            .compactMap { $0?.slugifiedFileName }
            .first { !$0.isEmpty } ?? defaultFileName
    }

    static func tempFileFrom(exportData: FileExportData) -> URL? {
        let tempFileName = sanitizedTempFileName(
            fileName: exportData.fileName,
            fileExtension: exportData.fileExtension
        )
        let tempFileURL = URL(temporaryFileWithName: tempFileName)
        guard (try? exportData.data.write(to: tempFileURL)) != nil else {
            return nil
        }
        return tempFileURL
    }

    static func sanitizedTempFileName(fileName: String, fileExtension: String?) -> String {
        let stripped = String(
            fileName
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "/", with: "-")
                .drop(while: { $0 == "." || $0 == "-" })
        )
        let safeBaseName = stripped.isEmpty ? defaultFileName : stripped
        let cleanExtension = fileExtension?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "")
            .drop(while: { $0 == "." })
        let extensionSuffix = if let cleanExtension, !cleanExtension.isEmpty {
            ".\(cleanExtension)"
        } else {
            ""
        }
        return clampedFileName(baseName: safeBaseName, extensionSuffix: extensionSuffix)
    }

    private static func clampedFileName(baseName: String, extensionSuffix: String) -> String {
        let maxBaseBytes = max(0, maxFileNameUTF8Bytes - extensionSuffix.utf8.count)
        guard baseName.utf8.count > maxBaseBytes else {
            return baseName.appending(extensionSuffix)
        }
        var truncated = ""
        for character in baseName {
            let charString = String(character)
            if truncated.utf8.count + charString.utf8.count > maxBaseBytes {
                break
            }
            truncated.append(character)
        }
        let cleaned = truncated.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let finalBase = cleaned.isEmpty ? String(defaultFileName.prefix(maxBaseBytes)) : cleaned
        return finalBase.appending(extensionSuffix)
    }
}
