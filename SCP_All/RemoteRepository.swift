import Foundation

// MARK: - URL helpers (зависят от AppSettings, нельзя кешировать при старте)

func normalizedBaseUrl() -> String {
    var b = AppSettings.baseUrl.trimmingCharacters(in: .whitespaces)
    if b.isEmpty { b = "https://scp-world.space/" }
    if !b.hasSuffix("/") { b += "/" }
    return b
}

func contentBase() -> String  { normalizedBaseUrl() + "data/" }
func langBase()    -> String  { contentBase() + AppSettings.language + "/" }
func catalogUrl()  -> String  { langBase() + "json/catalog.json" }
func filesJsonUrl()-> String  { langBase() + "json/files.json" }
func freeJsonUrl() -> String  { langBase() + "json/\(AppSettings.language)_free.json" }
func cssBaseUrl()  -> String  { normalizedBaseUrl() + "data/styles/" }
func jsBaseUrl()   -> String  { normalizedBaseUrl() + "data/scripts/" }
func imgBaseUrl()  -> String  { normalizedBaseUrl() + "data/images/files/" }
func htmlBaseUrl() -> String  { langBase() + "html/" }

// MARK: - RemoteRepository

final class RemoteRepository {

    // MARK: Catalog

    func fetchCatalog() async -> [ScpItem] {
        do {
            let text = try await fetchText(url: catalogUrl())
            let items = parseCatalog(text)
            if !items.isEmpty { return items }
        } catch {
            print("RemoteRepository catalog error: \(error)")
        }
        // Bootstrap fallback
        if let text = bootstrapText(path: "json/catalog.json") {
            let items = parseCatalog(text)
            print("RemoteRepository: using bootstrap catalog, count=\(items.count)")
            return items
        }
        return []
    }

    // MARK: Files (CSS / JS список)

    func fetchFilesModel() async -> FilesModel {
        do {
            let text = try await fetchText(url: filesJsonUrl())
            if let model = parseFilesModel(text), !isLegacy(model) {
                if model.css != nil || model.js != nil { return model }
            }
        } catch {
            print("RemoteRepository files.json error: \(error)")
        }
        if let text = bootstrapText(path: "json/files.json") {
            return parseFilesModel(text) ?? FilesModel()
        }
        return FilesModel()
    }

    // MARK: Text assets

    func fetchCssText(_ fileName: String) async -> String {
        let url = cssBaseUrl() + fileName
        if let text = try? await fetchText(url: url), !text.isEmpty { return text }
        return bootstrapText(path: "css/\(fileName)") ?? ""
    }

    func fetchJsText(_ fileName: String) async -> String {
        let url = jsBaseUrl() + fileName
        if let text = try? await fetchText(url: url), !text.isEmpty { return text }
        return bootstrapText(path: "js/\(fileName)") ?? ""
    }

    func fetchHtmlText(_ fileName: String) async -> String {
        (try? await fetchText(url: htmlBaseUrl() + fileName)) ?? ""
    }

    // MARK: Image

    func fetchImageData(_ fileName: String) async -> Data? {
        try? await fetchBinaryData(url: imgBaseUrl() + fileName)
    }

    // MARK: - Private

    private func parseCatalog(_ text: String) -> [ScpItem] {
        guard !text.isEmpty, let data = text.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([ScpItem].self, from: data)) ?? []
    }

    private func parseFilesModel(_ text: String) -> FilesModel? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(FilesModel.self, from: data)
    }

    private func isLegacy(_ model: FilesModel) -> Bool {
        let css = Set((model.css ?? []).map { $0.lowercased() })
        let js  = Set((model.js  ?? []).map { $0.lowercased() })
        return css.contains("style.css") || css.contains("1.css") ||
               js.contains("init.combined.js") || js.contains("wikidot.combined.js")
    }

    // Ищет файл в bootstrap/{Lang}/path, фолбэк — bootstrap/En/path
    private func bootstrapText(path: String) -> String? {
        let lang = AppSettings.language
        let normalized = lang.prefix(1).uppercased() + lang.dropFirst().lowercased()
        for l in [normalized, "En"] {
            if let url = Bundle.main.url(forResource: "bootstrap/\(l)/\(path)", withExtension: nil),
               let text = try? String(contentsOf: url) { return text }
        }
        return nil
    }
}
