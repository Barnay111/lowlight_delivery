import SwiftUI
import UIKit

/// Catalog image: a URL from the backend (venue/dish photos) is downloaded once and cached in memory
/// and on disk; anything else is a bundled asset name (UI artwork such as the promo banner).
struct CatalogImage: View {
    let source: String
    var contentMode: ContentMode = .fill

    @StateObject private var loader = RemoteImageLoader()

    static func exists(_ source: String) -> Bool {
        source.hasPrefix("http") || (!source.isEmpty && UIImage(named: source) != nil)
    }

    /// Logos are shown whole; photos are cropped
    static func isLogo(_ source: String) -> Bool {
        (source as NSString).lastPathComponent.hasPrefix("logo_")
    }

    var body: some View {
        if source.hasPrefix("http") {
            ZStack {
                if let image = loader.image {
                    Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
                } else {
                    Color(hex: "#F2F3F5")
                }
            }
            .onAppear { loader.load(source) }
            .onChange(of: source) { _, new in loader.load(new) }
        } else if UIImage(named: source) != nil {
            Image(source).resizable().aspectRatio(contentMode: contentMode)
        } else {
            Color.clear
        }
    }
}

@MainActor
final class RemoteImageLoader: ObservableObject {
    @Published var image: UIImage?
    private var current: String?

    private static let memory = NSCache<NSString, UIImage>()
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 20 << 20, diskCapacity: 200 << 20)
        config.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: config)
    }()

    func load(_ urlString: String) {
        guard current != urlString else { return }
        current = urlString
        if let cached = Self.memory.object(forKey: urlString as NSString) {
            image = cached
            return
        }
        image = nil
        guard let url = URL(string: urlString) else { return }
        Task {
            guard let (data, _) = try? await Self.session.data(from: url), let img = UIImage(data: data) else { return }
            Self.memory.setObject(img, forKey: urlString as NSString)
            if current == urlString { image = img }
        }
    }
}
