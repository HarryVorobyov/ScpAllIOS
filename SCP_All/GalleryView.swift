import SwiftUI

// MARK: - GalleryEntry (for full gallery, not just carousel)

struct GalleryItem: Identifiable {
    let id = UUID()
    let imageUrl: URL
    let scpId: Int?
    let abbr: String?
}

// MARK: - GalleryPreviewSession (in-memory singleton)

final class GalleryPreviewSession {
    static let shared = GalleryPreviewSession()
    private(set) var items: [GalleryItem] = []
    private(set) var startIndex: Int = 0
    private init() {}
    func replace(_ items: [GalleryItem], startIndex: Int = 0) {
        self.items = items
        self.startIndex = startIndex
    }
}

// MARK: - GalleryView

struct GalleryView: View {
    @StateObject private var vm = GalleryViewModel()
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            if vm.isLoading && vm.items.isEmpty {
                ProgressView().tint(.white).scaleEffect(1.4)
            } else if vm.items.isEmpty {
                Text("No images found")
                    .foregroundColor(Color(hex: "#8B95A5"))
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 3) {
                        ForEach(Array(vm.items.enumerated()), id: \.element.id) { idx, entry in
                            NavigationLink(value: AppDestination.galleryDetail(scpId: entry.scpId ?? 0, startIndex: idx)) {
                                GalleryCell(entry: entry)
                            }
                            .buttonStyle(.plain)
                            .onAppear {
                                if idx == vm.items.count - 20 { vm.loadNextPage() }
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle("Gallery")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    vm.toggleSort()
                } label: {
                    Image(systemName: vm.isSortRandom ? "shuffle" : "list.number")
                        .foregroundColor(Color(hex: "#E8EAED"))
                }
            }
        }
        .onAppear { vm.load() }
    }
}

// MARK: - GalleryCell

private struct GalleryCell: View {
    let entry: GalleryItem
    var body: some View {
        SCPAsyncImage(url: entry.imageUrl) { Color(hex: "#0F141C") }
            .aspectRatio(1, contentMode: .fill)
            .clipped()
    }
}

// MARK: - GalleryViewModel

@MainActor
final class GalleryViewModel: ObservableObject {
    @Published var items: [GalleryItem] = []
    @Published var isLoading = false
    @Published var isSortRandom: Bool = AppSettings.gallerySortRandom

    private let db = AppDatabase.shared
    private var offset = 0
    private var orderedItems: [GalleryItem] = []

    func load() {
        offset = 0
        items = []
        orderedItems = []
        loadNextPage()
    }

    func loadNextPage() {
        guard !isLoading else { return }
        isLoading = true
        let db = self.db
        let currentOffset = offset
        Task.detached {
            let rows = db.galleryPaged(offset: currentOffset, limit: 100)
            var newItems: [GalleryItem] = []
            for row in rows {
                for imgName in row.images {
                    if let url = URL(string: imgBaseUrl() + imgName) {
                        newItems.append(GalleryItem(imageUrl: url, scpId: row.id, abbr: row.abbr))
                    }
                }
            }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.orderedItems.append(contentsOf: newItems)
                self.items = self.isSortRandom ? self.orderedItems.shuffled() : self.orderedItems
                self.offset += rows.count
                self.isLoading = false
                // Update session for detail view
                GalleryPreviewSession.shared.replace(self.items)
            }
        }
    }

    func toggleSort() {
        isSortRandom.toggle()
        AppSettings.gallerySortRandom = isSortRandom
        items = isSortRandom ? orderedItems.shuffled() : orderedItems
        GalleryPreviewSession.shared.replace(items)
    }
}

// MARK: - GalleryDetailView

struct GalleryDetailView: View {
    let scpId: Int
    let startIndex: Int
    @State private var current: Int
    @State private var entries: [GalleryItem]

    init(scpId: Int, startIndex: Int) {
        self.scpId = scpId
        self.startIndex = startIndex
        let session = GalleryPreviewSession.shared.items
        _entries = State(initialValue: session.isEmpty ? [] : session)
        _current = State(initialValue: min(startIndex, max(0, session.count - 1)))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if entries.isEmpty {
                Text("No images")
                    .foregroundColor(.white)
            } else {
                TabView(selection: $current) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                        SCPAsyncImage(url: entry.imageUrl) { Color(hex: "#0F141C") }
                            .scaledToFit()
                            .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }
        }
        .navigationTitle(entries[safe: current]?.abbr ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            if let id = entries[safe: current]?.scpId {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: AppDestination.articleReader(scpId: id)) {
                        Image(systemName: "doc.text")
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                }
            }
        }
    }
}

// MARK: - Color helper

private extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: .init(charactersIn: "#"))
        let val = UInt64(h, radix: 16) ?? 0
        self.init(red: Double((val >> 16) & 0xFF) / 255,
                  green: Double((val >> 8)  & 0xFF) / 255,
                  blue:  Double( val        & 0xFF) / 255)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
