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

import Combine
import CoreData
import UniformTypeIdentifiers

class Bookmark: NSManagedObject, Identifiable {
    var id: URL { articleURL }

    @NSManaged var articleURL: URL
    @NSManaged var title: String
    @NSManaged var created: Date

    @NSManaged var zimFile: ZimFile?

    class func fetchRequest(
        predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor] = []
    ) -> NSFetchRequest<Bookmark> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Bookmark>
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors
        return request
    }
}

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

final class DownloadTask: NSManagedObject {
    @NSManaged var created: Date
    @NSManaged var error: String?
    @NSManaged var fileID: UUID
    @NSManaged var zimFile: ZimFile?

    static func fetchRequest(predicate: NSPredicate? = nil) -> NSFetchRequest<DownloadTask> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<DownloadTask>
        request.predicate = predicate
        return request
    }

    static func fetchRequest(fileID: UUID) -> NSFetchRequest<DownloadTask> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<DownloadTask>
        request.predicate = NSPredicate(format: "fileID == %@", fileID as CVarArg)
        return request
    }
}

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

struct Language: Identifiable, Comparable {
    var id: String { code }
    let code: String
    let name: String
    let count: Int

    init?(code: String, count: Int) {
        guard let name = Locale.current.localizedString(forIdentifier: code),
            count > 0 else { return nil }
        self.code = code
        self.name = name
        self.count = count
    }

    static func < (lhs: Language, rhs: Language) -> Bool {
        switch lhs.name.caseInsensitiveCompare(rhs.name) {
        case .orderedAscending:
            return true
        case .orderedDescending:
            return false
        case .orderedSame:
            return lhs.count > rhs.count
        }
    }
}

final class Tab: NSManagedObject, Identifiable {
    @NSManaged var created: Date
    @NSManaged var interactionState: Data?
    @NSManaged var lastOpened: Date
    @NSManaged var title: String?

    @NSManaged var zimFile: ZimFile?

    static func fetchRequest(
        predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor] = []
    ) -> NSFetchRequest<Tab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Tab>
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors
        return request
    }

    static func fetchRequest(id: UUID) -> NSFetchRequest<Tab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Tab>
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        return request
    }
    
    static func fetchRequestEmptyTabs() -> NSFetchRequest<Tab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Tab>
        request.predicate = Predicate.noZimFile()
        return request
    }
    
    static func fetchRequestNonEmptyTabs() -> NSFetchRequest<Tab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Tab>
        request.predicate = Predicate.hasZimFile()
        return request
    }
    
    static func fetchRequest(byZimFileIds zimFileIds: [UUID]) -> NSFetchRequest<Tab> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<Tab>
        request.predicate = NSPredicate(format: "zimFile.fileID in %@", zimFileIds as CVarArg)
        return request
    }
    
    static func fetchRequestLastOpened() -> NSFetchRequest<Tab> {
        let fetchRequest = Tab.fetchRequest(
            predicate: Tab.Predicate.notMissing(),
            sortDescriptors: [NSSortDescriptor(key: "lastOpened", ascending: false)]
        )
        fetchRequest.fetchLimit = 1
        return fetchRequest
    }
    
    enum Predicate {
        static func zimFileMissing() -> NSPredicate {
            NSPredicate(format: "zimFile.isMissing == true")
        }
        /// Make sure it is either not referencing any zimFile (eg: new tab)
        /// or referencing an existing zimFile on disk
        static func notMissing() -> NSPredicate {
            NSCompoundPredicate(orPredicateWithSubpredicates: [
                noZimFile(),
                zimFileNotMissing()
            ])
        }
        private static func zimFileNotMissing() -> NSPredicate {
            NSPredicate(format: "zimFile.isMissing == false")
        }
        static func noZimFile() -> NSPredicate {
            NSPredicate(format: "zimFile == nil")
        }
        static func hasZimFile() -> NSPredicate {
            NSPredicate(format: "zimFile != nil")
        }
    }
}

struct URLContentMetaData {
    let mime: String
    let size: UInt
    let zimTitle: String
    let lastModified: Date?

    var httpContentType: String {
        if mime == "text/plain" {
            return "text/plain;charset=UTf-8"
        } else {
            return mime
        }
    }

    var isMediaType: Bool {
        mime.hasPrefix("video/") || mime.hasPrefix("audio/")
    }

    var isTextType: Bool {
        mime.hasPrefix("text/")
    }

    var exportFileExtension: String? {
        if isTextType {
            return "pdf"
        }
        return UTType(mimeType: mime)?.preferredFilenameExtension
    }

    /// Currently using the same eTag value for everything that is the same ZIM file
    /// since all those resources were created and stored at file creation
    var eTag: String? {
        guard let lastModified else { return nil }
        return "\"\(lastModified.timeIntervalSince1970)\""
    }

    func contentRange(for requestedRange: ClosedRange<UInt>) -> String {
        "bytes \(requestedRange.lowerBound)-\(requestedRange.upperBound)/\(size)"
    }
}

struct URLContent {
    let data: Data
    let start: UInt
    let end: UInt
}

struct DirectAccessInfo {
    let path: String
    let offset: UInt

    /// Optional init
    /// @see: ``zim::Item.getDirectAccessInfo()``
    /// - Parameters:
    ///   - path: filename path - cannot be empty, it comes from the app side not libkiwix
    ///   - offset: where the reading should start in the file
    init?(path: String, offset: UInt) {
        guard !path.isEmpty else {
            return nil
        }
        self.path = path
        self.offset = offset
    }
}

final class ZimFile: NSManagedObject {
    @NSManaged var articleCount: Int64
    @NSManaged var category: String
    @NSManaged var created: Date
    @NSManaged var downloadURL: URL?
    @NSManaged var faviconData: Data?
    @NSManaged var faviconURL: URL?
    @NSManaged var fileDescription: String
    @NSManaged var fileID: UUID
    ///  System file URL, if not nil, it means it's downloaded
    @NSManaged var fileURLBookmark: Data?
    @NSManaged var flavor: String?
    @NSManaged var hasDetails: Bool
    @NSManaged var hasPictures: Bool
    @NSManaged var hasVideos: Bool
    @NSManaged var includedInSearch: Bool
    @NSManaged var isMissing: Bool
    var isIntegrityChecked: Bool? {
        get { // not @NSManaged, as obj-c cannot handle optional values
            willAccessValue(forKey: "isIntegrityChecked")
            let isValid = primitiveValue(forKey: "isIntegrityChecked") as? Bool
            didAccessValue(forKey: "isIntegrityChecked")
            return isValid
        }
        set {
            willChangeValue(forKey: "isIntegrityChecked")
            setPrimitiveValue(newValue, forKey: "isIntegrityChecked")
            didChangeValue(forKey: "isIntegrityChecked")
        }
    }
    @NSManaged var languageCode: String
    @NSManaged var mediaCount: Int64
    @NSManaged var name: String
    @NSManaged var persistentID: String
    @NSManaged var requiresServiceWorkers: Bool
    @NSManaged var size: Int64

    @NSManaged var bookmarks: Set<Bookmark>
    @NSManaged var closedTabs: Set<ClosedTab>
    @NSManaged var downloadTask: DownloadTask?
    @NSManaged var historyItems: Set<HistoryItem>
    @NSManaged var tabs: Set<Tab>
    @NSManaged var tags: String

    var languageCodesListed: String {
        return languageCode.split(separator: ",").compactMap { code -> String? in
            return Locale.current.localizedString(forIdentifier: String(code))
        }.joined(separator: ",")
    }
    
    var tagsListed: String {
        tags.split(separator: ";").joined(separator: ", ")
    }
    
    var pageCountFormatted: String {
        articleCount.formatted(.number.notation(.compactName).locale(.current))
    }
    
    var mediaCountFormatted: String {
        mediaCount.formatted(.number.notation(.compactName).locale(.current))
    }

    enum Predicate {
        static func isDownloaded() -> NSPredicate {
            NSPredicate(format: "fileURLBookmark != nil")
        }
        static func notDownloaded() -> NSPredicate {
            NSPredicate(format: "fileURLBookmark == nil")
        }
        static func notInDownloadPogress() -> NSPredicate {
            NSPredicate(format: "downloadTask == nil")
        }
        static func notMissing() -> NSPredicate {
            NSPredicate(format: "isMissing == false")
        }
        static func missing() -> NSPredicate {
            NSPredicate(format: "isMissing == true")
        }
    }

    static func openedPredicate(showBy: ZIMsShowBy = .onlyAvailable) -> NSPredicate {
        switch showBy {
        case .all:
            Predicate.isDownloaded()
        case .onlyAvailable:
            NSCompoundPredicate(andPredicateWithSubpredicates: [
                Predicate.isDownloaded(),
                Predicate.notMissing()
            ])
        case .onlyMissing:
            NSCompoundPredicate(andPredicateWithSubpredicates: [
                Predicate.isDownloaded(),
                Predicate.missing()
            ])
        }
    }
    
    // it's the same condition, dowloaded and available (not missing)
    static func integrityCheckablePredicate() -> NSPredicate {
        openedPredicate(showBy: .onlyAvailable)
    }

    static func fetchRequest(
        predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor] = []
    ) -> NSFetchRequest<ZimFile> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<ZimFile>
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors
        return request
    }

    static func fetchRequest(fileID: UUID) -> NSFetchRequest<ZimFile> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<ZimFile>
        request.predicate = NSPredicate(format: "fileID == %@", fileID as CVarArg)
        return request
    }
    
    static func fetchRequest(fileIDs: [UUID]) -> NSFetchRequest<ZimFile> {
        // swiftlint:disable:next force_cast
        let request = super.fetchRequest() as! NSFetchRequest<ZimFile>
        request.predicate = NSPredicate(format: "fileID in %@", fileIDs as CVarArg)
        return request
    }
}
