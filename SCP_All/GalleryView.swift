import SwiftUI
internal import Combine

// MARK: - GalleryItem

struct GalleryItem: Identifiable {
    let id = UUID()
    let imageUrl: URL
    let scpId: Int?
    let abbr: String?
}

// MARK: - GalleryPreviewSession

final class GalleryPreviewSession {
    static let shared = GalleryPreviewSession()
    private(set) var items: [GalleryItem] = []
    private init() {}
    func replace(_ items: [GalleryItem]) {
        self.items = items
    }
}

// MARK: - GalleryView

struct GalleryView: View {
    @StateObject private var vm = GalleryViewModel()
    private let columns = [
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3)
    ]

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
                Button { vm.toggleSort() } label: {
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
        Color(hex: "#0F141C")
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                SCPAsyncImage(url: entry.imageUrl) { Color(hex: "#0F141C") }
                    .scaledToFill()
            )
            .clipped()
            .overlay(alignment: .topLeading) {
                if let abbr = entry.abbr, !abbr.isEmpty {
                    Text(abbr)
                        .font(.system(size: 10))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.55))
                        .cornerRadius(4)
                        .padding(4)
                }
            }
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
    @StateObject private var detailVM = GalleryDetailVM()

    init(scpId: Int, startIndex: Int) {
        self.scpId = scpId
        self.startIndex = startIndex
        let session = GalleryPreviewSession.shared.items
        _entries = State(initialValue: session.isEmpty ? [] : session)
        // Find by scpId first: carousel passes its own index, not the full-gallery session index.
        let found = session.firstIndex(where: { $0.scpId == scpId })
        _current = State(initialValue: found ?? min(startIndex, max(0, session.count - 1)))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            if entries.isEmpty {
                Text("No images").foregroundColor(.white)
            } else {
                TabView(selection: $current) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                        SCPAsyncImage(url: entry.imageUrl) { Color(hex: "#0F141C") }
                            .scaledToFit()
                            .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))

                bottomBar
            }
        }
        .navigationTitle(entries[safe: current]?.abbr ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { loadForCurrent() }
        .onChange(of: current) { _ in loadForCurrent() }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            Text(entries[safe: current]?.abbr ?? "")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(hex: "#E8EAED"))
                .lineLimit(1)

            Spacer()

            HStack(spacing: 22) {
                Button { detailVM.toggleFav() } label: {
                    heartIcon(filled: detailVM.scpItem?.fav == 1)
                        .font(.system(size: 20))
                        .foregroundColor(detailVM.scpItem?.fav == 1 ? .red : Color(hex: "#E8EAED"))
                }

                Button { detailVM.toggleBookmark() } label: {
                    Image(systemName: detailVM.scpItem?.bookmark == 1 ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: "#E8EAED"))
                }

                Button { detailVM.toggleSave() } label: {
                    Image(systemName: detailVM.scpItem?.save == 1 ? "trash" : "arrow.down.circle")
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: "#E8EAED"))
                }

                if let id = detailVM.scpItem?.id {
                    NavigationLink(value: AppDestination.articleReader(scpId: id)) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 20))
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .padding(.bottom, 8)
        .background(Color(hex: "#0D1117").opacity(0.92))
    }

    private func loadForCurrent() {
        guard let id = entries[safe: current]?.scpId else { return }
        detailVM.load(id: id)
    }
}

// MARK: - GalleryDetailVM

@MainActor
final class GalleryDetailVM: ObservableObject {
    @Published var scpItem: ScpItem? = nil

    func load(id: Int) {
        Task.detached { [weak self] in
            let item = AppDatabase.shared.scpById(id)
            await MainActor.run { self?.scpItem = item }
        }
    }

    func toggleFav() {
        guard let item = scpItem else { return }
        DownloadManager.shared.addTaskFav(item, position: 0)
        scheduleReload(id: item.id ?? 0)
    }

    func toggleBookmark() {
        guard let item = scpItem else { return }
        DownloadManager.shared.addTaskBookmark(item, position: 0)
        scheduleReload(id: item.id ?? 0)
    }

    func toggleSave() {
        guard let item = scpItem else { return }
        DownloadManager.shared.addTaskSave(item, position: 0)
        scheduleReload(id: item.id ?? 0)
    }

    private func scheduleReload(id: Int) {
        Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            load(id: id)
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
