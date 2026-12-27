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
import Combine
import os

enum LibraryState {
    case initial
    case inProgress
    case complete
    case error

    static func defaultState(defaults: Defaulting = UDefaults()) -> LibraryState {
        if defaults[.libraryLastRefresh] == nil {
            return .initial
        } else {
            return .complete
        }
    }
}

/// Makes sure that the process value is stored in a single state
/// regardless of the amount of instances we have for LibraryViewModel
@MainActor final class LibraryProcess: ObservableObject {
    static let shared = LibraryProcess()
    @Published var state: LibraryState

    init(defaultState: LibraryState = .defaultState()) {
        state = defaultState
    }
}

// MARK: LibraryViewModel

// swiftlint:disable:next type_body_length
@MainActor final class LibraryViewModel: ObservableObject {
    private struct SyncCount {
        var inserted: UInt = 0
        var deleted: UInt = 0
    }
    
    @Published private(set) var error: Error?
    /// Note: due to multiple instances of LibraryViewModel,
    /// this `state` should not be changed directly, modify the `process.state` instead
    @Published var state: LibraryState
    private let process: LibraryProcess
    private var cancellables = Set<AnyCancellable>()
    private let defaults: Defaulting
    private let categories: CategoriesProtocol

    private let urlSession: URLSession
    private var syncCount = SyncCount()
    
    private static let catalogURL = URL(string: "https://opds.library.kiwix.org/catalog/v2/entries?count=-1")!

    init(
        urlSession: URLSession = URLSession.shared,
        processFactory: @MainActor () -> LibraryProcess = { .shared },
        defaults: Defaulting = UDefaults(),
        categories: CategoriesProtocol = CategoriesToLanguages(withDefaults: UDefaults()),
    ) {
        self.urlSession = urlSession
        self.process = processFactory()
        self.defaults = defaults
        self.categories = categories
        state = process.state
        process.$state.sink { [weak self] newState in
            self?.state = newState
        }.store(in: &cancellables)
    }

    // swiftlint:disable:next function_body_length
    func start(isUserInitiated: Bool) async {
        guard !ProcessInfo.processInfo.arguments.contains("ui-test") else {
            process.state = .complete
            return
        }
        guard process.state != .inProgress else { return }
        do {
            // decide if refresh should proceed
            let lastRefresh: Date? = defaults[.libraryLastRefresh]
            let hasAutoRefresh: Bool = defaults[.libraryAutoRefresh]
            let isStale = (lastRefresh?.timeIntervalSinceNow ?? -3600) <= -3600
            guard isUserInitiated || (hasAutoRefresh && isStale) else { return }

            process.state = .inProgress

            // refresh library
            guard let fetched = try await fetchData() else {
                // this is the case when we have no new data (304 http)
                // but we still need to refresh the memory only stored
                // zimfile categories to languages dictionary
                if categories.allCategories().count < 2 {
                    let context = Database.shared.viewContext
                    let zimFiles: [ZimFile]? = try? await context.perform {
                        try ZimFile.fetchRequest().execute()
                    }
                    if let zimFiles {
                        guard !zimFiles.isEmpty else {
                            // The server says the catalog did not change since the eTag we sent,
                            // but we have nothing saved from it. That eTag is from an earlier
                            // refresh that failed after the download. Forgetting it makes the
                            // next refresh download the catalog again, instead of reporting
                            // success over an empty library.
                            defaults[.libraryETag] = ""
                            error = LibraryRefreshError.retrieve(description: nil)
                            process.state = .error
                            return
                        }
                        saveCategoryAvailableInLanguages(fromDBZimFiles: zimFiles)
                        // populate library language code if there isn't one set already
                        await setDefaultContentFilterLanguage()
                        
                        error = nil
                        process.state = .complete
                        return
                    } else {
                        error = LibraryRefreshError.process
                        process.state = .error
                        return
                    }
                } else {
                    error = nil
                    process.state = .complete
                    return
                }
            }
            let parsed = try await parse(data: fetched.data, urlHost: fetched.responseURL)
            // process the feed
            try await process(parsed: parsed)

            // The catalog is saved, only now it is safe to remember its eTag.
            // Stored any earlier, a failure above would leave it behind, the server
            // would answer the next refresh with a 304, and the app would report
            // success without ever having loaded that catalog.
            if let eTag = fetched.eTag {
                defaults[.libraryETag] = eTag
            }

            // update library last refresh timestamp
            defaults[.libraryLastRefresh] = Date()

            saveCategoryAvailableInLanguages(using: parsed)

            // populate library language code if there isn't one set already
            await setDefaultContentFilterLanguage()

            // reset error
            error = nil
            process.state = .complete

            // logging
            let totalCount = parsed.results.count
            Log.OPDS.notice("""
Refresh finished -- insertion: \(self.syncCount.inserted, privacy: .public), \
deletion: \(self.syncCount.deleted, privacy: .public), \
total: \(totalCount, privacy: .public)
""")
        } catch {
            self.error = error
            process.state = .error
        }
    }

    private func saveCategoryAvailableInLanguages(using parsedData: Parsed) {
        var dictionary: [Category: Set<String>] = [:]
        for (key: _, value: meta) in parsedData.results {
            let category = Category(rawValue: meta.category) ?? .other
            let allLanguagesForCategory: Set<String>
            let categoryLanguages: Set<String> = Set<String>(meta.languageCodes.components(separatedBy: ","))
            if let existingLanguages = dictionary[category] {
                allLanguagesForCategory = existingLanguages.union(categoryLanguages)
            } else {
                allLanguagesForCategory = categoryLanguages
            }
            dictionary[category] = allLanguagesForCategory
        }
        categories.save(dictionary)
    }
    
    private func saveCategoryAvailableInLanguages(fromDBZimFiles zimFiles: [ZimFile]) {
        var dictionary: [Category: Set<String>] = [:]
        for zimFile in zimFiles {
            let category = Category(rawValue: zimFile.category) ?? .other
            let allLanguagesForCategory: Set<String>
            let categoryLanguages: Set<String> = Set<String>(zimFile.languageCode.components(separatedBy: ","))
            if let existingLanguages = dictionary[category] {
                allLanguagesForCategory = existingLanguages.union(categoryLanguages)
            } else {
                allLanguagesForCategory = categoryLanguages
            }
            dictionary[category] = allLanguagesForCategory
        }
        categories.save(dictionary)
    }

    /// The fetched content is filtered by the languages set in settings.
    /// We need to make sure, whatever was set by the user is
    /// still on the list of languages we now have from the feed
    private func setDefaultContentFilterLanguage() async {
        let languages = await Languages.fetch()
        let validCodes = Set<String>(languages.map { $0.code })
        // preserve only valid selections by:
        // converting earlier user selections, filtering out invalid ones, and deduplicating
        defaults[.libraryLanguageCodes] = LanguagesConverter.orderedValidCodes(
            from: defaults[.libraryLanguageCodes],
            validCodes: validCodes
        )

        guard defaults[.libraryLanguageCodes].isEmpty else {
            // what was earlier set by the user or picked by default is valid
            return
        }
        // since the user defaults are empty,
        // from this point below, the original ordering doesn't matter anymore

        // Nothing was set earlier, or validation filtered it out to empty
        // Try to set it to the device language,
        // at the same time make sure, we have content to display, meaning:
        // the device language is on the list of languages from the feed
        // If all that fails: fallback to English, where most of the content is
        let fallbackToEnglish = "eng"
        let deviceLanguages = if #available(macOS 26, iOS 26, *) {
            Locale.preferredLocales.compactMap { $0.language.languageCode?.identifier(.alpha3) }
        } else {
            Locale.preferredLanguages.compactMap { LanguagesConverter.alpha3Code(from: $0) }
        }
        let validDeviceLanguages = LanguagesConverter.orderedValidCodes(
            from: deviceLanguages,
            validCodes: validCodes
        )
        if validDeviceLanguages.isEmpty { // meaning the device language isn't valid (or nil)
            defaults[.libraryLanguageCodes] = [fallbackToEnglish]
        } else {
            defaults[.libraryLanguageCodes] = validDeviceLanguages
        }
    }

    /// The downloaded catalog, with the eTag to be stored once it was saved successfully
    private struct FetchedCatalog {
        let data: Data
        let responseURL: URL
        let eTag: String?
    }

    /// Downloads the catalog, unless the server has nothing newer than what we have
    /// - Returns: nil, if there is nothing new to process
    private func fetchData() async throws -> FetchedCatalog? {
        do {
            var request = URLRequest(url: Self.catalogURL, timeoutInterval: 20)
            request.allHTTPHeaderFields = ["If-None-Match": defaults[.libraryETag], "User-Agent": UserAgent.current]
            let (data, response) = try await self.urlSession.data(for: request)
            guard let response = response as? HTTPURLResponse else { return nil }
            switch response.statusCode {
            case 200:
                let responseURL = response.url ?? Self.catalogURL
                // OK to process further
                Log.OPDS.debug("Retrieved OPDS Data, size: \(data.count, format: .byteCount, privacy: .public) bytes")
                return FetchedCatalog(
                    data: data,
                    responseURL: responseURL,
                    eTag: response.allHeaderFields["Etag"] as? String
                )
            case 304:
                return nil // already downloaded
            default:
                throw LibraryRefreshError.retrieve(description: "HTTP Status \(response.statusCode).")
            }
        } catch {
            Log.OPDS.error("Error retrieving OPDS Data: \(error.localizedDescription, privacy: .public)")
            if let error = error as? LibraryRefreshError {
                throw error
            } else {
                throw LibraryRefreshError.retrieve(description: error.localizedDescription)
            }
        }
    }

    @ParserActor
    private func parse(data: Data, urlHost: URL) async throws -> Parsed {
        let parser = OPDSParser()
        let urlHostString = urlHost
            .withoutQueryParams()
            .trim(pathComponents: ["catalog", "v2", "entries"])
            .absoluteString
        try await parser.parse(data: data, urlHost: urlHostString)
        return await parser.results()
    }

    // swiftlint:disable:next function_body_length
    private func process(parsed: Parsed) async throws {
        // Sync the local DB entries with the parsed feed:
        // 0) get all downloaded ids from the local DB
        // 1) delete not downloaded entries from the DB
        // 2) insert new entries from the feed, exluding the already downloaded ones
        // 3) already downloaded entries, do not touch those
        
        // 0) get all downloaded ids from the local DB
        let downloadedIds = await downloadedIds()
        
        let parsedIds: Set<UUID> = Set(parsed.results.keys)
        let insertIds: Set<UUID> = parsedIds.subtracting(downloadedIds)
    
        do {
            // 1) delete not downloaded entries from the DB
            let viewContext = Database.shared.viewContext
            let deletedObjectIds: [NSManagedObjectID] = try await viewContext.perform(
                schedule: .enqueued
            ) {
                let fetchRequest: NSFetchRequest<NSFetchRequestResult> = ZimFile.fetchRequest()
                fetchRequest.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                    ZimFile.Predicate.notDownloaded(),
                    ZimFile.Predicate.notInDownloadPogress()
                ])
                let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
                deleteRequest.resultType = .resultTypeObjectIDs
                let context = Database.shared.viewContext
                if let result = try context.execute(deleteRequest) as? NSBatchDeleteResult {
                    return result.result as? [NSManagedObjectID] ?? []
                }
                return []
            }
            
            // 2) insert new entries from the feed, exluding the already downloaded ones
            let insertedObjectIds: [NSManagedObjectID] = try await viewContext.perform(schedule: .enqueued) {
                var zimFileIDs = insertIds
                let insertRequest = NSBatchInsertRequest(
                    entity: ZimFile.entity(),
                    managedObjectHandler: { zimFile in
                        guard let zimFile = zimFile as? ZimFile else { return true }
                        while !zimFileIDs.isEmpty {
                            guard let id = zimFileIDs.popFirst(),
                                  let metadata = parsed.results[id] else { continue }
                            LibraryOperations.configureZimFile(zimFile, metadata: metadata)
                            return false
                        }
                        return true
                    }
                )
                insertRequest.resultType = .objectIDs
                if let result = try viewContext.execute(insertRequest) as? NSBatchInsertResult {
                    return result.result as? [NSManagedObjectID] ?? []
                } else {
                    return []
                }
            }
            
            syncCount.inserted = UInt(insertedObjectIds.count)
            syncCount.deleted = UInt(deletedObjectIds.count)
            if insertedObjectIds.count > 0 || deletedObjectIds.count > 0 {
                await MainActor.run {
                    let context = Database.shared.viewContext
                    NSManagedObjectContext
                        .mergeChanges(
                            fromRemoteContextSave: [
                                NSDeletedObjectIDsKey: deletedObjectIds,
                                NSInsertedObjectIDsKey: insertedObjectIds],
                            into: [context]
                        )
                }
            }
        } catch {
            Log.OPDS.error("Error saving OPDS Data: \(error.localizedDescription, privacy: .public)")
            throw LibraryRefreshError.process
        }
    }
    
    private func downloadedIds() async -> Set<UUID> {
        return await Database.shared.viewContext.perform {
            let request = ZimFile.fetchRequest(predicate: ZimFile.Predicate.isDownloaded())
            request.propertiesToFetch = ["fileID"]
            if let zimFiles = try? request.execute() {
                return zimFiles.reduce(Set<UUID>()) { partialResult, file in
                    var result = partialResult
                    result.insert(file.fileID)
                    return result
                }
            } else {
                return Set<UUID>()
            }
        }
    }
}
