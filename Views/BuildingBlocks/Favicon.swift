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

struct Favicon: View {
    @State private var imageData: Data?
    @Environment(\.colorScheme) private var colorScheme

    private let category: Category
    private let imageURL: URL?
    private let includeBackground: Bool

    init(category: Category, includeBackground: Bool = true, imageData: Data? = nil, imageURL: URL? = nil) {
        self.category = category
        self.imageURL = imageURL
        self.includeBackground = includeBackground
        self._imageData = State(wrappedValue: imageData)
    }

    var body: some View {
        ZStack {
            if includeBackground, colorScheme == .dark {
                RoundedRectangle(cornerSize: CGSize(width: 3, height: 3))
                    .fill(Color.white)
                    .scaledToFit()
            }
            image.scaledToFit().cornerRadius(3)
                .aspectRatio(1, contentMode: .fit)
        }
        .task {
            guard let imageURL = imageURL, imageData == nil else { return }
            if let imgData = try? await Self.asyncImageData(url: imageURL) {
                imageData = imgData
                FaviconSaver.shared.saveData(imgData, for: imageURL)
            }
        }
    }

    @ViewBuilder
    var image: some View {
        #if os(macOS)
        if let data = imageData, let image = NSImage(data: data) {
            Image(nsImage: image).resizable()
        } else {
            Image(category.icon).resizable()
        }
        #elseif os(iOS)
        if let data = imageData, let image = UIImage(data: data) {
            Image(uiImage: image).resizable()
        } else {
            Image(category.icon).resizable()
        }
        #endif
    }
    
    static func asyncImageData(url: URL) async throws -> Data? {
        var request = URLRequest(url: url)
        request.allHTTPHeaderFields = ["User-Agent": UserAgent.current]
        let session = URLSession.shared
        session.configuration.requiresDNSSECValidation = true
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse,
              response.statusCode == 200,
              let mimeType = response.mimeType,
              mimeType.contains("image") else {
            return nil
        }
        return data
    }
}

struct Favicon_Previews: PreviewProvider {
    static var previews: some View {
        let img = "https://opds.library.kiwix.org/catalog/v2/illustration/7b656250-40ad-8d4d-5fa2-1486590278da/?size=48"
        Favicon(
            category: .wikipedia,
            imageData: nil,
            imageURL: URL(string: img)!
        ).frame(width: 200, height: 200).previewLayout(.sizeThatFits)
        Favicon(
            category: .ted,
            imageData: nil,
            imageURL: nil
        ).frame(width: 200, height: 200).previewLayout(.sizeThatFits)
    }
}
