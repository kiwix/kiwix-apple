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

import SwiftUI

struct SheetContent<Content: View>: View {
    @Environment(\.dismiss) private var dismiss

    let content: Content
    private let path: Binding<[LibraryDestination]>?

    init(path: Binding<[LibraryDestination]>? = nil, @ViewBuilder content: () -> Content) {
        self.path = path
        self.content = content()
    }

    var body: some View {
        #if os(macOS)
        content
        #elseif os(iOS)
        navigationStack
        #endif
    }

    #if os(iOS)
    @ViewBuilder
    private var navigationStack: some View {
        if let path {
            NavigationStack(path: path) {
                navigationContent
            }.navigationViewStyle(.stack)
        } else {
            NavigationStack {
                navigationContent
            }.navigationViewStyle(.stack)
        }
    }

    private var navigationContent: some View {
        content.toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Text(LocalString.common_button_done).fontWeight(.semibold)
                }
            }
        }
    }
    #endif
}
