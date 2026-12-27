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

#if os(iOS)
import Combine
import CoreData
import Defaults
import SwiftUI
import UIKit

// iPhone portrait only
struct CompactTabView: View {
    @EnvironmentObject private var navigation: NavigationViewModel
    @EnvironmentObject private var library: LibraryViewModel
    @StateObject private var closedTabs = ClosedTabsViewModel()
    @State private var presentedSheet: PresentedSheet?
    @ObservedObject private var browser: BrowserViewModel
    @FocusedValue(\.hasZIMFiles) var hasZimFiles
    @FetchRequest(
        sortDescriptors: [],
        predicate: Tab.Predicate.hasZimFile(),
    ) private var tabs: FetchedResults<Tab>
    private let navigateToHotspotSettings = NotificationCenter.default.publisher(for: .navigateToHotspotSettings)
    private let hotspotShareURL = NotificationCenter.default.publisher(for: .hotspotShareURL)
    
    private enum PresentedSheet: Identifiable {
        case library(downloads: Bool)
        case customHotspot // for custom iPhone apps only
        case bookmarks
        case history
        case hotspotShare(url: URL)
        case settings(scrollToHotspot: Bool)
        var id: String {
            switch self {
            case .library(true): return "library-downloads"
            case .library(false): return "library"
            case .hotspotShare: return "hotspot-share"
            case .customHotspot: return "custom-hotspot"
            case .bookmarks: return "bookmarks"
            case .history: return "history"
            case .settings: return "settings"
            }
        }
    }
    
    init(tabID: NSManagedObjectID) {
        self.browser = BrowserViewModel.getCached(tabID: tabID)
    }
    
    private func dismiss() {
        presentedSheet = nil
    }
    
    var body: some View {
        let model = if FeatureFlags.hasLibrary {
            CatalogLaunchViewModel(library: library, browser: browser)
        } else {
            NoCatalogLaunchViewModel(browser: browser)
        }
        Content(
            browser: browser,
            tabID: browser.tabID,
            showLibrary: {
                if presentedSheet == nil {
                    presentedSheet = .library(downloads: false)
                } else { // there's a sheet already presented by the user, do nothing
                }
            },
            showSettings: {
                presentedSheet = .settings(scrollToHotspot: false)
            },
            model: model)
        .id(browser.tabID)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Spacer()
                NavigationButtons(
                    goBack: { [weak browser] in
                        browser?.webView.goBack()
                    },
                    goForward: { [weak browser] in
                        browser?.webView.goForward()
                    })
                SpacerBackCompatible()
                // the tabs button also holds the reopening of closed tabs,
                // therefore it stays around after the last tab was closed
                if tabs.count > 0 || closedTabs.hasClosedTabs {
                    TabsManagerButton(closedTabs: closedTabs)
                    SpacerBackCompatible()
                }
                if FeatureFlags.hasLibrary {
                    Button {
                        presentedSheet = .library(downloads: false)
                    } label: {
                        Label(LocalString.common_tab_menu_library, systemImage: "folder")
                    }.accessibilityIdentifier("Library")
                    SpacerBackCompatible()
                }
                if !Brand.hideTOCButton {
                    OutlineButton(browser: browser)
                    SpacerBackCompatible()
                }
                TabbarMoreMenu(browser: browser, presentHotspot: {
                    presentedSheet = .customHotspot
                }, presentBookmarks: {
                    presentedSheet = .bookmarks
                }, presentHistory: {
                    presentedSheet = .history
                })
                Spacer()
            }
        }
        .sheet(item: $presentedSheet) { presentedSheet in
            switch presentedSheet {
            case .library(downloads: false):
                LibraryTab(dismiss: dismiss)
            case .library(downloads: true):
                LibraryTab(dismiss: dismiss, tabItem: .downloads)
            case .customHotspot:
                SheetContent {
                    HotspotZimFilesSelection()
                }
            case .bookmarks:
                SheetContent { [browser] in
                    BookmarksListing(articleBookmarked: browser.articleBookmarked,
                                     isButtonDisabled: browser.zimFileName.isEmpty,
                                     createBookmark: { [weak browser] in browser?.createBookmark() },
                                     deleteBookmark: { [weak browser] in browser?.deleteBookmark() }
                    )
                }
            case .history:
                SheetContent { [browser] in
                    History(currentZimFileID: browser.zimFileId)
                        .navigationBarTitleDisplayMode(.inline)
                }
            case .hotspotShare(let url):
                // comes from HotspotZimFilesSelection
                ActivityViewController(activityItems: [url].compactMap { $0 })
            case .settings(let scrollToHotspot):
                NavigationStack {
                    Settings(scrollToHotspot: scrollToHotspot).toolbar {
                        ToolbarItem(placement: .destructiveAction) {
                            Button {
                                self.presentedSheet = nil
                            } label: {
                                Text(LocalString.common_button_done).fontWeight(.semibold)
                            }
                        }
                    }
                }
            }
        }
        .onReceive(navigation.showDownloads) { _ in
            switch presentedSheet {
            case .library:
                // switching to the downloads tab
                // is done within Library
                break
            case .hotspotShare, .customHotspot, .bookmarks, .history:
                // doesn't apply
                break
            case .settings, nil:
                presentedSheet = .library(downloads: true)
            }
        }
        .onReceive(hotspotShareURL) { notification in
            guard let url = notification.userInfo?["url"] as? URL else { return }
            presentedSheet = .hotspotShare(url: url)
        }
        .onReceive(navigateToHotspotSettings) { _ in
            presentedSheet = .settings(scrollToHotspot: true)
        }
    }
}

private struct Content<LaunchModel>: View where LaunchModel: LaunchProtocol {
    @ObservedObject var browser: BrowserViewModel
    let tabID: NSManagedObjectID?
    let showLibrary: () -> Void
    let showSettings: () -> Void
    @ObservedObject var model: LaunchModel
    
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @EnvironmentObject private var library: LibraryViewModel
    @EnvironmentObject private var navigation: NavigationViewModel
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \ZimFile.size, ascending: false)],
        predicate: ZimFile.openedPredicate()
    ) private var zimFiles: FetchedResults<ZimFile>
    
    /// this is still hacky a bit, as the change from here re-validates the view
    /// which triggers the model to be revalidated
    @Default(.hasSeenCategories) private var hasSeenCategories

    var body: some View {
        Group {
            // swiftlint:disable:next redundant_discardable_let
            let _ = model.updateWith(hasZimFiles: !zimFiles.isEmpty,
                                     hasSeenCategories: hasSeenCategories)
            switch model.state {
            case .loadingData, .webPage:
                ZStack {
                    LoadingDataView()
                        .opacity(model.state == .loadingData ? 1.0 : 0.0)
                    WebView(browser: browser)
                        .opacity(model.state == .loadingData ? 0.0 : 1.0)
                        .ignoresSafeArea()
                        .overlay {
                            if case .webPage(let isLoading) = model.state, isLoading {
                                LoadingProgressView()
                            }
                        }
                }
            case .catalog(let catalogSequence):
                switch catalogSequence {
                case .fetching:
                    FetchingCatalogView()
                case .list:
                    LocalLibraryList(browser: browser)
                case .welcome(let welcomeViewState):
                    WelcomeCatalog(viewState: welcomeViewState)
                }
            }
        }
        .focusedSceneValue(\.isBrowserURLSet, browser.url != nil)
        .focusedSceneValue(\.canGoBack, browser.canGoBack)
        .focusedSceneValue(\.canGoForward, browser.canGoForward)
        .focusedSceneValue(\.hasZIMFiles, zimFiles.isEmpty == false)
        .modifier(ExternalLinkHandler(externalURL: $browser.externalURL))
        .task { [weak browser] in
            await browser?.updateLastOpened()
        }
        .onDisappear { [weak browser] in
            if tabID != nil {
                browser?.pauseVideoWhenNotInPIP()
                Task { @MainActor [weak browser] in
                    await browser?.persistState()
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !Brand.hideFindInPage {
                    ContentSearchButton(browser: browser)
                }
                Button {
                    showSettings()
                } label: {
                    Label(LocalString.common_tab_menu_settings, systemImage: "gear")
                }
            }
        }
        .onChange(of: scenePhase) { _, newValue in
            if case .active = newValue {
                browser.refreshVideoState()
            }
        }
        .onChange(of: library.state) { _, state in
            guard state == .complete else { return }
            showTheLibrary()
        }
    }

    private func showTheLibrary() {
        guard model.state.shouldShowCatalog else { return }
        if horizontalSizeClass == .regular {
            navigation.currentItem = .explore
        } else {
            showLibrary()
        }
    }
}
#endif
