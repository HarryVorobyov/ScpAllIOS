import SwiftUI
internal import Combine

enum UserListMode { case favorites, saved, bookmarks }

// MARK: - UserListView

struct UserListView: View {
    let mode: UserListMode
    @StateObject private var vm: UserListViewModel
    @State private var searchText = ""

    init(mode: UserListMode) {
        self.mode = mode
        _vm = StateObject(wrappedValue: UserListViewModel(mode: mode))
    }

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()

            if vm.items.isEmpty && !vm.isLoading {
                emptyState
            } else if vm.isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.4)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(vm.items.enumerated()), id: \.element.id) { idx, item in
                            NavigationLink(value: AppDestination.articleReader(scpId: item.id ?? 0)) {
                                UserListCard(item: item) { flag in
                                    vm.handleAction(item: item, position: idx, flag: flag)
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)
                            .onAppear {
                                if idx == vm.items.count - 10 { vm.loadNextPage() }
                            }
                        }
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .searchable(text: $searchText, prompt: "Search")
        .onChange(of: searchText) { _ in vm.search(searchText) }
        .onAppear { vm.reload() }
    }

    private var emptyState: some View {
        Text(mode.emptyMessage)
            .font(.system(size: 16))
            .foregroundColor(Color(hex: "#8B95A5"))
            .multilineTextAlignment(.center)
            .padding()
    }
}

// MARK: - ViewModel

@MainActor
final class UserListViewModel: ObservableObject {
    @Published var items: [ScpItem] = []
    @Published var isLoading = false

    private let mode: UserListMode
    private let db = AppDatabase.shared
    private var currentOffset = 0
    private var searchQuery = ""
    private var isSearching = false
    private let pageSize = 100

    init(mode: UserListMode) { self.mode = mode }

    func reload() {
        items = []
        currentOffset = 0
        isSearching = false
        searchQuery = ""
        loadNextPage()
    }

    func search(_ q: String) {
        searchQuery = q
        isSearching = !q.isEmpty
        items = []
        currentOffset = 0
        loadNextPage()
    }

    func loadNextPage() {
        isLoading = true
        let searching = isSearching
        let query = searchQuery
        let offset = currentOffset
        let db = self.db
        let mode = self.mode
        Task.detached {
            let page: [ScpItem]
            if searching && !query.isEmpty {
                page = db.searchUserList(mode: mode, q: query, offset: offset)
            } else {
                page = db.loadUserList(mode: mode, offset: offset)
            }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.items.append(contentsOf: page)
                self.currentOffset += page.count
                self.isLoading = false
            }
        }
    }

    func handleAction(item: ScpItem, position: Int, flag: DownloadFlag) {
        switch flag {
        case .fav:      DownloadManager.shared.addTaskFav(item, position: position)
        case .save:     DownloadManager.shared.addTaskSave(item, position: position)
        case .bookmark: DownloadManager.shared.addTaskBookmark(item, position: position)
        }
        DownloadManager.shared.downloadDone = { [weak self] _, _ in
            Task { @MainActor in self?.reload() }
        }
    }
}

// MARK: - AppDatabase extension for user lists

extension AppDatabase {
    func loadUserList(mode: UserListMode, offset: Int, limit: Int = 100) -> [ScpItem] {
        switch mode {
        case .favorites:  return loadFavPaged(offset: offset, limit: limit)
        case .saved:       return loadSavePaged(offset: offset, limit: limit)
        case .bookmarks:   return loadBookmarkPaged(offset: offset, limit: limit)
        }
    }

    func searchUserList(mode: UserListMode, q: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        switch mode {
        case .favorites:  return searchFavPaged(q, offset: offset, limit: limit)
        case .saved:       return searchSavePaged(q, offset: offset, limit: limit)
        case .bookmarks:   return searchBookmarkPaged(q, offset: offset, limit: limit)
        }
    }
}

// MARK: - UserListMode helpers

extension UserListMode {
    var title: String {
        switch self { case .favorites: return "Favorites"; case .saved: return "Saved"; case .bookmarks: return "Bookmarks" }
    }
    var emptyMessage: String {
        switch self {
        case .favorites: return "No favorites yet.\nTap ♥ on any article."
        case .saved:     return "No saved articles.\nTap ↓ to save for offline."
        case .bookmarks: return "No bookmarks yet.\nTap 🔖 on any article."
        }
    }
}

// MARK: - UserListCard

private struct UserListCard: View {
    let item: ScpItem
    let onAction: (DownloadFlag) -> Void
    @State private var showMenu = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.abbr ?? "")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color(hex: "#E8EAED"))
                    .lineLimit(1)
                if let name = item.name, !name.isEmpty {
                    Text(ArticleListViewModel.trimName(name))
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "#8B95A5"))
                        .lineLimit(2)
                }
            }
            .padding(.vertical, 12)
            .padding(.leading, 14)

            Spacer()

            VStack(spacing: 6) {
                Button {
                    onAction(.fav)
                } label: {
                    heartIcon(filled: item.fav == 1)
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "#8B95A5"))
                }
                Button {
                    onAction(.bookmark)
                } label: {
                    Image(systemName: item.bookmark == 1 ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "#8B95A5"))
                }
                Button {
                    onAction(.save)
                } label: {
                    Image(systemName: item.save == 1 ? "trash" : "arrow.down.circle")
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "#8B95A5"))
                }
            }
            .padding(.top, 12)
            .padding(.trailing, 14)
        }
        .background(Color(hex: "#0F141C"))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
        .cornerRadius(12)
        .opacity(item.eye == 1 ? 0.75 : 1.0)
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
