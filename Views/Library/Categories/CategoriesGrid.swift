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
    
    init(dismiss: (@MainActor @Sendable () -> Void)?) {
        let selectedCode = Defaults[.libraryLanguageCodes].first ?? "eng"
        self.dismiss = dismiss
        self.selectedLanguage = selectedCode
        self.categories = CategoriesToLanguages().categoriesIn(languageCode: selectedCode)
    }
    
    var body: some View {
        Group {
            if searchText.isEmpty {
                CategorySection(title: LocalString.explore_categories_section_title) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 9),
                                        GridItem(.flexible())],
                              spacing: 8) {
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

struct CategorySection<Content: View>: View {
    private let title: String
    private let contentView: () -> Content
    
    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        contentView = content
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            Text(title)
                .font(.title3)
                .bold()
                .multilineTextAlignment(.leading)
                .padding(.leading)
            contentView()
        }
    }
    
}

struct CategoryGridCell: View {
    let category: Category
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        HStack(spacing: 9) {
            Image(category.icon)
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 24)
                .background(
                    colorScheme == .dark ? Color.white : Color.clear,
                    in: RoundedRectangle(cornerRadius: 3, style: .continuous)
                )
                .frame(width: 36, height: 36)
                .background(
                    category.iconBackgroundColor.opacity(colorScheme == .dark ? 0.24 : 0.1),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .accessibilityHidden(true)

            Text(category.name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 60, maxHeight: 60)
        .background(
            CellBackground.colorFor(isHovering: false),
            in: CellBackground.clipShapeRectangle
        )
        .overlay {
            CellBackground.clipShapeRectangle
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06))
        }
        .contentShape(CellBackground.clipShapeRectangle)
    }
}

private extension Category {
    var iconBackgroundColor: Color {
        switch self {
        case .wikipedia, .stackExchange:
            return .blue
        case .wikibooks:
            return .orange
        case .wikinews:
            return .indigo
        case .wikiquote:
            return .purple
        case .wikisource:
            return .brown
        case .wikiversity:
            return .teal
        case .wikivoyage:
            return .green
        case .wiktionary:
            return .cyan
        case .vikidia:
            return .yellow
        case .ted:
            return .red
        case .other:
            return .secondary
        }
    }
}
