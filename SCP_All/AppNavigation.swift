import SwiftUI

// MARK: - Destinations

enum AppDestination: Hashable {
    case articleList(cat: String)
    case articleReader(scpId: Int)
    case webArticle(url: String)
    case favorites
    case saved
    case bookmarks
    case search
    case gallery
    case galleryDetail(scpId: Int, startIndex: Int)
    case settings
    case about
    case agentStatus
    case languageChoice
}

// MARK: - AppRouter

@MainActor
final class AppRouter: ObservableObject {
    @Published var path = NavigationPath()

    func push(_ destination: AppDestination) {
        path.append(destination)
    }

    func popToRoot() {
        path = NavigationPath()
    }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }
}
