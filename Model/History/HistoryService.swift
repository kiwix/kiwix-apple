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
import Defaults
import Foundation

/// Records and clears the reading history.
///
/// Only the latest visit of an article is kept: visiting the same article again
/// updates its `lastVisited` date, instead of adding a new entry.
enum HistoryService {

    /// Upper bound of the entries kept, the oldest ones are removed above it
    static let maxItemCount: Int = 10_000

    static var isRecordingEnabled: Bool {
        Defaults[.recordReadingHistory]
    }

    /// Records a visit of an article, if the recording is enabled by the user
    /// - Parameters:
    ///   - url: the article URL, its fragment is ignored, so that jumping
    ///   to a section of an article is not recorded as a separate entry
    ///   - title: the article title, empty titles are not recorded
    ///   - zimFile: the ZIM file the article belongs to, without it nothing is recorded,
    ///   as an entry that cannot be opened again is of no use
    ///   - context: the context to record into
    ///   - now: the date of the visit
    @MainActor
    static func record(url: URL,
                       title: String,
                       zimFile: ZimFile?,
                       in context: NSManagedObjectContext = Database.shared.viewContext,
                       now: Date = Date()) {
        guard isRecordingEnabled,
              let zimFile,
              url.zimFileID != nil,
              !title.isEmpty else {
            return
        }
        let articleURL = Self.withoutFragment(url)
        let existing = try? context.fetch(HistoryItem.fetchRequest(articleURL: articleURL)).first
        let item: HistoryItem = existing ?? HistoryItem(context: context)
        if existing == nil {
            item.articleURL = articleURL
        }
        item.title = title
        item.lastVisited = now
        item.visitedDay = HistoryDay.key(for: now)
        item.zimFile = zimFile
        if existing == nil {
            // only a new entry can push the count over the limit
            pruneIfNeeded(in: context)
        }
        if context.hasChanges {
            try? context.save()
        }
    }

    @MainActor
    static func delete(_ item: HistoryItem,
                       in context: NSManagedObjectContext = Database.shared.viewContext) {
        context.delete(item)
        if context.hasChanges {
            try? context.save()
        }
    }

    /// Removes all the reading history
    /// - Parameter context: the context to delete from
    @MainActor
    static func clearAll(in context: NSManagedObjectContext = Database.shared.viewContext) {
        let request: NSFetchRequest<HistoryItem> = HistoryItem.fetchRequest(predicate: nil)
        request.includesPropertyValues = false
        guard let items = try? context.fetch(request) else { return }
        items.forEach { context.delete($0) }
        if context.hasChanges {
            try? context.save()
        }
    }

    /// Drops the oldest entries above ``maxItemCount``
    @MainActor
    private static func pruneIfNeeded(in context: NSManagedObjectContext) {
        let countRequest: NSFetchRequest<HistoryItem> = HistoryItem.fetchRequest(predicate: nil)
        guard let count = try? context.count(for: countRequest), count > maxItemCount else {
            return
        }
        let request: NSFetchRequest<HistoryItem> = HistoryItem.fetchRequest(
            sortDescriptors: [NSSortDescriptor(key: "lastVisited", ascending: true)]
        )
        request.includesPropertyValues = false
        request.fetchLimit = count - maxItemCount
        guard let oldest = try? context.fetch(request) else { return }
        oldest.forEach { context.delete($0) }
    }

    /// The ZIM file of the last opened tab, the "current book" of the history listing
    /// - Parameter context: the context to look it up in
    /// - Returns: nil, if no ZIM file was opened yet
    @MainActor
    static func lastReadZimFileID(
        in context: NSManagedObjectContext = Database.shared.viewContext
    ) -> UUID? {
        let tab = try? context.fetch(Tab.fetchRequestLastOpened()).first
        return tab?.zimFile?.fileID
    }

    /// The same URL without its fragment, eg: `zim://<id>/A/Article#section` -> `zim://<id>/A/Article`
    static func withoutFragment(_ url: URL) -> URL {
        guard url.fragment != nil,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.fragment = nil
        return components.url ?? url
    }
}
