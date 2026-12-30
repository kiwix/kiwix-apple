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

enum LanguagesConverter {
    static func convert(codes: Set<String>, validCodes: Set<String>) -> Set<String> {
        let invalidCodes = codes.subtracting(validCodes)
        let validatedCodes = codes.intersection(validCodes)
        // try to convert from iso-2 to iso-3 format:
        let converted = invalidCodes.compactMap(Self.convertToAlpha3(from:))
        let convertedValidatedCodes = Set<String>(converted).intersection(validCodes)
        return validatedCodes.union(convertedValidatedCodes)
    }

    static func convertToAlpha3(from alpha2: String) -> String? {
        Locale.LanguageCode(alpha2).identifier(.alpha3)
    }

    static func alpha3Code(from identifier: String) -> String? {
        Locale.Language(identifier: identifier).languageCode?.identifier(.alpha3)
    }

    static func orderedValidCodes(from codes: [String], validCodes: Set<String>) -> [String] {
        let normalized = codes.compactMap { code -> String? in
            if validCodes.contains(code) {
                return code
            }
            if let alpha3 = convertToAlpha3(from: code), validCodes.contains(alpha3) {
                return alpha3
            }
            if let alpha3 = alpha3Code(from: code), validCodes.contains(alpha3) {
                return alpha3
            }
            return nil
        }
        var seen = Set<String>()
        return normalized.filter { seen.insert($0).inserted }
    }
}
