import SwiftUI
import Combine

// MARK: - Simple in-memory image cache
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private init() {}
    
    func image(for key: String) -> UIImage? { cache.object(forKey: key as NSString) }
    func set(_ image: UIImage, for key: String) { cache.setObject(image, forKey: key as NSString) }
}

// MARK: - Loader
final class ImageLoader: ObservableObject {
    @Published var image: UIImage?
    private var cancellable: AnyCancellable?
    
    func load(from url: URL) {
        let key = url.absoluteString
        if let cached = ImageCache.shared.image(for: key) {
            self.image = cached
            return
        }
        cancellable = URLSession.shared.dataTaskPublisher(for: url)
            .map { UIImage(data: $0.data) }
            .replaceError(with: nil)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] img in
                guard let self, let img else { return }
                ImageCache.shared.set(img, for: key)
                self.image = img
            }
    }
    
    func cancel() { cancellable?.cancel() }
}

// MARK: - CachedAsyncImage
struct CachedAsyncImage<Placeholder: View>: View {
    let url: URL?
    @ViewBuilder var placeholder: () -> Placeholder
    @StateObject private var loader = ImageLoader()
    
    var body: some View {
        Group {
            if let img = loader.image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .onAppear {
            if let url { loader.load(from: url) }
        }
        .onDisappear { loader.cancel() }
    }
}