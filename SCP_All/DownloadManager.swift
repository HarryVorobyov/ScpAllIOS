import Foundation
internal import Combine

enum DownloadFlag { case fav, save, bookmark }

@MainActor
final class DownloadManager: ObservableObject {
    static let shared = DownloadManager()

    var downloadDone: ((_ scpId: Int, _ flag: DownloadFlag) -> Void)?

    private var favQueue:      [(ScpItem, Int)] = []
    private var saveQueue:     [(ScpItem, Int)] = []
    private var bookmarkQueue: [(ScpItem, Int)] = []
    private var currentTask: Task<Void, Never>? = nil

    private let db   = AppDatabase.shared
    private let repo = Repository.shared

    private init() {}

    func addTaskFav(_ item: ScpItem, position: Int) {
        favQueue.append((item, position))
        processNext()
    }

    func addTaskSave(_ item: ScpItem, position: Int) {
        saveQueue.append((item, position))
        processNext()
    }

    func addTaskBookmark(_ item: ScpItem, position: Int) {
        bookmarkQueue.append((item, position))
        processNext()
    }

    private func processNext() {
        guard currentTask == nil else { return }

        let (item, position, flag): (ScpItem, Int, DownloadFlag)
        if let e = favQueue.first      { favQueue.removeFirst();      (item, position, flag) = (e.0, e.1, .fav) }
        else if let e = saveQueue.first { saveQueue.removeFirst();    (item, position, flag) = (e.0, e.1, .save) }
        else if let e = bookmarkQueue.first { bookmarkQueue.removeFirst(); (item, position, flag) = (e.0, e.1, .bookmark) }
        else { return }

        guard let id = item.id else { processNext(); return }

        currentTask = Task { [weak self] in
            guard let self else { return }
            switch flag {
            case .fav:
                let newVal = item.fav == 1 ? 0 : 1
                item.fav = newVal
                self.db.updateFav(id, newVal)
            case .save:
                if item.save == 0 {
                    item.save = 1
                    await self.repo.saveScp(item)
                } else {
                    item.save = 0
                    self.db.updateSave(id, 0)
                }
            case .bookmark:
                let newVal = item.bookmark == 1 ? 0 : 1
                item.bookmark = newVal
                self.db.updateBookmark(id, newVal)
            }
            await MainActor.run {
                self.downloadDone?(id, flag)
                self.currentTask = nil
                self.processNext()
            }
        }
    }
}
