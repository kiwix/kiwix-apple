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

import Defaults
import SwiftUI

@MainActor
final class MultiSelectedZimFilesViewModel: ObservableObject {
    private let persistKey: Defaults.Key<Set<UUID>>?
    
    @Published private(set) var selectedZimFileIds = Set<UUID>() {
        didSet {
            if let persistKey {
                Defaults[persistKey] = selectedZimFileIds
            }
        }
    }
    
    init(persistUsing: Defaults.Key<Set<UUID>>? = nil) {
        guard FeatureFlags.hasLibrary, let persistUsing else {
            persistKey = nil
            return
        }
        persistKey = persistUsing
        let savedIds = Defaults[persistUsing].sorted()
        selectedZimFileIds = Set(savedIds)
    }
    
    func toggleMultiSelect(of zimFileId: UUID) {
        guard FeatureFlags.hasLibrary else { return }
        if selectedZimFileIds.contains(zimFileId) {
            selectedZimFileIds.remove(zimFileId)
        } else {
            selectedZimFileIds.insert(zimFileId)
        }
    }
    
    func singleSelect(zimFileId: UUID) {
        selectedZimFileIds = Set([zimFileId])
    }
    
    func reset() {
        selectedZimFileIds.removeAll()
    }
    
    func isSelected(_ zimFileId: UUID) -> Bool {
        guard FeatureFlags.hasLibrary else { return true }
        return selectedZimFileIds.contains(zimFileId)
    }
    
    func intersection(with zimFileIds: Set<UUID>) {
        selectedZimFileIds = selectedZimFileIds.intersection(zimFileIds)
    }
}

@MainActor
final class SelectedZimFileViewModel: ObservableObject {
    @Published var selectedZimFileId: UUID?
    
    func reset() {
        selectedZimFileId = nil
    }
    
    func isSelected(_ zimFileId: UUID) -> Bool {
        selectedZimFileId == zimFileId
    }
}
