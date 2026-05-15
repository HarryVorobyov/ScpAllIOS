import Foundation
internal import Combine

struct GalleryEntry: Identifiable {
    let id = UUID()
    let imageUrl: URL
    let scpId: Int?
    let abbr: String?
}

@MainActor
final class CategoriesViewModel: ObservableObject {
    @Published var series: [String] = []
    @Published var favCount: Int = 0
    @Published var saveCount: Int = 0
    @Published var bookmarkCount: Int = 0
    @Published var continueAbbr: String = ""
    @Published var galleryItems: [GalleryEntry] = []

    private let db = AppDatabase.shared

    func load() {
        loadSeries()
        loadCounters()
        loadContinue()
        loadGallery()
    }

    // MARK: - Series

    private func loadSeries() {
        Task.detached { [weak self] in
            guard let self else { return }
            let cats = await self.db.loadCategories()
            let sorted = await sortHomeSeries(cats)
            await MainActor.run { self.series = sorted }
        }
    }

    // MARK: - Counters

    private func loadCounters() {
        Task.detached { [weak self] in
            guard let self else { return }
            let fav  = await self.db.countFav()
            let save = await self.db.countSaved()
            let book = await self.db.countBookmarks()
            await MainActor.run {
                self.favCount      = fav
                self.saveCount     = save
                self.bookmarkCount = book
            }
        }
    }

    // MARK: - Continue reading

    private func loadContinue() {
        let id = AppSettings.lastReadScpId
        guard id > 0 else { return }
        Task.detached { [weak self] in
            guard let self else { return }
            let abbr = await self.db.scpById(id)?.abbr?.trimmingCharacters(in: .whitespaces) ?? ""
            await MainActor.run { self.continueAbbr = abbr }
        }
    }

    // MARK: - Gallery

    private func loadGallery() {
        Task.detached { [weak self] in
            guard let self else { return }
            let seeds = await self.db.randomGallerySeed(limit: 40)
            var seen = Set<String>()
            var entries: [GalleryEntry] = []
            for item in seeds.shuffled() {
                guard let img = await item.images.randomElement(), !img.isEmpty else { continue }
                guard !seen.contains(img) else { continue }
                seen.insert(img)
                let urlStr = await imgBaseUrl() + img
                guard let url = URL(string: urlStr) else { continue }
                await entries.append(GalleryEntry(imageUrl: url, scpId: item.id, abbr: item.abbr))
                if entries.count >= 25 { break }
            }
            await MainActor.run { self.galleryItems = entries }
        }
    }
}

// MARK: - Series sorting & helpers

private func sortHomeSeries(_ items: [String]) -> [String] {
    let known   = items.filter { seriesToOrderNumber($0) != nil }
    let unknown = items.filter { seriesToOrderNumber($0) == nil }
    let minusOne = known.filter { seriesToOrderNumber($0) == -1 }
    let rest = known.filter { seriesToOrderNumber($0) != -1 }
        .sorted { (seriesToOrderNumber($0) ?? 0) > (seriesToOrderNumber($1) ?? 0) }
    return minusOne + rest + unknown.sorted { $0.lowercased() < $1.lowercased() }
}

func seriesToOrderNumber(_ title: String) -> Int? {
    let t = title.trimmingCharacters(in: .whitespaces)
    if t.lowercased() == "series -1" || t.lowercased() == "серия -1" { return -1 }
    // Числовой: "Series 5"
    if let m = t.range(of: #"(?i)(?:series|серия)\s*([+-]?\d{1,2})\b"#, options: .regularExpression),
       let numStr = t[m].components(separatedBy: .whitespaces).last,
       let n = Int(numStr) { return n }
    // Римский: "Series IX"
    if let m = t.range(of: #"(?i)(?:series|серия)\s*([ivxlcdm]{1,8})\b"#, options: .regularExpression),
       let roman = t[m].components(separatedBy: .whitespaces).last {
        return romanToInt(roman)
    }
    return nil
}

func seriesRangeSubtitle(_ title: String) -> String? {
    let t = title.trimmingCharacters(in: .whitespaces).lowercased()
    switch t {
    case "series i":    return "001-999"
    case "series ii":   return "1000-1999"
    case "series iii":  return "2000-2999"
    case "series iv":   return "3000-3999"
    case "series v":    return "4000-4999"
    case "series vi":   return "5000-5999"
    case "series vii":  return "6000-6999"
    case "series viii": return "7000-7999"
    case "series ix":   return "8000-8999"
    case "series x":    return "9000-9999"
    case "series -1", "серия -1": return "-██-9█9"
    default: return nil
    }
}

private func romanToInt(_ roman: String) -> Int? {
    let map: [Character: Int] = ["I":1,"V":5,"X":10,"L":50,"C":100,"D":500,"M":1000]
    var sum = 0, prev = 0
    for ch in roman.uppercased().reversed() {
        guard let cur = map[ch] else { return nil }
        sum += cur < prev ? -cur : cur
        prev = cur
    }
    return sum > 0 ? sum : nil
}
