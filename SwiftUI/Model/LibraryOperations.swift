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

#if canImport(BackgroundTasks)
import BackgroundTasks
#endif
import CoreData
import os

import Defaults

struct LibraryOperations {
    private init() {}

    // MARK: - Open

    /// Open a zim file with url
    /// - Parameter url: url of the zim file
    @discardableResult
    static func open(url: URL) async -> ZimFileMetaStruct? {
        guard let fileURLBookmark = await ZimFileService.getFileURLBookmarkData(for: url),
              let metastruct = await ZimFileService.getMetaData(url: url) else { return nil }

        // revalidate the file
        do {
            try await ZimFileService.shared.revalidate(fileURLBookmark: fileURLBookmark, for: metastruct.fileID)
        } catch {
            return nil
        }

        // upsert zim file in the database
        let isSaved = await Database.shared.viewContext.perform { () -> Bool in
            let fetchRequest = ZimFile.fetchRequest(fileID: metastruct.fileID)
            fetchRequest.fetchLimit = 1
            let context = Database.shared.viewContext
            guard let zimFile = try? fetchRequest.execute().first ?? ZimFile(context: context) else {
                return false
            }
            LibraryOperations.configureZimFile(zimFile, metadata: metastruct)
            zimFile.fileURLBookmark = fileURLBookmark
            zimFile.isMissing = false

            guard context.hasChanges else { return true }
            do {
                try context.save()
                return true
            } catch {
                Log.LibraryOperations.error(
                    "Unable to save ZIM file: \(error.localizedDescription, privacy: .private)")
                return false
            }
        }

#if os(macOS)
        if isSaved {
            let book = BookSpotlightItem(id: metastruct.fileID, title: metastruct.title)
            do {
                try await BookSpotlightIndex.shared.indexBook(book)
            } catch BookSpotlightError.indexingUnavailable {
                await MainActor.run {
                    needsSpotlightReindex = true
                }
                Log.LibraryOperations.notice("Spotlight indexing unavailable, skipped")
            } catch {
                await MainActor.run {
                    needsSpotlightReindex = true
                }
                Log.LibraryOperations.error(
                    "Spotlight indexing failed: \(error.localizedDescription, privacy: .private)"
                )
            }
        }
#endif

        return metastruct
    }

    /// Makes sure that on app start the inital task we await for
    /// and the scene phase change are not triggering twice the reValidate()
    @MainActor
    private static var isReValidating: Bool = false

#if os(macOS)
    @MainActor
    private static var needsSpotlightReindex = true
#endif

    /// Revalidate ZIM files from url bookmark data
    /// Marks all missing zimfiles in the DB
    @MainActor
    static func reValidate() async {
        guard !isReValidating else {
            return
        }
        isReValidating = true
        defer {
            isReValidating = false
        }
        var successCount = 0
        let context = Database.shared.viewContext
        let request = ZimFile.fetchRequest(predicate: ZimFile.Predicate.isDownloaded())

        guard let zimFiles = try? context.fetch(request) else {
            return
        }

        for zimFile in zimFiles {
            guard let data = zimFile.fileURLBookmark else { return }
#if os(macOS)
            let wasMissing = zimFile.isMissing
#endif
            if await revalidateBook(zimFile, bookmark: data) {
                successCount += 1
            }
#if os(macOS)
            if wasMissing != zimFile.isMissing {
                needsSpotlightReindex = true
            }
#endif
        }
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                Log.LibraryOperations.error(
                    "Unable to save revalidation: \(error.localizedDescription, privacy: .private)")
                return
            }
        }
        Log.LibraryOperations.info(
            "Re-validated \(successCount, privacy: .public) out of \(zimFiles.count, privacy: .public) zim files"
        )

#if os(macOS)
        if needsSpotlightReindex {
            await reindexDownloadedBooks()
        }
#endif
    }

    // MARK: - Configure

    /// Configure a zim file object based on its metadata.
    nonisolated static func configureZimFile(_ zimFile: ZimFile, metadata: ZimFileMetaStruct) {
        zimFile.articleCount = metadata.articleCount
        zimFile.category = (Category(rawValue: metadata.category) ?? .other).rawValue
        zimFile.created = metadata.creationDate
        zimFile.fileDescription = metadata.fileDescription
        zimFile.fileID = metadata.fileID
        zimFile.flavor = metadata.flavor
        zimFile.hasDetails = metadata.hasDetails
        zimFile.hasPictures = metadata.hasPictures
        zimFile.hasVideos = metadata.hasVideos
        zimFile.languageCode = metadata.languageCodes
        zimFile.mediaCount = metadata.mediaCount
        zimFile.name = metadata.title
        zimFile.persistentID = metadata.groupIdentifier
        zimFile.requiresServiceWorkers = metadata.requiresServiceWorkers
        zimFile.size = metadata.size
        zimFile.tags = metadata.tags.joined(separator: ";")

        // Overwrite these, only if there are new values
        if let faviconURL = metadata.faviconURL { zimFile.faviconURL = faviconURL }
        if let faviconData = metadata.faviconData { zimFile.faviconData = faviconData }
        if let downloadURL = metadata.downloadURL { zimFile.downloadURL = downloadURL }
    }

    // MARK: - Deletion

    /// Unlink a zim file from library, delete associated bookmarks, cookies and delete the file.
    /// - Parameter zimFile: the zim file to delete
    @ZimActor static func delete(zimFileID: UUID) async {
        guard let url = ZimFileService.shared.getFileURL(zimFileID: zimFileID) else { return }
        defer { try? FileManager.default.removeItem(at: url) }
        await LibraryOperations.unlink(zimFileID: zimFileID)
    }

    /// Unlink a zim file from library, delete associated bookmarks, cookies, but don't delete the file.
    /// - Parameter zimFile: the zim file to unlink
    @ZimActor static func unlink(zimFileID: UUID) async {
        ZimFileService.shared.close(fileID: zimFileID)
        await MainActor.run { CookieStore.shared.deleteAllFor(zimFileID: zimFileID) }
        let isSaved = await Database.shared.viewContext.perform { () -> Bool in
            let context = Database.shared.viewContext
            let request = ZimFile.fetchRequest(fileID: zimFileID)
            request.fetchLimit = 1
            do {
                guard let zimFile = try request.execute().first else { return true }
                zimFile.bookmarks.forEach { context.delete($0) }
                zimFile.fileURLBookmark = nil
                zimFile.isMissing = false
                zimFile.isIntegrityChecked = nil
                zimFile.tabs.forEach { context.delete($0) }
                if context.hasChanges {
                    try context.save()
                }
                return true
            } catch {
                Log.LibraryOperations.error(
                    "Unable to unlink ZIM file: \(error.localizedDescription, privacy: .private)")
                return false
            }
        }

        await cleanUpTabsAfterUnlink()

#if os(macOS)
        if isSaved {
            do {
                try await BookSpotlightIndex.shared.removeBook(id: zimFileID)
            } catch {
                await MainActor.run {
                    needsSpotlightReindex = true
                }
                Log.LibraryOperations.error(
                    "Spotlight removal failed: \(error.localizedDescription, privacy: .private)"
                )
            }
        }
#endif
    }

    // MARK: - Backup

    /// Apply iCloud backup setting on zim files in document directory.
    /// - Parameter isEnabled: if file should be included in backup
    static func applyFileBackupSetting(isEnabled: Bool? = nil) {
        do {
            let directory = try FileManager.default.url(
                for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false
            )
            let urls = try FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.isExcludedFromBackupKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants, .skipsSubdirectoryDescendants]
            ).filter({ $0.pathExtension.contains("zim") })
            let backupDocumentDirectory = isEnabled ?? Defaults[.backupDocumentDirectory]
            try urls.forEach { url in
                var resourceValues = URLResourceValues()
                resourceValues.isExcludedFromBackup = !backupDocumentDirectory
                var url = url
                try url.setResourceValues(resourceValues)
            }
            let status = backupDocumentDirectory ? "backing up" : "not backing up"
            let fileCount = urls.count
            Log.LibraryOperations.info(
                "Updated iCloud backup setting (\(status, privacy: .public)) on files: \(fileCount, privacy: .public)")
        } catch {
            Log.LibraryOperations.error(
                "Unable to change iCloud backup settings, due to \(error.localizedDescription, privacy: .public)")
        }
    }
}

private extension LibraryOperations {
    @MainActor
    static func revalidateBook(
        _ zimFile: ZimFile,
        bookmark: Data
    ) async -> Bool {
        let downloadPath = zimFile.downloadURL?.absoluteString ?? "unknown"
        do {
            if let data = try await ZimFileService.shared.revalidate(fileURLBookmark: bookmark, for: zimFile.fileID) {
                zimFile.fileURLBookmark = data
            }
            zimFile.isMissing = false
            Log.LibraryOperations.notice("""
ZIM file reValidated: \(zimFile.name, privacy: .public) |\
\(downloadPath, privacy: .public)
""")
        } catch ZimFileOpenError.missing {
            zimFile.isMissing = true
            Log.LibraryOperations.notice("""
ZIM file missing: \(zimFile.name, privacy: .public) |\
\(downloadPath, privacy: .public)
""")
        } catch {
            zimFile.isMissing = true
            Log.LibraryOperations.notice("""
ZIM file cannot be opened: \(zimFile.name, privacy: .public) |\
\(downloadPath, privacy: .public) due to: \(error, privacy: .public)
""")
        }
        return !zimFile.isMissing
    }

    @ZimActor
    static func cleanUpTabsAfterUnlink() async {
        let tabIds: [NSManagedObjectID] = await Database.shared.viewContext.perform {
            let tabIdsRequest = NSFetchRequest<NSManagedObjectID>(entityName: "Tab")
            tabIdsRequest.resultType = .managedObjectIDResultType
            return (try? tabIdsRequest.execute()) ?? []
        }

        // clear out all the browserViewModels of tabs no longer in use
        BrowserViewModel.keepOnlyTabsByIds(Set(tabIds))

        #if os(iOS)
        // make sure we won't end up without any tabs
        if tabIds.count == 0 {
            await Database.shared.viewContext.perform {
                let context = Database.shared.viewContext
                let tab = Tab(context: context)
                tab.created = Date()
                tab.lastOpened = Date()
                try? context.obtainPermanentIDs(for: [tab])
                try? context.save()
            }
        }
        #else
        await MainActor.run {
            NotificationCenter.keepOnlyTabs(Set(tabIds))
        }
        #endif
    }
}

// MARK: - Spotlight

extension LibraryOperations {
#if os(macOS)
    /// Synchronizes the Spotlight index with the downloaded books in the library
    @MainActor
    private static func reindexDownloadedBooks() async {
        let context = Database.shared.viewContext
        let request = ZimFile.fetchRequest(
            predicate: ZimFile.openedPredicate()
        )

        // Clear the pending request before awaiting so a new request survives.
        needsSpotlightReindex = false

        do {
            let books = try context.fetch(request)
                .map { BookSpotlightItem(id: $0.fileID, title: $0.name) }

            try await BookSpotlightIndex.shared.reindexBooks(books)
        } catch BookSpotlightError.indexingUnavailable {
            needsSpotlightReindex = true

            Log.LibraryOperations.notice("Spotlight indexing unavailable, skipped")
        } catch {
            needsSpotlightReindex = true

            Log.LibraryOperations.error(
                "Spotlight reindexing failed: \(error.localizedDescription, privacy: .private)"
            )
        }
    }
#endif

    /// Returns the main page URL, revalidating only the requested ZIM file if needed
    static func mainPageURL(zimFileID: UUID) async -> URL? {
        if let url = await ZimFileService.shared.getMainPageURL(zimFileID: zimFileID) {
            return url
        }

        let bookmark = await Database.shared.viewContext.perform { () -> Data? in
            let request = ZimFile.fetchRequest(fileID: zimFileID)
            request.fetchLimit = 1
            return try? request.execute().first?.fileURLBookmark
        }
        guard let bookmark else { return nil }

        do {
            if let newBookmark = try await ZimFileService.shared.revalidate(
                fileURLBookmark: bookmark, for: zimFileID
            ) {
                await Database.shared.viewContext.perform {
                    let request = ZimFile.fetchRequest(fileID: zimFileID)
                    request.fetchLimit = 1
                    guard let zimFile = try? request.execute().first else { return }
                    zimFile.fileURLBookmark = newBookmark
                    do {
                        try Database.shared.viewContext.save()
                    } catch {
                        Log.LibraryOperations.error(
                            "Unable to save bookmark: \(error.localizedDescription, privacy: .private)")
                    }
                }
            }
        } catch {
            return nil
        }
        return await ZimFileService.shared.getMainPageURL(zimFileID: zimFileID)
    }
}
