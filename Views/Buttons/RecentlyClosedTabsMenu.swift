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
import SwiftUI

/// Lists the recently closed tabs, to be placed inside a `Menu`,
/// it displays nothing while there is nothing to reopen
struct RecentlyClosedTabsMenu: View {
    @EnvironmentObject private var navigation: NavigationViewModel
    @ObservedObject var closedTabs: ClosedTabsViewModel

    /// Called after a tab was reopened, eg: to dismiss the tab manager sheet
    let onReopen: (() -> Void)?

    init(closedTabs: ClosedTabsViewModel, onReopen: (() -> Void)? = nil) {
        self.closedTabs = closedTabs
        self.onReopen = onReopen
    }

    var body: some View {
        if closedTabs.hasClosedTabs {
            Section {
                Menu {
                    ForEach(closedTabs.closedTabs) { closedTab in
                        Button {
                            reopen(closedTab)
                        } label: {
                            Label(closedTab.title, systemImage: "arrow.uturn.backward.square")
                        }
                    }
                } label: {
                    Label(LocalString.common_tab_menu_recently_closed, systemImage: "arrow.uturn.backward.square")
                }
                .accessibilityIdentifier("recently-closed-tabs-menu")
            }
        }
    }

    private func reopen(_ closedTab: ClosedTabInfo) {
        guard let tabID = closedTabs.reopen(closedTab) else { return }
        navigation.currentItem = NavigationItem.tab(objectID: tabID)
        onReopen?()
    }
}
#endif
