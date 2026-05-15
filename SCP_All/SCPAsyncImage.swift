import SwiftUI

// Загружает картинку с User-Agent (без него CDN отдаёт 403)
struct SCPAsyncImage<Placeholder: View>: View {
    let url: URL?
    let placeholder: () -> Placeholder

    @State private var image: UIImage? = nil
    @State private var loading = false

    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
                    .onAppear { load() }
            }
        }
    }

    private func load() {
        guard let url, !loading else { return }
        loading = true
        Task.detached {
            guard let data = try? await fetchBinaryData(url: url.absoluteString),
                  let img = UIImage(data: data) else { return }
            await MainActor.run { image = img }
        }
    }
}
