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
import Foundation
import os

final class FaviconSaver: @unchecked Sendable {
    
    static let shared = FaviconSaver()
    private let store = OSAllocatedUnfairLock<[URL: Data]>(initialState: [:])
    private let subject = PassthroughSubject<Void, Never>()
    private var cancellable: AnyCancellable!
    
    private init() {
        cancellable = subject
            .debounce(for: .seconds(0.75), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let dictToSave = self.store.withLock { dict -> [URL: Data] in
                    let snapshot = dict
                    dict.removeAll()
                    return snapshot
                }
                guard !dictToSave.isEmpty else { return }
                Task {
                    await Self.bulkSaveToDB(dict: dictToSave)
                }
            }
    }
    
    func saveData(_ data: Data, for url: URL) {
        let shouldSend = store.withLock { dict -> Bool in
            guard dict[url] == nil else { return false }
            dict[url] = data
            return true
        }
        if shouldSend {
            subject.send(())
        }
    }
    
    private static func bulkSaveToDB(dict: [URL: Data]) async {
        await Database.shared.viewContext.perform {
            let context = Database.shared.viewContext
            for (url, data) in dict {
                let request = NSBatchUpdateRequest(
                    entity: ZimFile.entity(),
                )
                request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                    NSPredicate(format: "faviconURL == %@", url.absoluteString as CVarArg),
                    NSPredicate(format: "faviconData == nil")
                ])
                
                request.propertiesToUpdate = ["faviconData": data]
                request.includesSubentities = false
                request.resultType = .updatedObjectsCountResultType
                _ = try? context.execute(request) as? NSBatchUpdateResult
            }
        }
    }
}
