import Foundation

enum AppSettings {
    private static let ud = UserDefaults.standard

    static var language: String {
        get { ud.string(forKey: "lenguage") ?? "EN" }
        set { ud.set(newValue, forKey: "lenguage") }
    }

    static var baseUrl: String {
        get {
            var url = ud.string(forKey: "base_url") ?? "https://scp-world.space/"
            if !url.hasPrefix("https://") {
                url = "https://" + (url.hasPrefix("http://") ? String(url.dropFirst(7)) : url)
            }
            if !url.hasSuffix("/") { url += "/" }
            return url
        }
        set { ud.set(newValue, forKey: "base_url") }
    }

    static var isFirstOpen: Int {
        get { ud.integer(forKey: "is_first_open") }
        set { ud.set(newValue, forKey: "is_first_open") }
    }

    // true = тёмная (по умолчанию — НОЧНАЯ!)
    static var isDarkTheme: Bool {
        get { ud.object(forKey: "THEME_TUPE") == nil ? true : ud.bool(forKey: "THEME_TUPE") }
        set { ud.set(newValue, forKey: "THEME_TUPE") }
    }

    static var fontSize: Int {
        get { let v = ud.integer(forKey: "TEXT_SIZE"); return v == 0 ? 16 : v }
        set { ud.set(newValue, forKey: "TEXT_SIZE") }
    }

    static var readerZoomPercent: Int {
        get { let v = ud.integer(forKey: "reader_text_zoom_pct"); return v == 0 ? 100 : v }
        set { ud.set(newValue, forKey: "reader_text_zoom_pct") }
    }

    static var lastReadScpId: Int {
        get { let v = ud.integer(forKey: "last_read_scp_id"); return v == 0 ? -1 : v }
        set { ud.set(newValue, forKey: "last_read_scp_id") }
    }

    static var lastReadScpCat: String {
        get { ud.string(forKey: "last_read_scp_cat") ?? "" }
        set { ud.set(newValue, forKey: "last_read_scp_cat") }
    }

    static var gallerySortRandom: Bool {
        get { ud.bool(forKey: "gallery_sort_random") }
        set { ud.set(newValue, forKey: "gallery_sort_random") }
    }

    static var isBuy: Bool {
        get { ud.bool(forKey: "isBuy") }
        set { ud.set(newValue, forKey: "isBuy") }
    }
}
