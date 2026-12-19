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

import Combine
import CoreData
import Defaults
import SwiftUI

// swiftlint:disable file_length

// Details of a one single ZIM file
// swiftlint:disable:next type_body_length
struct ZimFileDetail: View {
    @Default(.downloadUsingCellular) private var downloadUsingCellular
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var navigation: NavigationViewModel
    @Environment(\.openURL) private var openURL
    @ObservedObject var zimFile: ZimFile
    @ObservedObject private var zimIntegrityModel = ZimIntegrityModel()
    @State private var integrityTask: Task<Void, Error>?
    @State private var isPresentingDeleteAlert = false
    @State private var downloadSpaceAlert: SpaceForDownload?
    @State private var isPresentingFileLocator = false
    @State private var isPresentingUnlinkAlert = false
    @State private var isPresentingIntegrityCheckAlert = false
    @State private var isPresentingIntegrityCheckingProgress = false
    @State private var isInDocumentsDirectory = false
    let dismissParent: (() -> Void)? // iOS only

    init(zimFile: ZimFile, dismissParent: (() -> Void)?) {
        self.zimFile = zimFile
        self.dismissParent = dismissParent
    }

    var body: some View {
        #if os(macOS)
        List {
            Section(LocalString.zim_file_list_name_text) { Text(zimFile.name).lineLimit(nil) }.collapsible(false)
            Section(LocalString.zim_file_list_description_text) {
                Text(zimFile.fileDescription).lineLimit(nil)
            }.collapsible(false)
            Section(LocalString.zim_file_list_actions_text) { actions }.collapsible(false)
            sectionContentMacOS()
            Section(LocalString.zim_file_list_info_text) {
                categorySizeCreated
                serviceWorkers
                id
            }.collapsible(false)
            if isIntegrityCheckable(zimFile) {
                Section {
                    integritySection
                }.collapsible(false)
            }
            if isDestroyable(zimFile) {
                Section {
                    destorySection
                }.collapsible(false)
            }
        }
        .safeAreaInset(edge: .top) {
            if zimFile.requiresServiceWorkers {
                VStack(spacing: 0) {
                    ServiceWorkerWarning().padding(6)
                    Divider()
                }.background(.regularMaterial)
            }
        }
        .listStyle(.sidebar)
        .modifier(FileLocator(isPresenting: $isPresentingFileLocator))
        #elseif os(iOS)
        List {
            Section {
                Text(zimFile.name).lineLimit(nil)
                Text(zimFile.fileDescription).lineLimit(nil)
            }
            Section {
                actions.alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            }
            sectionContentIOS()
            Section { categorySizeCreated }
            Section {
                serviceWorkers
            } footer: {
                if zimFile.requiresServiceWorkers {
                    ServiceWorkerWarning()
                }
            }
            Section { id }
            if isIntegrityCheckable(zimFile) {
                Section {
                    integritySection
                }
            }
            if isDestroyable(zimFile) {
                Section { destorySection }
            }
        }
        .listStyle(.insetGrouped)
        .modifier(FileLocator(isPresenting: $isPresentingFileLocator))
        .navigationTitle(zimFile.name)
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(zimFile.publisher(for: \.fileURLBookmark)) { _ in
            Task { @MainActor in
                if let zimFileName = await ZimFileService.shared.getFileURL(
                    zimFileID: zimFile.fileID
                )?.lastPathComponent,
                   let documentDirectoryURL = FileManager.default.urls(
                    for: .documentDirectory, in: .userDomainMask
                   ).first,
                   FileManager.default.fileExists(
                    atPath: documentDirectoryURL.appendingPathComponent(zimFileName).path
                   ) {
                    isInDocumentsDirectory = true
                } else {
                    isInDocumentsDirectory = false
                }
            }
        }
        #endif
    }
  
#if os(macOS)
    @ViewBuilder
    private func sectionContentMacOS() -> some View {
        if let flavor = Flavor(rawValue: zimFile.flavor) {
            Section {
                Text(flavor.help)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                content
            } header: {
                HStack(alignment: .top) {
                    Text(LocalString.zim_file_list_content_text)
                    Spacer()
                    FlavorTag(flavor)
                        .padding(.trailing, 16)
                }
            }
            .collapsible(false)
        } else {
            Section(LocalString.zim_file_list_content_text) {
                content
            }
            .collapsible(false)
        }
    }
#else
    @ViewBuilder
    private func sectionContentIOS() -> some View {
        Section {
            if let flavor = Flavor(rawValue: zimFile.flavor) {
                HStack(alignment: .center) {
                    Text(flavor.help)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                    Spacer()
                    FlavorTag(flavor)
                }
            }
            content
        }
    }
#endif

    @ViewBuilder
    private var actions: some View {
        if zimFile.downloadTask != nil {  // zim file is being downloaded
            DownloadTaskDetail(downloadZimFile: zimFile)
        } else if zimFile.isMissing {  // zim file was opened, but is now missing
            Action(title: LocalString.zim_file_action_locate_title) { isPresentingFileLocator = true }
        } else if zimFile.fileURLBookmark != nil {  // zim file is opened
            Action(title: LocalString.zim_file_action_open_main_page_title) {
                guard let url = await ZimFileService.shared.getMainPageURL(zimFileID: zimFile.fileID) else { return }
                NotificationCenter.openURL(url, inNewTab: true)
                #if os(iOS)
                dismissParent?()
                #endif
            }
            #if os(macOS)
            .buttonStyle(.borderedProminent)
            #endif
            #if os(macOS)
            Action(title: LocalString.zim_file_action_reveal_in_finder_title) {
                guard let url = await ZimFileService.shared.getFileURL(zimFileID: zimFile.fileID) else { return }
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            #endif
        } else if zimFile.downloadURL != nil {  // zim file can be downloaded
            #if os(iOS)
            Toggle(LocalString.zim_file_action_toggle_cellular, isOn: $downloadUsingCellular)
            #endif
            downloadAction
        }
    }
    
    private func isIntegrityCheckable(_ zimFile: ZimFile) -> Bool {
        zimFile.fileURLBookmark != nil && !zimFile.isMissing
    }
    
    @ViewBuilder
    private var integritySection: some View {
        if Device.current == .iPad {
            ZStack {
                checkIntegrityAction
                ZimItegrityAttributeOptional(
                    title: LocalString.zim_file_bool_info_zim_archive_integrity,
                    isIntegrityChecked: zimFile.isIntegrityChecked
                )
            }
        } else {
            ZimItegrityAttributeOptional(
                title: LocalString.zim_file_bool_info_zim_archive_integrity,
                isIntegrityChecked: zimFile.isIntegrityChecked
            )
            checkIntegrityAction
        }
    }
    
    @ViewBuilder
    private var checkIntegrityAction: some View {
        Action(title: checkButtonTitle()) {
            if hasAlertBeforeIntegrityCheck() {
                isPresentingIntegrityCheckAlert = true
            } else {
                checkIntegrity()
            }
        }
        .alert(isPresented: $isPresentingIntegrityCheckAlert) {
            Alert(
                title: Text(LocalString.zim_file_action_integrity_check_alert_title),
                primaryButton: .default(Text(LocalString.zim_file_action_integrity_check_title)) {
                    checkIntegrity()
                },
                secondaryButton: .cancel()
            )
        }
        .alert(LocalString.zim_file_integrity_check_in_progress(withArgs: zimFile.name),
               isPresented: $isPresentingIntegrityCheckingProgress) {
            Button(LocalString.common_button_cancel, role: .cancel) {
               cancelIntegrityCheck()
            }
        }
    }
    
    private func checkButtonTitle() -> String {
        if zimFile.isIntegrityChecked == true {
            LocalString.zim_file_action_integrity_recheck_title
        } else {
            LocalString.zim_file_action_integrity_check_title
        }
    }
    
    private static let alertLimit100MB: UInt64 = 100 * 1024 * 1024
    private func hasAlertBeforeIntegrityCheck() -> Bool {
        zimFile.size >= Self.alertLimit100MB
    }
    
    private func checkIntegrity() {
        isPresentingIntegrityCheckingProgress = true
        integrityTask = Task {
            await zimIntegrityModel.check(zimFiles: [zimFile])
            isPresentingIntegrityCheckingProgress = false
        }
    }
    
    private func cancelIntegrityCheck() {
        integrityTask?.cancel()
        zimIntegrityModel.reset()
        isPresentingIntegrityCheckingProgress = false
    }
    
    private func isDestroyable(_ zimFile: ZimFile) -> Bool {
        if zimFile.isMissing { return true }
        if zimFile.fileURLBookmark != nil { return true }
        return false
    }
    
    @ViewBuilder
    private var destorySection: some View {
#if os(macOS)
        unlinkAction
#elseif os(iOS)
        if isInDocumentsDirectory {
            deleteAction
        } else {
            unlinkAction
        }
#endif
    }

    @ViewBuilder
    private var unlinkAction: some View {
        Action(title: LocalString.zim_file_action_unlink_title, isDestructive: true) {
            isPresentingUnlinkAlert = true
        }.alert(isPresented: $isPresentingUnlinkAlert) {
            Alert(
                title: Text(LocalString.zim_file_action_unlink_title + " " + zimFile.name),
                message: Text(LocalString.zim_file_action_unlink_message),
                primaryButton: .destructive(Text(LocalString.zim_file_action_unlink_button_title)) {
                    Task {
                        await LibraryOperations.unlink(zimFileID: zimFile.fileID)
                        #if os(iOS)
                        dismiss()
                        #endif
                    }
                },
                secondaryButton: .cancel()
            )
        }
    }

    @ViewBuilder
    private var deleteAction: some View {
        Action(title: LocalString.zim_file_action_delete_title, isDestructive: true) {
            isPresentingDeleteAlert = true
        }.alert(isPresented: $isPresentingDeleteAlert) {
            Alert(
                title: Text(LocalString.zim_file_action_delete_title + " " + zimFile.name),
                message: Text(LocalString.zim_file_action_delete_message),
                primaryButton: .destructive(Text(LocalString.zim_file_action_delete_button_title)) {
                    Task {
                        await LibraryOperations.delete(zimFileID: zimFile.fileID)
                        #if os(iOS)
                        dismiss()
                        #endif
                    }
                },
                secondaryButton: .cancel()
            )
        }
    }

    private var downloadAction: some View {
        Action(title: LocalString.zim_file_action_download_title) {
            switch await DownloadService.shared.availableFreeSpaceForDownload(fileSize: zimFile.size) {
            case .unknown, .plenty:
                downloadSpaceAlert = nil
                // start download
                let fileID = zimFile.fileID
                Task {
                    await DownloadService.shared.start(zimFileID: fileID,
                                                       allowsCellularAccess: downloadUsingCellular)
                }
            case let .lessThanAGig(space), let .notEnough(space):
                Log.DownloadService.warning("\(space.debugLog())")
                downloadSpaceAlert = space
            }
        }.alert(
            downloadSpaceAlert?.alertTitle() ?? "",
            item: $downloadSpaceAlert,
            actions: { (space: SpaceForDownload) in
                switch space.state() {
                case .notEnough:
                    Button(role: .cancel, action: {}, label: { Text(LocalString.common_button_abort) })
                    Button(action: {
                        goToSystemStorage()
                    }, label: { Text(LocalString.common_button_storage) })
                case .lessThanAGig:
                    Button(role: .cancel, action: {}, label: { Text(LocalString.common_button_abort) })
                    Button(action: {
                        let fileID = zimFile.fileID
                        Task {
                            await DownloadService.shared.start(
                                zimFileID: fileID,
                                allowsCellularAccess: downloadUsingCellular
                            )
                        }
                    }, label: { Text(LocalString.zim_file_action_download_button_anyway) })
                    Button(action: {
                        goToSystemStorage()
                    }, label: { Text(LocalString.common_button_storage) })
                default:
                    EmptyView()
                }
            },
            message: { space in Text(space.warningTexts().joined(separator: "\n")) })
        #if os(macOS)
        .buttonStyle(.borderedProminent)
        #endif
    }
    
    @ViewBuilder
    private var content: some View {
        Attribute(title: LocalString.zim_file_base_info_attribute_language,
                  detail: zimFile.languageCodesListed)
        if !zimFile.tagsListed.isEmpty {
            Attribute(title: "Tags", detail: zimFile.tagsListed)
        }
        AttributeBool(title: LocalString.zim_file_bool_info_pictures, detail: zimFile.hasPictures)
        AttributeBool(title: LocalString.zim_file_bool_info_videos, detail: zimFile.hasVideos)
        AttributeBool(title: LocalString.zim_file_bool_info_details, detail: zimFile.hasDetails)
        pageAndMediaCounts
    }

    @ViewBuilder
    private var categorySizeCreated: some View {
        Attribute(title: LocalString.zim_file_base_info_attribute_category,
                  detail: Category(rawValue: zimFile.category)?.name)
        Attribute(title: LocalString.zim_file_base_info_attribute_size,
                  detail: Formatter.size.string(fromByteCount: zimFile.size))
        Attribute(title: LocalString.zim_file_base_info_attribute_created,
                  detail: Formatter.dateMedium.string(from: zimFile.created))
    }

    @ViewBuilder
    private var serviceWorkers: some View {
        if zimFile.requiresServiceWorkers {
            AttributeBool(title: LocalString.zim_file_bool_info_require_service_workers,
                          detail: zimFile.requiresServiceWorkers)
        }
    }

    @ViewBuilder
    private var pageAndMediaCounts: some View {
        Attribute(
            title: LocalString.zim_file_counts_pages_count,
            detail: Formatter.number.string(from: NSNumber(value: zimFile.articleCount))
        )
        Attribute(
            title: LocalString.zim_file_counts_media_count,
            detail: Formatter.number.string(from: NSNumber(value: zimFile.mediaCount))
        )
    }

    @ViewBuilder
    private var id: some View {
        Attribute(title: LocalString.zim_file_detail_id_title, detail: String(zimFile.fileID.uuidString.prefix(8)))
    }
    
    private func goToSystemStorage() {
        #if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
            openURL(url)
        }
        #else
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
        #endif
    }
}
// swiftlint:enable file_length
