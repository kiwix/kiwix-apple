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
    
    func warningTexts() -> [String] {
        let freeSpaceDesc = ByteCountFormatter.string(fromByteCount: totalFree, countStyle: .file)
        var list: [String] = []
        switch state() {
        case .notEnough:
            list.append(LocalString.zim_file_action_download_warning_message)
            
        case .lessThanAGig:
            list.append(LocalString.zim_file_action_download_warning_message1)
        default:
            assertionFailure("should not be reached")
            return []
        }
        list.append(LocalString.zim_file_action_download_warning_free_space(withArgs: freeSpaceDesc))
        list.append(LocalString.zim_file_action_download_warning_to_be_downloaded(withArgs: fileDesc))
        if 0 < inProgressDownloads {
            list.append(
                LocalString.zim_file_action_download_warning_downloads_in_progress(withArgs: inProgressDesc)
            )
        }
        return list
    }

    func debugLog() -> String {
        "free space: \(freeSpaceDesc) vs: already downloading: \(inProgressDesc) vs: to be downloaded: \(fileDesc)"
    }
    
    private var inProgressDesc: String {
        ByteCountFormatter.string(fromByteCount: inProgressDownloads, countStyle: .file)
    }
    
    private var freeSpaceDesc: String {
        ByteCountFormatter.string(fromByteCount: totalFree, countStyle: .file)
    }
    
    private var fileDesc: String {
        ByteCountFormatter.string(fromByteCount: downloadFile, countStyle: .file)
    }
}
