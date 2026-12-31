/*
 * This file is part of Kiwix for iOS & macOS.
 *
 * Kiwix is free software; you can redistribute it and/or modify it
 * under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * any later version.
 *
 * Kiwix is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
 * General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with Kiwix; If not, see https://www.gnu.org/licenses/.
*/

import CoreData
import SwiftUI
import Combine

struct DownloadTaskCell: View {
    @EnvironmentObject var selection: SelectedZimFileViewModel
    @State private var isHovering: Bool = false
    @State private var downloadState = DownloadState(downloaded: 0, total: 1, resumeData: nil)
    @StateObject private var networkState = DownloadService.shared.networkState
    @State private var downloadNetworkState: DownloadTaskNetworkState = .online

    let downloadZimFile: ZimFile
    private let zimFileID: UUID
    init(_ downloadZimFile: ZimFile) {
        self.downloadZimFile = downloadZimFile
        self.zimFileID = downloadZimFile.fileID
    }

    var body: some View {
        let progress: Progress = {
            let prog = Progress(totalUnitCount: downloadState.total)
            prog.completedUnitCount = downloadState.downloaded
            prog.kind = .file
            prog.fileTotalCount = 1
            prog.fileOperationKind = .downloading
            return prog
        }()
        VStack(spacing: 8) {
            HStack {
                Text(downloadZimFile.name).fontWeight(.semibold).foregroundColor(.primary).lineLimit(1)
                Spacer()
                Favicon(
                    category: Category(rawValue: downloadZimFile.category) ?? .other,
                    sized: 20,
                    imageData: downloadZimFile.faviconData,
                    imageURL: downloadZimFile.faviconURL
                )
            }
            VStack(alignment: .leading, spacing: 4) {
                if downloadZimFile.downloadTask?.error != nil {
                    Text(LocalString.download_task_cell_status_failed)
                } else {
                    switch downloadNetworkState {
                    case .offline:
                        Text(LocalString.download_task_cell_status_paused_device_offline)
                    case .waitingForWifi:
                        Text(LocalString.download_task_cell_status_paused_waiting_for_wifi)
                    case .online:
                        if downloadState.resumeData == nil {
                            Text(LocalString.download_task_cell_status_downloading)
                        } else {
                            // genuinely paused by the user
                            Text(LocalString.download_task_cell_status_paused)
                        }
                    }
                }
                ProgressView(
                    value: Float(downloadState.downloaded),
                    total: Float(downloadState.total)
                )
                .progressViewStyle(.linear)
                Text(progress.localizedAdditionalDescription).animation(.none, value: progress)
            }.font(.caption).foregroundColor(.secondary)
        }
        .padding()
        .background(
            CellBackground.colorFor(
                isHovering: isHovering,
                isSelected: selection.isSelected(downloadZimFile.fileID)
            )
        )
        .clipShape(CellBackground.clipShapeRectangle)
        .onHover { self.isHovering = $0 }
        .onReceive(DownloadService.shared.progress.publisher) { states in
            if !states.isEmpty, let state = states[zimFileID] {
                self.downloadState = state
            }
        }
        .onChange(of: networkState.onlineState, { _, newState in
            Task {
                await updateWith(onlineState: newState)
            }
        })
        .task {
            networkState.startMonitoring()
            await updateWith(onlineState: networkState.onlineState)
        }
    }
    
    @MainActor
    private func updateWith(onlineState: OnlineState) async {
        let zimFileID = downloadZimFile.fileID
        guard let allowsCellular = await DownloadService.shared.allowsCellularAccessFor(zimFileID: zimFileID) else {
            return
        }
        let newDowloadNetworkState = DownloadTaskNetworkState(onlineState: onlineState,
                                                              downloadAllowsCellular: allowsCellular)
        if newDowloadNetworkState != downloadNetworkState {
            downloadNetworkState = newDowloadNetworkState
        }
    }
}

struct DownloadTaskCell_Previews: PreviewProvider {
    static let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
    static let zimFile: ZimFile = {
        let zimFile = ZimFile(context: context)
        zimFile.articleCount = 100
        zimFile.category = "wikipedia"
        zimFile.created = Date()
        zimFile.fileID = UUID()
        zimFile.flavor = "mini"
        zimFile.languageCode = "en"
        zimFile.mediaCount = 100
        zimFile.name = "Wikipedia"
        zimFile.persistentID = ""
        zimFile.size = 1000000000
        zimFile.downloadTask = downloadTask
        return zimFile
    }()
    static let downloadTask: DownloadTask = {
        let downloadTask = DownloadTask(context: context)
        downloadTask.zimFile = zimFile
        return downloadTask
    }()

    static var previews: some View {
        DownloadTaskCell(zimFile)
            .preferredColorScheme(.light)
            .padding()
            .frame(width: 300, height: 125)
            .previewLayout(.sizeThatFits)
        DownloadTaskCell(zimFile)
            .preferredColorScheme(.dark)
            .padding()
            .frame(width: 300, height: 125)
            .previewLayout(.sizeThatFits)
    }
}
