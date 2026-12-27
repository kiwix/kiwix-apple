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

/// A closed tab as it is displayed in the reopening menus
struct ClosedTabInfo: Identifiable, Hashable {
    let id: NSManagedObjectID
    let title: String
}

/// Keeps the menus offering the recently closed tabs up to date
@MainActor
final class ClosedTabsViewModel: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {

    /// The recently closed tabs, the most recently closed one first
    @Published private(set) var closedTabs: [ClosedTabInfo] = []

    var hasClosedTabs: Bool {
        !closedTabs.isEmpty
    }

    private let controller: NSFetchedResultsController<ClosedTab>

    override init() {
        controller = NSFetchedResultsController(
            fetchRequest: ClosedTab.fetchRequestMostRecentFirst(),
            managedObjectContext: Database.shared.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        super.init()
        controller.delegate = self
        try? controller.performFetch()
        updateClosedTabs()
    }

    nonisolated func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        Task { @MainActor [weak self] in
            self?.updateClosedTabs()
        }
    }

    /// Reopens a closed tab
    /// - Parameter info: the one to reopen
    /// - Returns: the ID of the new tab, to navigate to
    func reopen(_ info: ClosedTabInfo) -> NSManagedObjectID? {
        let context = Database.shared.viewContext
        guard let closedTab = try? context.existingObject(with: info.id) as? ClosedTab else {
            return nil
        }
        return ClosedTabsService.reopen(closedTab, in: context)
    }

    /// Reopens the most recently closed tab
    /// - Returns: the ID of the new tab, or nil if there was nothing to reopen
    func reopenMostRecent() -> NSManagedObjectID? {
        ClosedTabsService.reopenMostRecent()
    }

    private func updateClosedTabs() {
        closedTabs = (controller.fetchedObjects ?? []).prefix(ClosedTabsService.maxCount).map { closedTab in
            ClosedTabInfo(id: closedTab.objectID, title: Self.titleOf(closedTab))
        }
    }

    private static func titleOf(_ closedTab: ClosedTab) -> String {
        if let title = closedTab.title, !title.isEmpty {
            return title
        }
        if let name = closedTab.zimFile?.name, !name.isEmpty {
            return name
        }
        return LocalString.common_tab_menu_new_tab
    }
}
