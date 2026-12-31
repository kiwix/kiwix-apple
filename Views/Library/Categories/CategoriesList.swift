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

struct CategoriesList: View {
    @State private var searchText = ""
    @State private var selectedLanguage: String
    @Default(.libraryLanguageCodes) private var libraryLanguageCodes
    @State private var categories: [Category]
    let dismiss: (@MainActor @Sendable () -> Void)?
    
    private static let cellHeight: CGFloat = 48
    private static let iconToHeight: CGFloat = 0.76
    
    init(dismiss: (@MainActor @Sendable () -> Void)?) {
        let selectedCode = Defaults[.libraryLanguageCodes].first ?? "eng"
        self.dismiss = dismiss
        self.selectedLanguage = selectedCode
        self.categories = CategoriesToLanguages().categoriesIn(languageCode: selectedCode)
    }
    
    var body: some View {
        Group {
            if searchText.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)], spacing: 12) {
                    ForEach(categories) { category in
                        linkTo(category: category)
                            .modifier(LinkButtonStyleModifier())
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
        .searchPresentationToolbarBehavior(.avoidHidingContent)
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
    
    @ViewBuilder
    private func linkTo(category: Category) -> some View {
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
            HStack {
                Favicon(category: category, sized: Self.cellHeight * Self.iconToHeight)
                    .padding(Self.cellHeight * (1.0 - Self.iconToHeight) * 0.5)
                ViewThatFits(in: .horizontal) {
                    Text(category.name)
                    Text(category.name)
                        .lineLimit(2, reservesSpace: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 12, height: 12)
                    .opacity(0.5)
            }
            .padding(.trailing)
            .padding(.vertical)
            .frame(height: Self.cellHeight)
        }
    }
}

private struct LinkButtonStyleModifier: ViewModifier {

    @State private var isHovering: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    
    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderless)
            .foregroundStyle(.primary)
            .background(CellBackground.colorFor(isHovering: isHovering, isSelected: false))
            .clipShape(CellBackground.clipShapeRectangle)
            .overlay {
                CellBackground.clipShapeRectangle
                    .stroke(.separator.opacity( colorScheme == .dark ? 1.0 : 0.5 ), lineWidth: 1)
            }
            .onHover { value in
                isHovering = value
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
