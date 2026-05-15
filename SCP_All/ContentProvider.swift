import Foundation

// MARK: - ContentProvider

final class ContentProvider {
    static let shared = ContentProvider()
    private var cachedCss: String? = nil

    private init() {}

    // Loads HTML for item, applies styling. Returns (html, baseURL).
    func getContent(_ item: ScpItem) async -> (String, URL?) {
        let baseURL = URL(string: htmlBaseUrl())
        var html: String

        if item.save == 1 {
            let path = getHtmlFolder() + (item.file ?? "")
            if let local = try? String(contentsOfFile: path, encoding: .utf8), !local.isEmpty {
                html = addStyle(local)
                // update on disk with fresh styling
                try? html.write(toFile: path, atomically: true, encoding: .utf8)
                return (html, baseURL)
            }
        }

        // Online fetch
        let remote = Repository.shared.remote
        let raw = await remote.fetchHtmlText(item.file ?? "")
        html = raw.isEmpty ? "<p>No content.</p>" : addStyle(raw)
        return (html, baseURL)
    }

    // MARK: - addStyle

    func addStyle(_ html: String) -> String {
        let isDark = AppSettings.isDarkTheme
        var result = html

        // 1. data-theme on <html>
        if isDark {
            result = result.replacingOccurrences(
                of: #"\s+data-theme\s*=\s*"[^"]*""#, with: "", options: .regularExpression)
        } else {
            if result.range(of: #"data-theme\s*="#, options: .regularExpression) != nil {
                result = result.replacingOccurrences(
                    of: #"data-theme\s*=\s*"[^"]*""#,
                    with: "data-theme=\"light\"", options: .regularExpression)
            } else {
                result = result.replacingOccurrences(of: "<html", with: "<html data-theme=\"light\"")
            }
        }

        // 2. meta color-scheme — remove old, inject before </head>
        result = result.replacingOccurrences(
            of: #"<meta\s[^>]*name\s*=\s*"color-scheme"[^>]*>"#,
            with: "", options: .regularExpression)
        let colorScheme = isDark ? "dark" : "light"
        let metaTag = "<meta name=\"color-scheme\" content=\"\(colorScheme)\">"
        result = replaceBeforeClosingHead(result, insert: metaTag)

        // 3. reader-base.css — remove old, inject fresh
        result = result.replacingOccurrences(
            of: #"<style[^>]*data-app-reader-css[^>]*>[\s\S]*?</style>"#,
            with: "", options: .regularExpression)
        let css = loadCss()
        if !css.isEmpty {
            let cssTag = "<style type=\"text/css\" data-app-reader-css=\"1\">\(css)</style>"
            result = replaceBeforeClosingHead(result, insert: cssTag)
        }

        // 4. appThemeStyleTag
        let themeCSS = buildAppThemeCSS()
        let themeTag = "<style type=\"text/css\" data-value=\"typeAppScpTheme\">\(themeCSS)</style>"
        result = replaceBeforeClosingHead(result, insert: themeTag)

        return result
    }

    // MARK: - Theme CSS

    private func buildAppThemeCSS() -> String {
        let isDark = AppSettings.isDarkTheme
        let fontSize = AppSettings.fontSize
        let bg    = isDark ? "#323232" : "#ffffff"
        let text  = isDark ? "#A9B7C6" : "#000000"
        let link  = isDark ? "#8AB4FF" : "#1A0DAB"

        var css = """
        .reader-header, .reader-title, .reader-rating { display:none !important; }
        .reader-body { margin-top:0 !important; }
        html, body, #main-content, #page-content { font-size: \(fontSize)px !important; }
        blockquote, .scp-image-caption, table, th, td { font-size: \(fontSize)px !important; }
        body { background: \(bg) !important; color: \(text) !important; }
        a { color: \(link) !important; }
        """
        if isDark {
            css += """
            :root { color-scheme: dark; }
            blockquote, table, td { background-color: rgba(255,255,255,0.04) !important; }
            """
        }
        return css
    }

    // MARK: - CSS loading

    private func loadCss() -> String {
        if let cached = cachedCss { return cached }

        // Try disk CSS files downloaded by Repository
        let folder = getCssFolder()
        if let files = try? FileManager.default.contentsOfDirectory(atPath: folder) {
            let cssFiles = files.filter { $0.hasSuffix(".css") }.sorted()
            let combined = cssFiles.compactMap { try? String(contentsOfFile: folder + $0) }.joined(separator: "\n")
            if !combined.isEmpty { cachedCss = combined; return combined }
        }

        // Fall back to bundle reader-base.css
        if let url = Bundle.main.url(forResource: "reader/reader-base", withExtension: "css"),
           let text = try? String(contentsOf: url) {
            cachedCss = text
            return text
        }
        return ""
    }

    func invalidateCssCache() { cachedCss = nil }

    // MARK: - Helpers

    private func replaceBeforeClosingHead(_ html: String, insert: String) -> String {
        if html.contains("</head>") {
            return html.replacingOccurrences(of: "</head>", with: "\(insert)</head>")
        }
        return html + insert
    }
}

// MARK: - Theme JS injection strings

enum ReaderThemeJS {
    static let night = """
    (function(){
      var d=document.documentElement;
      d.removeAttribute('data-theme');
      d.style.colorScheme='dark';
      var b=document.body;
      if(b){b.style.backgroundColor='';b.style.color='';}
      return 'ok-dark';
    })();
    """

    static let light = """
    (function(){
      var d=document.documentElement;
      d.setAttribute('data-theme','light');
      d.style.colorScheme='light';
      var b=document.body;
      if(b){b.style.backgroundColor='';b.style.color='';}
      return 'ok-light';
    })();
    """

    static var current: String { AppSettings.isDarkTheme ? night : light }
}
