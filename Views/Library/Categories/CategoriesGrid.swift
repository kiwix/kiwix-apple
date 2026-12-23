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
import SwiftUI

struct CategoriesGrid: View {
    @State private var searchText = ""
    @State private var selectedLanguage: String
    @Default(.libraryLanguageCodes) private var libraryLanguageCodes
    @State private var categories: [Category]
    @State private var selectedCategory: Category?
    @State private var isOnScreen = false
    let dismiss: (@MainActor @Sendable () -> Void)?
    
    init(dismiss: (@MainActor @Sendable () -> Void)?) {
        let enabledLanguageCodes: [String] = Defaults[.libraryLanguageCodes]
        let savedLanguageCode: String? = Defaults[.selectedLanguage]
        let selectedCode: String
        if let savedLanguageCode, enabledLanguageCodes.contains(savedLanguageCode) {
            selectedCode = savedLanguageCode
        } else {
            selectedCode = enabledLanguageCodes.first ?? "eng"
        }
        let categories = CategoriesToLanguages().categoriesIn(languageCode: selectedCode)
        self.dismiss = dismiss
        self.selectedLanguage = selectedCode
        self.categories = categories
        // Restored before the first render, so that coming back to this tab shows
        // the previously browsed category without a navigation animation.
        self._selectedCategory = State(
            initialValue: Defaults[.selectedCategory].flatMap { savedId in
                categories.first(where: { $0.id == savedId })
            }
        )
    }
    
    var body: some View {
        Group {
            if searchText.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)]) {
                    ForEach(categories) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            CategoryGridCell(category: category)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .modifier(GridCommon(edges: .all))
                .navigationTitle(MenuItem.explore.name)
            } else { // searching
#if os(macOS)
                DetailSidePanel(content: {
                    ZimFilesCategoryResult(categoryBy: CategoryBy.search(searchText),
                                           selectedLanguage: $selectedLanguage,
                                           dismiss: self.dismiss
                    )
                })
                .navigationTitle(CategoryBy.search(searchText).navTitle())
#else
                ZimFilesCategoryResult(categoryBy: CategoryBy.search(searchText),
                                       selectedLanguage: $selectedLanguage,
                                       dismiss: self.dismiss
                )
                .navigationTitle(CategoryBy.search(searchText).navTitle())
#endif
            }
        }
        .navigationDestination(item: $selectedCategory) { category in
#if os(macOS)
            DetailSidePanel(content: {
                ZimFileSingleCategory(
                    category: category,
                    selectedLanguage: $selectedLanguage,
                    libraryLanguageCodes: $libraryLanguageCodes,
                    dimiss: self.dismiss
                )})
#else
            ZimFileSingleCategory(
                category: category,
                selectedLanguage: $selectedLanguage,
                libraryLanguageCodes: $libraryLanguageCodes,
                dimiss: self.dismiss
            )
#endif
        }
        
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .onChange(of: selectedLanguage) { _, newValue in
            categories = CategoriesToLanguages().categoriesIn(languageCode: newValue)
            Defaults[.selectedLanguage] = newValue
        }
        .task(id: selectedCategory) {
            guard let selectedCategory else {
                // Leaving the tab also resets the destination, so only clear the
                // saved category when the grid is known to be still on screen.
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, isOnScreen else { return }
                Defaults[.selectedCategory] = nil
                return
            }
            Defaults[.selectedCategory] = selectedCategory.id
        }
        .onChange(of: libraryLanguageCodes) {
            if !libraryLanguageCodes.contains(selectedLanguage) {
                selectedLanguage = libraryLanguageCodes.first ?? "eng"
            }
        }
        .searchable(
            text: $searchText,
            placement: SearchFieldPlacement.inNavBarDrawer(),
            prompt: LocalString.common_search
        )
        .searchPresentationToolbarBehavior(.avoidHidingContent)
        .toolbar {
            ToolbarItem(placement: ToolbarItemPlacement.forLanguageButton()) {
                ToggleAroundLanguageButton(items: $libraryLanguageCodes, selection: $selectedLanguage)
                    .disabled($libraryLanguageCodes.count <= 1)
            }
        }
        .onAppear {
            isOnScreen = true
            Task {
                await LibraryViewModel().start(isUserInitiated: false)
            }
        }
        .onDisappear {
            isOnScreen = false
        }
    }
}

extension ToolbarItemPlacement {
    static func forLanguageButton() -> Self {
#if os(iOS)
        .topBarTrailing
#else
        .secondaryAction
#endif
    }
}

struct CategoryGridCell: View {
    let category: Category
    @State private var isHovering: Bool = false
    
    var body: some View {
        HStack {
            Label(title: {
                Text(category.name)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .lineLimit(2)
            }, icon: {
                Favicon(category: category, includeBackground: false).frame(height: 20)
            })
            Spacer()
        }
        .padding()
        .background(CellBackground.colorFor(isHovering: isHovering, isSelected: false))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onHover { self.isHovering = $0 }
    }
    
}
