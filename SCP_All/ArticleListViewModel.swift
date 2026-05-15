import Foundation
internal import Combine

@MainActor
final class ArticleListViewModel: ObservableObject {
    @Published var items: [ScpItem] = []
    @Published var isLoading = true
    @Published var highlightedId: Int? = nil

    private let db = AppDatabase.shared
    let category: String

    init(category: String) {
        self.category = category
    }

    func load() {
        isLoading = true
        Task.detached { [weak self] in
            guard let self else { return }
            let list = self.db.loadAllByCat(self.category)
            await MainActor.run {
                self.items = list
                self.isLoading = false
                // Highlight last-read if in same category
                let lastId  = AppSettings.lastReadScpId
                let lastCat = AppSettings.lastReadScpCat
                if lastCat == self.category && lastId > 0 {
                    self.highlightedId = lastId
                }
            }
        }
    }

    func scrollToLastRead() {
        // scrolling is handled by SwiftUI via .id on list items
        // the highlight is set in load(), consumer can use this to scroll
    }

    func handleAction(item: ScpItem, position: Int, flag: DownloadFlag) {
        switch flag {
        case .fav:      DownloadManager.shared.addTaskFav(item, position: position)
        case .save:     DownloadManager.shared.addTaskSave(item, position: position)
        case .bookmark: DownloadManager.shared.addTaskBookmark(item, position: position)
        }
        // Refresh icons after download completes
        DownloadManager.shared.downloadDone = { [weak self] scpId, _ in
            Task { @MainActor in
                guard let self else { return }
                if let idx = self.items.firstIndex(where: { $0.id == scpId }) {
                    let updated = self.db.scpById(scpId)
                    if let updated { self.items[idx] = updated }
                }
            }
        }
    }

    // Убирает префикс вида "01 - " или "01 — " из названия статьи
    static func trimName(_ name: String) -> String {
        var idx = name.firstIndex(of: "-") ?? name.endIndex
        if idx == name.endIndex || name.distance(from: name.startIndex, to: idx) > 4 || name.count < 3 {
            if let emIdx = name.range(of: "—")?.lowerBound,
               name.distance(from: name.startIndex, to: emIdx) <= 4 {
                idx = emIdx
            } else {
                return name
            }
        }
        let afterDash = name.index(idx, offsetBy: 2, limitedBy: name.endIndex) ?? name.endIndex
        return String(name[afterDash...])
    }
}
