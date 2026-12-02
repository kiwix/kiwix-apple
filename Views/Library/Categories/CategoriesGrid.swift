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
        VStack(alignment: .leading, spacing: 5) {
            Favicon(category: category, imageAspectRatio: iconAspectRatio)
                .frame(width: iconSize.width, height: iconSize.height)
                .frame(width: 30, height: 30)
                .background(
                    category.iconBackgroundColor.opacity(colorScheme == .dark ? 0.24 : 0.1),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .accessibilityHidden(true)

            Text(category.name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 73, alignment: .leading)
        .background(
            colorScheme == .dark ? Color.secondaryBackground : Color.background,
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06))
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.12 : 0.045), radius: 4, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private var iconSize: CGSize {
        let artworkHeight: CGFloat = 24
        switch category {
        case .ted:
            return CGSize(width: artworkHeight * 324 / 119, height: artworkHeight)
        // Vikidia's visible bounds are 128 × 63 within a 128 × 69 image.
        case .vikidia:
            return CGSize(width: artworkHeight * 128 / 63, height: artworkHeight * 69 / 63)
        default:
            return CGSize(width: 24, height: 24)
        }
    }

    private var iconAspectRatio: CGFloat {
        switch category {
        case .ted:
            return 324 / 119
        case .vikidia:
            return 128 / 69
        default:
            return 1
        }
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