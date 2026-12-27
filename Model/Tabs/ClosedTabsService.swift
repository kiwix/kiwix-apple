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
import Foundation

/// Keeps the recently closed tabs around, so they can be reopened
/// together with their back / forward list.
enum ClosedTabsService {

    /// How many closed tabs are kept, the oldest ones are dropped above it
    static let maxCount: Int = 10

    /// Remembers a tab that is about to be deleted
    ///
    /// Empty tabs and tabs of a ZIM file that went missing are not kept,
    /// as there would be nothing to reopen.
    /// - Parameters:
    ///   - tab: the tab being closed
    ///   - context: the context to record into
    ///   - now: the time of closing
    ///
    /// Note: it does not save, the closing of the tab itself does that.
    /// It is `nonisolated`, as the tabs are deleted within `context.perform`.
    nonisolated static func record(tab: Tab,
                                   in context: NSManagedObjectContext,
                                   now: Date = Date()) {
        guard let zimFile = tab.zimFile, zimFile.isMissing == false else {
            return
        }
        let closedTab = ClosedTab(context: context)
        closedTab.closedAt = now
        closedTab.title = tab.title
        closedTab.interactionState = tab.interactionState
        closedTab.zimFile = zimFile
        pruneIfNeeded(in: context)
    }

    /// Turns a closed tab back into a tab
    /// - Parameters:
    ///   - closedTab: the one to reopen, it is removed from the closed tabs
    ///   - context: the context of both
    ///   - now: the time of the reopening
    /// - Returns: the ID of the new tab, to navigate to
    @MainActor
    @discardableResult
    static func reopen(_ closedTab: ClosedTab,
                       in context: NSManagedObjectContext = Database.shared.viewContext,
                       now: Date = Date()) -> NSManagedObjectID? {
        guard let zimFile = closedTab.zimFile, zimFile.isMissing == false else {
            // the ZIM file was deleted in the meantime, drop the entry
            context.delete(closedTab)
            try? context.save()
            return nil
        }
        let tab = Tab(context: context)
        // unlike a new (empty) tab, a reopened one has content,
        // therefore it is ordered by the time of the reopening
        tab.created = now
        tab.lastOpened = now
        tab.title = closedTab.title
        tab.interactionState = closedTab.interactionState
        tab.zimFile = zimFile
        try? context.obtainPermanentIDs(for: [tab])
        context.delete(closedTab)
        try? context.save()
        return tab.objectID
    }

    /// Reopens the most recently closed tab
    /// - Returns: the ID of the new tab, or nil if there was nothing to reopen
    @MainActor
    static func reopenMostRecent(
        in context: NSManagedObjectContext = Database.shared.viewContext
    ) -> NSManagedObjectID? {
        guard let mostRecent = try? context.fetch(ClosedTab.fetchRequestMostRecentFirst(limit: 1)).first else {
            return nil
        }
        return reopen(mostRecent, in: context)
    }

    /// Drops the oldest entries above ``maxCount``
    nonisolated private static func pruneIfNeeded(in context: NSManagedObjectContext) {
        let request: NSFetchRequest<ClosedTab> = ClosedTab.fetchRequest(
            sortDescriptors: [NSSortDescriptor(key: "closedAt", ascending: false)]
        )
        guard let closedTabs = try? context.fetch(request), closedTabs.count > maxCount else {
            return
        }
        closedTabs.dropFirst(maxCount).forEach { context.delete($0) }
    }
}
