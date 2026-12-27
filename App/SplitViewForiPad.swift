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
import CoreData
import Foundation
import SwiftUI
import Defaults

struct SplitViewForiPadContainer: View {
    @EnvironmentObject var navigation: NavigationViewModel
    var body: some View {
        if case .loading = navigation.currentItem {
            LoadingDataView()
                .task { [weak navigation] in
                    navigation?.observeOpeningFiles()
                }
        } else {
            SplitViewForiPad()
        }
    }
}

@MainActor
struct SplitViewForiPad: View { // swiftlint:disable:this type_body_length
    @EnvironmentObject var navigation: NavigationViewModel
    @StateObject private var closedTabs = ClosedTabsViewModel()
    @State private var columnVisibility: NavigationSplitViewVisibility = Defaults[.ipadSplitViewVisibility]
    @State private var allSections: [MenuSection] = MenuSection.allMenuSections
    @State private var menuDict: [MenuSection: [MenuItem]] = MenuSection.staticDictionary
    @State private var selection: MenuItem? {
        didSet {
            Log.Navigation.debug("\(#file) \(#function): \(selection.debugDescription)")
        }
    }
    @State private var selectedLang: String = Defaults[.libraryLanguageCodes].first ?? "eng"
    @State private var navPath = NavigationPath()
    @State private var titleUpdate: (NSManagedObjectID, String)?
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(key: "created", ascending: true)],
        predicate: Tab.Predicate.notMissing(),
        animation: .easeInOut
    ) private var tabs: FetchedResults<Tab>
    private let selectFileById = NotificationCenter.default.publisher(for: .selectFile)
    @State private var hasZimFiles: Bool?
    @State private var navigateToHotspotSettingsTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $selection) {
                ForEach(allSections) { (section: MenuSection) in
                    sectionFor(section)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle(Brand.appName)
            .toolbar { [weak navigation] in
                if hasNonEmptyTab() || closedTabs.hasClosedTabs {
                    Menu {
                        if hasNonEmptyTab() {
                            Button(role: .destructive) {
                                Task { [weak navigation] in
                                    await navigation?.deleteAllTabs(keepEmpty: true)
                                }
                            } label: {
                                Label(LocalString.common_tab_menu_close_all, systemImage: "xmark.square.fill")
                            }
                            .accessibilityIdentifier("close-all-tabs-button")
                        }
                        RecentlyClosedTabsMenu(closedTabs: closedTabs)
                    } label: {
                        Label(LocalString.common_tab_menu_close_all, systemImage: "xmark.square")
                    }.accessibilityIdentifier("close-all-tabs-menu-button")
                }
            }
        } detail: {
            NavigationStack(path: $navPath) {
                switch selection {
                case .tab(let tabID):
                    BrowserTab(tabID: tabID, didChangeTitle: { (updatedTabId: NSManagedObjectID, newTitle: String) in
                        titleUpdate = (updatedTabId, newTitle)
                    }).id(tabID)
                case .bookmarks:
                    Bookmarks()
                case .history:
                    History()
                case .library:
                    ZimFilesOpened()
                case .explore:
                    CategoriesGrid(dismiss: nil)
                case .downloads:
                    ZimFilesDownloads(dismiss: nil)
                case let .settings(scrollToHotspot):
                    Settings(scrollToHotspot: scrollToHotspot)
                case .donation:
                    // this won't be triggered
                    EmptyView()
                case .hotspot:
                    HotspotZimFilesSelection()
                case nil:
                    LoadingDataView()
                        .animation(nil, body: { _ in })
                }
            }.animation(.easeInOut(duration: 0.2), value: selection)
        }
        .task {
            if let currentItem = navigation.currentItem {
                // set up the default selection
                // as direct opening a file (when the app is not launched)
                // won't trigger .onChange(of: navigation.currentItem)
                Log.Navigation.debug("\(#file) set up the default selection")
                updateSelection(currentItem)
            } else if let navItem = Defaults[.savedMenuNavigation]?.navigationItem {
                // restore navigation point from saved selection
                Log.Navigation.debug("\(#file) restore navigation point from saved selection")
                updateSelection(navItem)
            } else {
                Log.Navigation.error("\(#file) no navigation item found")
            }
            if case let .tab(selectedTabId) = selection {
                BrowserTabPreloader.shared.start(with: tabs, selectedTabId: selectedTabId)
            }
            showDonationButton()
            await observeHasZimFiles()
            observeNavigateToHotspotSettings()
        }
        .onChange(of: navigation.currentItem) { _, newValue in
            Log.Navigation.debug("\(#file) \(#function) update selection")
            updateSelection(newValue)
        }
        // open file details, after importing file
        .onReceive(selectFileById, perform: { notification in
            guard let fileId = notification.userInfo?["fileId"] as? UUID else {
                return
            }
            navPath.append(fileId)
        })
        .onChange(of: columnVisibility) {
            Defaults[.ipadSplitViewVisibility] = columnVisibility
        }
        .onChange(of: scenePhase) { old, new in
            switch (old, new) {
            case (.active, .inactive):
                Defaults[.ipadSplitViewVisibility] = columnVisibility
                if let selection {
                    Defaults[.savedMenuNavigation] = selection
                }
            case (_, .inactive):
                columnVisibility = Defaults[.ipadSplitViewVisibility]
            default:
                break
            }
        }
        .onDisappear {
            navigateToHotspotSettingsTask?.cancel()
            navigateToHotspotSettingsTask = nil
        }
    }
    
    private func hasNonEmptyTab() -> Bool {
        tabs.contains { tab in
            tab.zimFile != nil
        }
    }
    
    @ViewBuilder
    private func sectionFor(_ section: MenuSection) -> some View {
        if section == .tabs {
            Section {
                ForEach(tabs) { (tab: Tab) in
                    NavigationLink(value: MenuItem.tab(objectID: tab.objectID)) {
                        labelFor(tab: tab)
                    }
                    .id(tab.id)
                    .accessibilityIdentifier(tab.title ?? LocalString.common_tab_menu_new_tab)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) { [weak navigation] in
                        if tab.zimFile != nil {
                            Button(role: .destructive) {
                                Task { [weak navigation] in
                                    navigation?.currentItem = selection?.navigationItem
                                    await navigation?.deleteTab(tabID: tab.objectID)
                                }
                            } label: {
                                Label(LocalString.sidebar_view_navigation_button_close, systemImage: "xmark")
                            }
                        }
                    }
                }
            }
        } else {
            if let sectionItems: [MenuItem] = menuDict[section] {
                Section {
                    ForEach(sectionItems, id: \.id) { (item: MenuItem) in
                        navigationLinkFor(item: item)
                            .id(item.id)
                            .accessibilityIdentifier(item.accessibilityIdentifier)
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func navigationLinkFor(item: MenuItem) -> some View {
        if case .donation = item {
            Button {
                // trigger the donation pop-up, but do not select the menu item itself
                NotificationCenter.openDonations()
            } label: {
                labelFor(item: .donation)
            }
        } else {
            NavigationLink(value: item) {
                labelFor(item: item)
            }
            .id(item.id)
        }
    }
    
    @ViewBuilder
    private func labelFor(tab: Tab) -> some View {
        let labelText: String = {
            if let (updatedTabId, updatedTabTitle) = titleUpdate,
               updatedTabId == tab.objectID {
                return updatedTabTitle
            } else {
                return tab.title ?? LocalString.common_tab_menu_new_tab
            }
        }()

        Label {
            Text(labelText)
                .lineLimit(1)
                .truncationMode(.tail)
        } icon: {
            iconImageFor(tab: tab)
                .resizable()
                .frame(maxWidth: 22, maxHeight: 22)
                .clipShape(RoundedRectangle(cornerSize: CGSize(width: 3, height: 3)))
        }
        .accessibilityIdentifier(labelText)
    }

    private func iconImageFor(tab: Tab) -> Image {
        let categoryImage: UIImage?
        if let zimFile = tab.zimFile, let category = Category(rawValue: zimFile.category) {
            if let imgData = zimFile.faviconData,
               let image = UIImage(data: imgData) {
                categoryImage = image
            } else {
                categoryImage = UIImage(named: category.icon)
            }
        } else {
            categoryImage = nil
        }
        
        if let categoryImage {
            return Image(uiImage: categoryImage)
        } else {
            return Image(systemName: "square")
        }
    }
    
    @ViewBuilder
    private func labelFor(item: MenuItem) -> some View {
        let isSelected: Bool = item == selection
        switch item {
        case .tab:
            // we use labelFor(tab:) instead
            EmptyView()
        case .donation:
            Label {
                Text(item.name)
            } icon: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Color.red)
                    .symbolVariant(isSelected ? .fill : .none)
                    .modifier(Symbol26Vairant())
            }
        default:
            switch item.icon {
            case .system(let systemImage):
                Label(item.name, systemImage: systemImage)
                    .symbolVariant(isSelected ? .fill : .none)
                    .modifier(Symbol26Vairant())
            case .image(let imageName):
                Label(item.name, image: imageName)
                    .symbolVariant(isSelected ? .fill : .none)
                    .modifier(Symbol26Vairant())
            }
        }
    }
    
    private static func allItems() -> [MenuItem] {
        if FeatureFlags.hasLibrary {
            return [.bookmarks, .history, .library, .explore, .downloads, .hotspot,
                    .settings(scrollToHotspot: false)]
        } else {
            return [.bookmarks, .history, .hotspot, .settings(scrollToHotspot: false)]
        }
    }
    
    private func showDonationButton() {
        guard allSections.contains(.donation) else { return }
        menuDict[.donation] = [.donation]
    }
    
    private func updateSelection(_ newNavItem: NavigationItem?) {
        if let newNavItem, let newSelection = MenuItem(from: newNavItem) {
            if selection != newSelection {
                selection = newSelection
                Defaults[.savedMenuNavigation] = selection
                navPath = NavigationPath([newSelection])
            }
        }
    }
    
    private func observeHasZimFiles() async {
         let newValue = await Database.shared.viewContext.perform {
            let request = ZimFile.fetchRequest(predicate: ZimFile.openedPredicate())
            let context = Database.shared.viewContext
            if let count = try? context.count(for: request) {
                return count > 0
            }
            return false
        }
        hasZimFiles = newValue
    }
    
    private func observeNavigateToHotspotSettings() {
        navigateToHotspotSettingsTask?.cancel()
        let navigation = self.navigation
        navigateToHotspotSettingsTask = Task { [weak navigation] in
            for await _ in NotificationCenter.default.notifications(named: .navigateToHotspotSettings) {
                guard !Task.isCancelled, let navigation else { return }
                navigation.currentItem = .settings(scrollToHotspot: true)
            }
        }
    }
}

private struct Symbol26Vairant: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.symbolColorRenderingMode(.gradient)
        } else {
            content
        }
    }
}

#endif
