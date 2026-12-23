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
import SwiftUI
import WebKit
import Combine

@MainActor
final class NavigationViewModel: ObservableObject {
    let uuid = UUID()
    // remained optional due to focusedSceneValue conformance
    @Published var currentItem: NavigationItem? = .loading {
        didSet {
            Log.Navigation.debug("\(#file) \(#function): \(self.currentItem.debugDescription)")
        }
    }
    private(set) var showDownloads = PassthroughSubject<Void, Never>()
    
    private var openingFilesTask: Task<Void, Never>?

    /// The pushed pages of each section. Kept outside of the views, so that
    /// leaving a section - and the section view being recreated - does not
    /// pop its sub-navigation.
    @Published private var sectionPaths: [MenuItem: [LibraryDestination]] = [:]
    
    #if os(macOS)
    var isTerminating: Bool = false
    
    /// Used to store temporarily the value of the tabID for a newly opened window
    static var tabIDToUseOnNewTab: NSManagedObjectID?

    var currentTabId: NSManagedObjectID {
        guard let currentTabIdValue else {
            let newTabId: NSManagedObjectID
            // when opening a new tab, use a preconfigured tabID
            if let tabIDToUseOnNewTab = Self.tabIDToUseOnNewTab {
                newTabId = tabIDToUseOnNewTab
                Self.tabIDToUseOnNewTab = nil
            } else {
                newTabId = createTab()
            }
            currentTabIdValue = newTabId
            return newTabId
        }
        return currentTabIdValue
    }

    private var currentTabIdValue: NSManagedObjectID?
    #endif
    
    #if os(iOS)
    
    private var emptyTabChangedTask: Task<Void, Never>?
    
    #endif

    init() {
        restoreSectionPaths()
        #if os(iOS)
        enforceOneOnlyOneEmptyTab()
        emptyTabChangedTask = Task {
            for await _ in NotificationCenter.default.notifications(named: .enforceOneEmptyTab) {
                enforceOneOnlyOneEmptyTab()
            }
        }
        #endif
    }

    #if os(iOS)
    
    /// make sure we have 1 and only 1 empty tab
    private func enforceOneOnlyOneEmptyTab() {
        let context = Database.shared.viewContext
        if var emptyTabs = try? context.fetch(Tab.fetchRequestEmptyTabs()) {
            switch emptyTabs.count {
            case 0:
                _ = Self.makeTab(context: context)
            case 1:
                // this is what we want
                // but make sure it's the first in the list
                // with a distant date no other tab can match
                emptyTabs.first?.created = Date.distantFuture
            default:
                // remove all the extra ones
                while emptyTabs.count > 1 {
                    let tabToDelete = emptyTabs.removeFirst()
                    context.delete(tabToDelete)
                }
                if context.hasChanges {
                    try? context.save()
                }
            }
        }
    }
    
    #endif

    // MARK: - Tab Management

    nonisolated static func makeTab(context: NSManagedObjectContext) -> Tab {
        let tab = Tab(context: context)
        #if os(iOS)
        // make sure it's always ordered as first
        // with a creation date, no other tab can match
        tab.created = Date.distantFuture
        #else
        tab.created = Date()
        #endif
        tab.lastOpened = Date()
        try? context.obtainPermanentIDs(for: [tab])
        try? context.save()
        return tab
    }

    func navigateToMostRecentTab() {
        Task {
            await navigateToMostRecentTabAsync()
        }
    }

    private func navigateToMostRecentTabAsync() async {
        let fetchRequest = Tab.fetchRequestLastOpened()
        let context = Database.shared.viewContext
        let tab = (try? context.fetch(fetchRequest).first) ?? Self.makeTab(context: context)
        await MainActor.run { [weak self] in
            Log.Navigation.debug("\(#function)")
            self?.currentItem = NavigationItem.tab(objectID: tab.objectID)
        }
    }

    @discardableResult
    func createTab() -> NSManagedObjectID {
        let context = Database.shared.viewContext
        let tab = Self.makeTab(context: context)
        #if !os(macOS)
        Log.Navigation.debug("\(#function)")
        currentItem = NavigationItem.tab(objectID: tab.objectID)
        #endif
        return tab.objectID
    }

    @MainActor
    func tabIDFor(url: URL?) -> NSManagedObjectID {
        guard let url,
              let coordinator = Database.shared.viewContext.persistentStoreCoordinator,
              let tabID = coordinator.managedObjectID(forURIRepresentation: url),
              // make sure it's not went missing
              let tab = try? Database.shared.viewContext.existingObject(with: tabID) as? Tab,
              tab.zimFile != nil
        else {
            return createTab()
        }
        return tabID
    }
    
    func deleteTabsWithMissingZimFiles() async {
        let tabIDsToClose: [NSManagedObjectID] = await Database.shared.viewContext.perform {
            let predicate = Tab.Predicate.zimFileMissing()
            let context = Database.shared.viewContext
            var tabIDsToClose: [NSManagedObjectID] = []
            let tabsRequest = Tab.fetchRequest(predicate: predicate)
            guard let tabs = try? context.fetch(tabsRequest), !tabs.isEmpty else {
                return []
            }
            for tab in tabs {
                tabIDsToClose.append(tab.objectID)
                context.delete(tab)
                // destroy the BrowserViewModel
            }
            if context.hasChanges {
                try? context.save()
            }
            return tabIDsToClose
        }
        for tabID in tabIDsToClose {
            BrowserViewModel.destroyTabById(id: tabID)
        }
        print("NavigationViewModel.deleteTabs by: \(tabIDsToClose)")
        // if the currently selected tab was deleted
        if case let .tab(tabID) = currentItem, tabIDsToClose.contains(tabID) {
            await navigateToMostRecentTabAsync()
        }
    }

    /// Delete a single tab, and select another tab
    /// Note: do not use in a loop to delete more than 1 tab
    /// - Parameter tabID: ID of the tab to delete
    func deleteTab(tabID: NSManagedObjectID) async {
        let currentItemValue = currentItem
        let newTabId: NSManagedObjectID? = await Database.shared.viewContext.perform {
            let context = Database.shared.viewContext
            let sortByCreation = [NSSortDescriptor(key: "created", ascending: false)]
            guard let tabs: [Tab] = try? context.fetch(Tab.fetchRequest(predicate: Tab.Predicate.notMissing(),
                                                                        sortDescriptors: sortByCreation)),
                  let tab: Tab = tabs.first(where: { $0.objectID == tabID }) else {
                return nil
            }
            let newlySelectedTab: Tab?
            if case let .tab(selectedTabID) = currentItemValue, selectedTabID == tabID {
                // select a closeBy tab if the currently selected tab is to be deleted
                newlySelectedTab = tabs.closeBy(toWhere: { $0.objectID == tabID }) ?? Self.makeTab(context: context)
            } else if tabs.count == 1 {
                // we are deleting the last tab and the selection is somewhere else
                newlySelectedTab = Self.makeTab(context: context)
            } else {
                newlySelectedTab = nil // the current selection should remain
            }
            // delete tab
            context.delete(tab)
            try? context.save()
            
            return newlySelectedTab?.objectID
        }
            
        // destroy the BrowserViewModel
        BrowserViewModel.destroyTabById(id: tabID)

        // update selection if needed
        if let newTabId {
            Log.Navigation.debug("\(#function)")
            currentItem = NavigationItem.tab(objectID: newTabId)
        }
    }

    /// Delete all tabs, and open a new tab
    /// - Parameter keepEmpty: on iOS we do want to keep the empty one
    func deleteAllTabs(keepEmpty: Bool = false) async {
        let tabIdsToDelete = await Database.shared.viewContext.perform {
            let context = Database.shared.viewContext
            let request = if keepEmpty {
                // delete all non empty ones
                Tab.fetchRequestNonEmptyTabs()
            } else {
                // delete all existing tabs
                Tab.fetchRequest()
            }
            let tabs = try? context.fetch(request)
            var tabIds: [NSManagedObjectID] = []
            tabs?.forEach {
                tabIds.append($0.objectID)
                context.delete($0)
            }
            try? context.save()
            return tabIds
        }
        for tabId in tabIdsToDelete {
            // destroy the BrowserViewModel
            BrowserViewModel.destroyTabById(id: tabId)
        }
        // create new tab via navigateToMostRecent fallback
        await navigateToMostRecentTabAsync()
    }

    #if os(macOS)
    /// On closing a ZIM, this clears out the currentTabId if needed
    /// Effectively recreating BrowserViewModel and the wkwebview
    /// from scratch
    /// - Parameter tabIds: the ones that should remain
    func keepOnlyTabsBy(tabIds: Set<NSManagedObjectID>) {
        guard let currentId = currentTabIdValue,
              !tabIds.contains(currentId) else {
            return
        }
        // setting it to nil ensures a new tab (and webview) will be created
        // on accessing the public currentTabId
        currentTabIdValue = nil
    }
    #endif
    
    #if os(iOS)
    func observeOpeningFiles() {
        openingFilesTask = Task {
            // open main page or open in new tab via long tap
            for await notification in NotificationCenter.default.notifications(named: .openURL) {
                guard let url = notification.userInfo?["url"] as? URL else { return }
                let inNewTab = notification.userInfo?["inNewTab"] as? Bool ?? false
                let deepLinkId: UUID?
                if case .deepLink(.some(let linkID)) = notification.userInfo?["context"] as? OpenURLContext {
                    deepLinkId = linkID
                } else {
                    deepLinkId = nil
                }
                Task { @MainActor in
                    if !inNewTab, case let .tab(tabID) = currentItem {
                        BrowserViewModel.getCached(tabID: tabID).load(url: url)
                    } else {
                        let tabID = createTab()
                        BrowserViewModel.getCached(tabID: tabID).load(url: url)
                    }
                    if let deepLinkId {
                        DeepLinkService.shared.stopFor(uuid: deepLinkId)
                    }
                }
            }
        }
    }
    #endif

    // MARK: - Section navigation

    /// The sub-navigation of a section, as a binding for its `NavigationStack`.
    ///
    /// Every section keeps its own path, so switching between them never
    /// pops what was pushed in the one we leave, and coming back shows the
    /// same page again.
    func pathBinding(for item: MenuItem?) -> Binding<[LibraryDestination]> {
        Binding(
            get: { [weak self] in
                guard let self, let item else { return [] }
                return self.sectionPaths[item] ?? []
            },
            set: { [weak self] newValue in
                guard let self, let item else { return }
                guard self.sectionPaths[item] != newValue else { return }
                self.sectionPaths[item] = newValue
                self.saveSectionPaths()
            }
        )
    }

    /// Push a page on top of the currently shown section.
    func push(_ destination: LibraryDestination, in item: MenuItem?) {
        guard let item else { return }
        sectionPaths[item, default: []].append(destination)
        saveSectionPaths()
    }

    private func restoreSectionPaths() {
        guard let data = Defaults[.savedSectionNavigation],
              let saved = try? JSONDecoder().decode([String: [LibraryDestination]].self, from: data) else {
            return
        }
        for (key, path) in saved {
            if let item = MenuItem(rawValue: key) {
                sectionPaths[item] = path
            }
        }
    }

    private func saveSectionPaths() {
        var saved: [String: [LibraryDestination]] = [:]
        for (item, path) in sectionPaths where !path.isEmpty && path.allSatisfy(\.isRestorable) {
            saved[item.rawValue] = path
        }
        Defaults[.savedSectionNavigation] = try? JSONEncoder().encode(saved)
    }
}

/// A page that can be pushed on top of a section.
///
/// The pushed pages are kept as values, instead of being owned by the views,
/// so that the navigation state of a section survives the section being
/// switched away from, and the app being relaunched.
enum LibraryDestination: Hashable, Codable {
    case category(Category)
    case zimFile(UUID)

    /// Whether this page can still be resolved after a relaunch.
    var isRestorable: Bool {
        switch self {
        case .category:
            return true
        case .zimFile:
            // the ZIM file might have been removed meanwhile
            return false
        }
    }
}

extension Array {

    /// Return an element close to the one defined in the where callback,
    /// either the one before or if this is the first, the one after
    /// - Parameter toWhere: similar role as in find(where: ) closure, this element is never returned
    /// - Returns: the element before or the one after, never the one that matches by toWhere:
    func closeBy(toWhere whereCallback: @escaping (Element) -> Bool) -> Element? {
        var previous: Element?
        var returnNext: Bool = false
        for element in self {
            if returnNext {
                return element
            }
            if whereCallback(element) {
                if let previous {
                    return previous
                } else {
                    returnNext = true
                }
            } else {
                previous = element
            }
        }
        return previous
    }
}
