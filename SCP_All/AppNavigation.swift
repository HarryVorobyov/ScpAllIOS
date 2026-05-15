import SwiftUI
internal import Combine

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

// @MainActor isolates mutable state to the main thread.
// nonisolated objectWillChange satisfies ObservableObject's protocol requirement
// that the publisher be accessible from any concurrency context (Swift 6).
@MainActor
final class AppRouter: ObservableObject {
    nonisolated let objectWillChange = ObservableObjectPublisher()

    var path = NavigationPath() {
        willSet { objectWillChange.send() }
    }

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
