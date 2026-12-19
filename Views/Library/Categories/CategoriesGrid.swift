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
    let dismiss: (@MainActor @Sendable () -> Void)?
    private static let columns: [GridItem] = [GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)]
    private static let columnSpacing: CGFloat? = nil
    
    init(dismiss: (@MainActor @Sendable () -> Void)?) {
        let selectedCode = Defaults[.libraryLanguageCodes].first ?? "eng"
        self.dismiss = dismiss
        self.selectedLanguage = selectedCode
        self.categories = CategoriesToLanguages().categoriesIn(languageCode: selectedCode)
    }
    
    var body: some View {
        Group {
            if searchText.isEmpty {
                LazyVGrid(columns: Self.columns, spacing: Self.columnSpacing) {
                    ForEach(categories) { category in
                        NavigationLink {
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
                        } label: {
                            CategoryGridCell(category: category)
                        }
#if os(macOS)
                        .tint(Color.accentColor)
#endif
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
        
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .onChange(of: selectedLanguage) { _, newValue in
            categories = CategoriesToLanguages().categoriesIn(languageCode: newValue)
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
        .toolbar {
            ToolbarItem(placement: ToolbarItemPlacement.forLanguageButton()) {
                ToggleAroundLanguageButton(items: $libraryLanguageCodes, selection: $selectedLanguage)
                    .disabled($libraryLanguageCodes.count <= 1)
            }
        }
        .onAppear {
            Task {
                await LibraryViewModel().start(isUserInitiated: false)
            }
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
    
    var body: some View {
        HStack {
            Label(title: {
//                Text(category.name)
                Text("")
            }, icon: {
                Favicon(category: category).frame(width: 20, height: 20)
            })
            .padding(.vertical)
            Spacer()
        }
//        Label(title: category.name, icon: Favicon(category: category))
//        HStack {
//            Favicon(category: category)
//                .scaledToFit()
////            Image(category.icon)
////                .scaledToFit()
//                .frame(width: 32, height: 32)
//                .padding(.leading, 16)
//                .padding(.trailing, 8)
//            Text(category.name)
//                .padding(.vertical)
//            Spacer()
//        }
        #if os(iOS)
        .background(CellBackground.colorFor(isHovering: false),
                    in: RoundedRectangle(
                        cornerSize: CGSize(width: 4, height: 4),
                        style: .continuous
                    ))
        #endif
    }
    
}
