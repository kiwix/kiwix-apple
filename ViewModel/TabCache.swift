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

/// Keep one model per open tab. Return removed models to the caller for teardown
/// before any asynchronous work can interleave with another lookup.
@MainActor
final class TabCache<ID: Hashable, Model> {
    private var models: [ID: Model] = [:]

    func model(for id: ID, create: () -> Model) -> Model {
        if let existing = models[id] {
            return existing
        }
        let model = create()
        models[id] = model
        return model
    }

    func remove(_ id: ID) -> Model? {
        models.removeValue(forKey: id)
    }

    func removeAll(except ids: Set<ID>) -> [Model] {
        let removedIDs = models.keys.filter { !ids.contains($0) }
        return removedIDs.compactMap { models.removeValue(forKey: $0) }
    }
}
