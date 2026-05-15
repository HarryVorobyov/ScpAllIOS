import Foundation

final class Repository {
    static let shared = Repository()

    let remote = RemoteRepository()
    let db     = AppDatabase.shared

    private init() {}

    // Вызывается после выбора языка: скачивает каталог + CSS/JS
    func first() async {
        await loadAndSaveCatalog()
        await loadAndSaveFiles()
    }

    func loadAndSaveCatalog() async {
        let items = await remote.fetchCatalog()
        await Task.detached {
            self.db.clearScpList()
            self.db.insertScpItems(items)
            print("Repository: catalog saved, count=\(items.count)")
        }.value
    }

    func loadAndSaveFiles() async {
        let files = await remote.fetchFilesModel()
        let cssFiles = files.css ?? []
        let jsFiles  = files.js  ?? []
        print("Repository: files.json css=\(cssFiles.count) js=\(jsFiles.count)")

        for fileName in cssFiles {
            let content = await remote.fetchCssText(fileName)
            writeFile(content: content, path: getCssFolder() + fileName)
        }
        for fileName in jsFiles {
            let content = await remote.fetchJsText(fileName)
            writeFile(content: content, path: getJsFolder() + fileName)
        }
    }

    // Скачивает HTML + все картинки статьи (для офлайн-сохранения)
    func saveScp(_ item: ScpItem) async {
        let html = await remote.fetchHtmlText(item.file ?? "")
        if !html.isEmpty {
            writeFile(content: html, path: getHtmlFolder() + (item.file ?? ""))
        }
        for imgName in item.images {
            if let data = await remote.fetchImageData(imgName) {
                let path = getImgFolder() + imgName
                try? data.write(to: URL(fileURLWithPath: path))
            }
        }
        if let id = item.id {
            db.updateSave(id, 1)
        }
    }

    // MARK: - Helpers

    private func writeFile(content: String, path: String) {
        guard !content.isEmpty else { return }
        let url = URL(fileURLWithPath: path)
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }
}
