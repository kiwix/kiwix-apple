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

/// A tab the user closed, kept so it can be reopened with its back / forward list,
/// see: ``ClosedTabsService``
final class ClosedTab: NSManagedObject, Identifiable {
    @NSManaged var closedAt: Date
    /// The `WKWebView` interaction state of the tab, holding its back / forward list
    @NSManaged var interactionState: Data?
    @NSManaged var title: String?

    @NSManaged var zimFile: ZimFile?

    static func fetchRequest(
        predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor] = []
    ) -> NSFetchRequest<ClosedTab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<ClosedTab>
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors
        return request
    }

    /// The closed tabs, the most recently closed one first
    static func fetchRequestMostRecentFirst(limit: Int? = nil) -> NSFetchRequest<ClosedTab> {
        let request = fetchRequest(
            predicate: Predicate.zimFileNotMissing(),
            sortDescriptors: [NSSortDescriptor(key: "closedAt", ascending: false)]
        )
        if let limit {
            request.fetchLimit = limit
        }
        return request
    }

    enum Predicate {
        /// A tab can only be reopened as long as its ZIM file is around
        static func zimFileNotMissing() -> NSPredicate {
            NSPredicate(format: "zimFile.isMissing == false")
        }
    }
}
