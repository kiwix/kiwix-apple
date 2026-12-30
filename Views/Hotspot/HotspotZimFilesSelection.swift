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

import CoreData
import SwiftUI

/// A grid of zim files that are opened, or was open but is now missing.
/// A specific version of ZimFilesOpened, supporting multi selection for HotSpot
struct HotspotZimFilesSelection: View {
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \ZimFile.size, ascending: false)],
        predicate: ZimFile.openedPredicate(),
        animation: .easeInOut
    ) private var zimFiles: FetchedResults<ZimFile>
    @StateObject private var selection: MultiSelectedZimFilesViewModel
    @ObservedObject private var hotspot = HotspotObservable.shared
    @State private var presentedSheet: PresentedSheet?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var hotspotError: (String, String)?
    
    private enum PresentedSheet: Identifiable {
        case shareHotspot(url: URL)
        
        var id: String {
            switch self {
            case .shareHotspot: return "shareHotspot"
            }
        }
    }
    
    init(
        selectionProvider: @MainActor () -> MultiSelectedZimFilesViewModel = { @MainActor in HotspotState.selection }
    ) {
        let selectionInstance = selectionProvider()
        _selection = StateObject(wrappedValue: selectionInstance)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            if zimFiles.isEmpty {
                Message(text: LocalString.zim_file_opened_overlay_no_zim_files_at_all_message)
            } else {
                if #unavailable(iOS 26.0), FeatureFlags.hasLibrary {
                    Text(LocalString.hotspot_select_zim_files_message)
                        .font(.callout)
                }
                if case .started(let address, let qrCodeImage) = hotspot.state {
                    ScrollView {
                        HStack(alignment: .center) {
                            VStack(alignment: .center, spacing: 12) {
                                Spacer()
                                LazyVGrid(
                                    columns: [GridItem(.flexible(minimum: 250, maximum: 303), spacing: 12)],
                                    alignment: .center,
                                    spacing: 12
                                ) {
                                    HotspotDetails(address: address, qrCodeImage: qrCodeImage)
                                }
                                Spacer()
                            }
                        }
                    }
                } else {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)],
                        alignment: .center,
                        spacing: 12
                    ) {
                        ForEach(zimFiles, id: \.fileID) { zimFile in
                            MultiZimFilesSelectionContext(
                                content: {
                                    ZimFileCell(
                                        zimFile,
                                        isSelected: selection.isSelected(zimFile.fileID),
                                        backgroundColoring: CellBackground.hotspotSelectionColorFor
                                    )
                                },
                                zimFile: zimFile,
                                selection: selection
                            )
                        }
                    }
                    .modifier(GridCommon(edges: .all))
                }
            }
        }
        .modifier(ToolbarRoleBrowser())
        .navigationTitle(MenuItem.hotspot.name)
        .modifier(
            NavigationSubtitleModifier(hasZimFiles: !zimFiles.isEmpty, LocalString.hotspot_select_zim_files_message)
        )
        .task {
            // make sure that our selection only contains still existing ZIM files
            selection.intersection(with: Set(zimFiles.map { $0.fileID }))
            if !FeatureFlags.hasLibrary, let brandedZIM = zimFiles.first {
                selection.singleSelect(zimFileId: brandedZIM.fileID)
            }
        }
        .onReceive(hotspot.$state, perform: { state in
            switch state {
            case .started:
                hotspotError = nil
            case .stopped:
                hotspotError = nil
            case let .error(title, description):
                hotspotError = (title, description)
            }
        })
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                AsyncButton {
                    await hotspot.toggleWith(
                        zimFileIds: selection.selectedZimFileIds
                    )
                } label: {
                    Text(hotspot.buttonTitle)
                        .bold()
                    #if os(macOS)
                        .padding(selection.selectedZimFileIds.count == 0 ? .horizontal : .trailing)
                    #endif
                }
#if os(macOS)
                .buttonStyle(.borderless)
#endif
                .disabled(selection.selectedZimFileIds.isEmpty && !hotspot.state.isStarted)
                .modifier(BadgeModifier(count: selection.selectedZimFileIds.count))
            }
        }
        .alert(isPresented: Binding<Bool>.constant($hotspotError.wrappedValue != nil)) {
            
            let settingButton = Alert.Button.default(Text(LocalString.settings_navigation_title), action: {
                dismissAlert()
                NotificationCenter.navigateToHotspotSettings()
            })
            let okButton = Alert.Button.default(Text(LocalString.common_button_ok), action: { dismissAlert() })
            
            #if os(macOS)
            let primary = okButton
            let secondary = settingButton
            #else
            let primary = settingButton
            let secondary = okButton
            #endif
            
            return Alert(title: Text(hotspotError?.0 ?? ""),
                         message: Text(hotspotError?.1 ?? ""),
                         primaryButton: primary,
                         secondaryButton: secondary
            )
        }
    }
    
    private func dismissAlert() {
        hotspotError = nil
        // at the end resetError is also setting hotspotError to nil
        // but it's just too slow for UI
        hotspot.resetError()
    }
}

private struct NavigationSubtitleModifier: ViewModifier {
    private let subtitle: String
    private let hasZimFiles: Bool
    
    init(hasZimFiles: Bool, _ subtitle: String) {
        self.subtitle = subtitle
        self.hasZimFiles = hasZimFiles
    }
    
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), FeatureFlags.hasLibrary, hasZimFiles {
            content
                .navigationSubtitle(subtitle)
        } else {
            content
        }
    }
}
