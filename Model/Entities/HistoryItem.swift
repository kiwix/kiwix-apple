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

/// One visited article, the latest visit of it is kept only,
/// repeated visits of the same `articleURL` update `lastVisited` and `visitedDay`
final class HistoryItem: NSManagedObject, Identifiable {
    var id: URL { articleURL }

    @NSManaged var articleURL: URL
    @NSManaged var title: String
    @NSManaged var lastVisited: Date
    /// Local calendar day of `lastVisited` as `yyyy-MM-dd`,
    /// stored, so the listing can be sectioned by day via `SectionedFetchRequest`
    @NSManaged var visitedDay: String

    @NSManaged var zimFile: ZimFile?

    static func fetchRequest(
        predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor] = []
    ) -> NSFetchRequest<HistoryItem> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<HistoryItem>
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors
        return request
    }

    static func fetchRequest(articleURL: URL) -> NSFetchRequest<HistoryItem> {
        let request = fetchRequest(predicate: Predicate.articleURL(articleURL))
        request.fetchLimit = 1
        return request
    }

    enum Predicate {
        static func articleURL(_ url: URL) -> NSPredicate {
            NSPredicate(format: "articleURL == %@", url as CVarArg)
        }
        static func zimFileNotMissing() -> NSPredicate {
            NSPredicate(format: "zimFile.isMissing == false")
        }
        static func zimFile(id zimFileID: UUID) -> NSPredicate {
            NSPredicate(format: "zimFile.fileID == %@", zimFileID as CVarArg)
        }
        static func titleContains(_ searchText: String) -> NSPredicate {
            NSPredicate(format: "title CONTAINS[cd] %@", searchText)
        }
    }
}
