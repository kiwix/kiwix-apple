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

#if os(iOS) // iPhone only
import CoreData
import SwiftUI

struct TabsManagerButton: View {
    @EnvironmentObject private var navigation: NavigationViewModel
    @ObservedObject var closedTabs: ClosedTabsViewModel
    @State private var presentedSheet: PresentedSheet?
    @FetchRequest(
        sortDescriptors: [],
        predicate: Tab.Predicate.hasZimFile()
    ) private var tabs: FetchedResults<Tab>

    private enum PresentedSheet: String, Identifiable {
        var id: String { rawValue }
        case tabsManager
    }

    var body: some View {
        Menu {
            if !tabs.isEmpty {
                Section {
                    Button(role: .destructive) { [weak navigation] in
                        guard case .tab(let tabID) = navigation?.currentItem else { return }
                        Task { [weak navigation] in
                            await navigation?.deleteTab(tabID: tabID)
                        }
                    } label: {
                        Label(LocalString.common_tab_menu_close_this, systemImage: "xmark.square")
                    }
                    Button(role: .destructive) { [weak navigation] in
                        Task { [weak navigation] in
                            await navigation?.deleteAllTabs(keepEmpty: true)
                        }
                    } label: {
                        Label(LocalString.common_tab_menu_close_all, systemImage: "xmark.square.fill")
                    }
                }
            }
            RecentlyClosedTabsMenu(closedTabs: closedTabs)
        } label: {
            Label(LocalString.common_tab_manager_title, systemImage: "square.stack")
        } primaryAction: {
            presentedSheet = .tabsManager
        }
        .sheet(item: $presentedSheet) { presentedSheet in
            switch presentedSheet {
            case .tabsManager:
                NavigationStack {
                    TabManager().toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                self.presentedSheet = nil
                            } label: {
                                Text(LocalString.common_button_done).fontWeight(.semibold)
                            }
                        }
                    }
                }
                .modifier(MarkAsHalfSheet())
                .background(.bar)
            }
        }
    }
}

struct TabManager: View {
    @Environment(\.dismiss) private var dismiss: DismissAction
    @EnvironmentObject private var navigation: NavigationViewModel
    @StateObject private var closedTabs = ClosedTabsViewModel()
    @FetchRequest(
        sortDescriptors: [SortDescriptor(\Tab.created, order: .reverse)],
        predicate: Tab.Predicate.notMissing(),
        animation: .easeInOut
    ) private var tabs: FetchedResults<Tab>

    var body: some View {
        List(tabs, id: \.self) { tab in
            Button {
                navigation.currentItem = NavigationItem.tab(objectID: tab.objectID)
            } label: {
                TabLabel(tab: tab)
            }
            .listRowBackground(
                navigation.currentItem == NavigationItem.tab(objectID: tab.objectID) ? Color.blue.opacity(0.2) : nil
            )
            .swipeActions { [weak navigation] in
                if tab.zimFile != nil {
                    Button(role: .destructive) {
                        Task { [weak navigation] in
                            await navigation?.deleteTab(tabID: tab.objectID)
                        }
                    } label: {
                        Label(LocalString.common_tab_list_close, systemImage: "xmark")
                    }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(LocalString.common_tab_navigation_title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { [weak navigation] in
            Menu {
                if hasNonEmptyTab {
                    Button(role: .destructive) {
                        Task { [weak navigation] in
                            await navigation?.deleteAllTabs(keepEmpty: true)
                        }
                    } label: {
                        Label(LocalString.common_tab_menu_close_all, systemImage: "xmark.square.fill")
                    }
                }
                RecentlyClosedTabsMenu(closedTabs: closedTabs, onReopen: { dismiss() })
            } label: {
                Label(LocalString.common_tab_menu_close_all, systemImage: "xmark.square")
            }
        }
        .task {
            guard case let .tab(selectedTabId) = navigation.currentItem else {
                return
            }
            BrowserTabPreloader.shared.start(with: tabs, selectedTabId: selectedTabId)
        }
    }

    private var hasNonEmptyTab: Bool {
        tabs.contains { $0.zimFile != nil }
    }
}
#endif
