import SwiftUI
internal import Combine
import WebKit

// MARK: - WebArticleView (FragmentWebSCP equivalent)
// Used for: free articles (external URLs) and asset:// secret puzzle

struct WebArticleView: View {
    let url: String
    @StateObject private var vm: WebArticleViewModel

    init(url: String) {
        self.url = url
        _vm = StateObject(wrappedValue: WebArticleViewModel(url: url))
    }

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            WebArticleWebView(vm: vm)
                .ignoresSafeArea(edges: .bottom)
            if vm.isLoading {
                ProgressView().tint(.white).scaleEffect(1.4)
            }
        }
        .navigationTitle(vm.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            if let item = vm.resolvedItem {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { vm.toggleFav() } label: {
                        Image(systemName: item.fav == 1 ? "heart.fill" : "heart")
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                    Button { vm.toggleBookmark() } label: {
                        Image(systemName: item.bookmark == 1 ? "bookmark.fill" : "bookmark")
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                    Button { vm.toggleSave() } label: {
                        Image(systemName: item.save == 1 ? "trash" : "arrow.down.circle")
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                }
            }
        }
        .onAppear { vm.load() }
        .onDisappear { AudioPlayer.shared.reset() }
    }
}

// MARK: - ViewModel

@MainActor
final class WebArticleViewModel: ObservableObject {
    @Published var isLoading = true
    @Published var title = "-██-9█9"
    @Published var resolvedItem: ScpItem? = nil
    @Published var htmlContent: String? = nil
    @Published var loadURL: URL? = nil

    let url: String
    private let db = AppDatabase.shared

    init(url: String) { self.url = url }

    func load() {
        isLoading = true
        if url.hasPrefix("asset://") {
            loadAsset()
        } else {
            title = "Loading…"
            loadURL = URL(string: url)
            isLoading = false
        }
    }

    private func loadAsset() {
        let name = String(url.dropFirst("asset://".count))
        let nameWithout = (name as NSString).deletingPathExtension
        if let fileURL = Bundle.main.url(forResource: nameWithout, withExtension: "html") {
            let raw = (try? String(contentsOf: fileURL)) ?? "<p>Asset not found.</p>"
            htmlContent = raw
        } else {
            htmlContent = "<p>Asset not found: \(name)</p>"
        }
        title = "-██-9█9"
        isLoading = false
    }

    func resolveItem(from pageURL: String) {
        Task.detached { [weak self] in
            guard let self else { return }
            let item = self.db.scpByUrl(pageURL)
                ?? self.db.scpByUrl(pageURL.hasSuffix("/") ? String(pageURL.dropLast()) : pageURL + "/")
                ?? self.db.scpByUrl(pageURL.replacingOccurrences(of: "http://", with: "https://"))
                ?? self.db.scpByUrl(pageURL.replacingOccurrences(of: "https://", with: "http://"))
            await MainActor.run {
                self.resolvedItem = item
                if let abbr = item?.abbr, !abbr.isEmpty { self.title = abbr }
                else if self.title == "Loading…" { self.title = "Article" }
            }
        }
    }

    func toggleFav() {
        guard let item = resolvedItem else { return }
        DownloadManager.shared.addTaskFav(item, position: 0)
        objectWillChange.send()
    }
    func toggleBookmark() {
        guard let item = resolvedItem else { return }
        DownloadManager.shared.addTaskBookmark(item, position: 0)
        objectWillChange.send()
    }
    func toggleSave() {
        guard let item = resolvedItem else { return }
        DownloadManager.shared.addTaskSave(item, position: 0)
        objectWillChange.send()
    }
}

// MARK: - WebView

private struct WebArticleWebView: UIViewRepresentable {
    @ObservedObject var vm: WebArticleViewModel

    func makeCoordinator() -> Coordinator { Coordinator(vm: vm) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptEnabled = true
        config.allowsInlineMediaPlayback = true

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.backgroundColor = UIColor(red: 8/255, green: 10/255, blue: 16/255, alpha: 1)
        wv.isOpaque = false
        wv.navigationDelegate = context.coordinator
        context.coordinator.webView = wv
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        if let html = vm.htmlContent, context.coordinator.lastURL != "asset" {
            context.coordinator.lastURL = "asset"
            wv.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
        } else if let url = vm.loadURL, context.coordinator.lastURL != url.absoluteString {
            context.coordinator.lastURL = url.absoluteString
            var req = URLRequest(url: url)
            req.setValue(BROWSER_USER_AGENT, forHTTPHeaderField: "User-Agent")
            wv.load(req)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let vm: WebArticleViewModel
        weak var webView: WKWebView?
        var lastURL: String = ""

        init(vm: WebArticleViewModel) { self.vm = vm }

        func webView(_ wv: WKWebView, didFinish navigation: WKNavigation!) {
            if let urlStr = wv.url?.absoluteString, urlStr != "about:blank" {
                vm.resolveItem(from: urlStr)
            }
            wv.evaluateJavaScript(ReaderThemeJS.current) { _, _ in }
        }

        func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard action.navigationType == .linkActivated,
                  let url = action.request.url else { decisionHandler(.allow); return }
            let str = url.absoluteString
            let base = AppSettings.baseUrl
            let allowed = str.hasPrefix(base)
                || str.contains("scp-wiki.wikidot.com")
                || str.contains("scp-int.wikidot.com")
                || url.scheme == "file"
                || url.scheme == "about"
                || str.hasPrefix("data:")
            if !allowed, url.scheme == "http" || url.scheme == "https" {
                decisionHandler(.cancel)
                UIApplication.shared.open(url)
                return
            }
            decisionHandler(.allow)
        }
    }
}

// MARK: - Color helper

private extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: .init(charactersIn: "#"))
        let val = UInt64(h, radix: 16) ?? 0
        self.init(red: Double((val >> 16) & 0xFF) / 255,
                  green: Double((val >> 8)  & 0xFF) / 255,
                  blue:  Double( val        & 0xFF) / 255)
    }
}
