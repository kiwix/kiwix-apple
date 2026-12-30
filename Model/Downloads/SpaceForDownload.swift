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

struct SpaceForDownload: Identifiable {
    enum State {
        case unknown
        case plenty
        case lessThanAGig(SpaceForDownload)
        case notEnough(SpaceForDownload)
    }
    let id = UUID()
    
    let totalFree: Int64
    let inProgressDownloads: Int64
    let downloadFile: Int64
    var remaining: Int64 {
        totalFree - downloadFile - inProgressDownloads
    }
    
    func state() -> State {
        if remaining < 0 {
            return .notEnough(self)
        }
        if remaining < 1_000_000_000 { // 1 GB
            return .lessThanAGig(self)
        }
        return .plenty
    }
    
    func alertTitle() -> String {
        switch state() {
        case .notEnough:
            return LocalString.zim_file_action_download_alert_title
        case .lessThanAGig:
            return LocalString.zim_file_action_download_warning_title
        default:
            assertionFailure("should not be reached")
            return ""
        }
    }
    
    func warningTexts() -> [String] {
        let freeStorageDesc = ByteCountFormatter.string(fromByteCount: totalFree, countStyle: .file)
        var list: [String] = []
        switch state() {
        case .notEnough:
            list.append(LocalString.zim_file_action_download_alert_message)
            
        case .lessThanAGig:
            list.append(LocalString.zim_file_action_download_warning_message)
        default:
            assertionFailure("should not be reached")
            return []
        }
        list.append("") // create an empty line on purpose
        list.append(LocalString.zim_file_action_download_warning_free_storage(withArgs: freeStorageDesc))
        list.append(LocalString.zim_file_action_download_warning_storage_required(withArgs: requiredStorageDesc))
        return list
    }

    func debugLog() -> String {
        [
            "free storage:",
            freeSpaceDesc,
            "vs already downloading:",
            inProgressDesc,
            "vs to be downloaded:",
            toDownloadDesc
        ].joined(
            separator: " "
        )
    }
    
    private var inProgressDesc: String {
        ByteCountFormatter.string(fromByteCount: inProgressDownloads, countStyle: .file)
    }
    
    private var freeSpaceDesc: String {
        ByteCountFormatter.string(fromByteCount: totalFree, countStyle: .file)
    }
    
    private var toDownloadDesc: String {
        ByteCountFormatter.string(fromByteCount: downloadFile, countStyle: .file)
    }
    
    private var requiredStorageDesc: String {
        ByteCountFormatter.string(fromByteCount: downloadFile + inProgressDownloads, countStyle: .file)
    }
}
