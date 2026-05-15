import SwiftUI

struct ContentView: View {
    @State private var showCategories = AppSettings.isFirstOpen == 1
    @StateObject private var router = AppRouter()

    var body: some View {
        if showCategories {
            NavigationStack(path: $router.path) {
                CategoriesView()
                    .navigationDestination(for: AppDestination.self) { dest in
                        destinationView(for: dest)
                    }
            }
            .environmentObject(router)
        } else {
            LanguagePickerView(onReady: { showCategories = true })
        }
    }

    @ViewBuilder
    private func destinationView(for dest: AppDestination) -> some View {
        switch dest {
        case .articleList(let cat):
            ArticleListView(category: cat)

        case .articleReader(let id):
            ArticleReaderView(scpId: id)

        case .webArticle(let url):
            WebArticleView(url: url)

        case .favorites:
            UserListView(mode: .favorites)

        case .saved:
            UserListView(mode: .saved)

        case .bookmarks:
            UserListView(mode: .bookmarks)

        case .search:
            SearchView()

        case .gallery:
            GalleryView()

        case .galleryDetail(let scpId, let startIndex):
            GalleryDetailView(scpId: scpId, startIndex: startIndex)

        case .settings:
            SettingsView()

        case .about:
            AboutView()

        case .agentStatus:
            AgentStatusView()

        case .languageChoice:
            LanguagePickerView(onReady: { router.popToRoot() })
        }
    }
}

#Preview {
    ContentView()
}
