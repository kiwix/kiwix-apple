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
import SwiftUI

/// Which ZIM files the history listing covers
enum HistoryScope: String, CaseIterable, Identifiable {
    /// the ZIM file of the article currently open in the browser
    case currentBook
    case allBooks

    var id: String { rawValue }

    var name: String {
        switch self {
        case .currentBook:
            return LocalString.history_scope_current_book
        case .allBooks:
            return LocalString.history_scope_all_books
        }
    }
}

/// The reading history, grouped by the day of the visits
struct History: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @SectionedFetchRequest(
        sectionIdentifier: \HistoryItem.visitedDay,
        sortDescriptors: [
            SortDescriptor(\HistoryItem.visitedDay, order: .reverse),
            SortDescriptor(\HistoryItem.lastVisited, order: .reverse)
        ],
        predicate: History.buildPredicate(searchText: "", zimFileID: nil),
        animation: .easeInOut
    ) private var sections: SectionedFetchResults<String, HistoryItem>
    @State private var searchText = ""
    @State private var scope: HistoryScope = .allBooks
    @State private var isClearAllPresented = false
    /// Resolved from the last opened tab, when it was not handed over
    @State private var lastReadZimFileID: UUID?

    /// The ZIM file of the currently open article, if the caller knows about it.
    /// Without it, the ZIM file of the last opened tab is used.
    private let currentZimFileID: UUID?

    init(currentZimFileID: UUID? = nil) {
        self.currentZimFileID = currentZimFileID
    }

    /// The "book" of the ``HistoryScope/currentBook`` scope,
    /// without it there is nothing to switch between, and the scope picker is hidden
    private var scopeZimFileID: UUID? {
        currentZimFileID ?? lastReadZimFileID
    }

    var body: some View {
        LazyVGrid(columns: [gridItem], spacing: 12) {
            ForEach(sections) { section in
                GridSection(title: HistoryDay.title(forKey: section.id)) {
                    ForEach(section, id: \.self) { item in
                        Button {
                            NotificationCenter.openURL(item.articleURL, inNewTab: true)
                            if horizontalSizeClass == .compact {
                                dismiss()
                            }
                        } label: {
                            ArticleCell(historyData: HistoryArticleData(from: item))
                        }
                        .buttonStyle(.plain)
                        .modifier(HistoryContextMenu(item: item))
                    }
                }
            }
        }
        .modifier(GridCommon())
        .modifier(ToolbarRoleBrowser())
        .navigationTitle(LocalString.history_navigation_title)
        .searchable(text: $searchText, prompt: LocalString.common_search)
        .task { @MainActor in
            if currentZimFileID == nil {
                lastReadZimFileID = HistoryService.lastReadZimFileID()
            }
        }
        .toolbar {
            if scopeZimFileID != nil {
                ToolbarItem(placement: .principal) {
                    Picker(LocalString.history_navigation_title, selection: $scope) {
                        ForEach(HistoryScope.allCases) { option in
                            Text(option.name).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityIdentifier("history-scope-picker")
                }
            }
            ToolbarItem {
                Button(role: .destructive) {
                    isClearAllPresented = true
                } label: {
                    Label(LocalString.history_button_clear, systemImage: "trash")
                }
                .disabled(sections.isEmpty)
                .accessibilityIdentifier("clear-history-button")
            }
        }
        .confirmationDialog(
            LocalString.history_clear_confirmation_title,
            isPresented: $isClearAllPresented,
            titleVisibility: .visible
        ) {
            Button(LocalString.history_button_clear, role: .destructive) {
                HistoryService.clearAll()
            }
            Button(LocalString.common_button_cancel, role: .cancel) { }
        } message: {
            Text(LocalString.history_clear_confirmation_message)
        }
        .onChange(of: searchText) { _, _ in
            updatePredicate()
        }
        .onChange(of: scope) { _, _ in
            updatePredicate()
        }
        .overlay {
            if sections.isEmpty {
                Message(text: searchText.isEmpty ?
                        LocalString.history_overlay_empty_title :
                        LocalString.history_overlay_no_result_title)
            }
        }
    }

    private func updatePredicate() {
        sections.nsPredicate = Self.buildPredicate(
            searchText: searchText,
            zimFileID: scope == .currentBook ? scopeZimFileID : nil
        )
    }

    private var gridItem: GridItem {
        GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)
    }

    static func buildPredicate(searchText: String, zimFileID: UUID?) -> NSPredicate? {
        var predicates: [NSPredicate] = [HistoryItem.Predicate.zimFileNotMissing()]
        if !searchText.isEmpty {
            predicates.append(HistoryItem.Predicate.titleContains(searchText))
        }
        if let zimFileID {
            predicates.append(HistoryItem.Predicate.zimFile(id: zimFileID))
        }
        return NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
    }
}

private struct HistoryContextMenu: ViewModifier {
    let item: HistoryItem

    func body(content: Content) -> some View {
        content.contextMenu {
            Button {
                NotificationCenter.openURL(item.articleURL)
            } label: {
                Label(LocalString.history_context_menu_view_title, systemImage: "doc.richtext")
            }
            Button(role: .destructive) {
                HistoryService.delete(item)
            } label: {
                Label(LocalString.history_context_menu_remove_title, systemImage: "trash")
            }
        }
    }
}
