import SwiftUI
internal import Combine
import WebKit

// MARK: - ArticleReaderView

struct ArticleReaderView: View {
    let scpId: Int
    @StateObject private var vm: ArticleReaderViewModel

    init(scpId: Int) {
        self.scpId = scpId
        _vm = StateObject(wrappedValue: ArticleReaderViewModel(scpId: scpId))
    }

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            if vm.isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.4)
            } else {
                readerBody
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar { toolbarContent }
        .onAppear { vm.load() }
        .onDisappear { AudioPlayer.shared.reset() }
    }

    // MARK: - Reader body

    private var readerBody: some View {
        ZStack(alignment: .bottom) {
            ReaderWebView(vm: vm)
                .ignoresSafeArea(edges: .bottom)
            if vm.showNavBar {
                navBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: vm.showNavBar)
    }

    // MARK: - Bottom nav bar

    private var navBar: some View {
        HStack {
            if let prev = vm.prevItem {
                Button {
                    vm.navigateTo(prev)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13))
                        Text(prev.abbr ?? "")
                            .font(.system(size: 13))
                            .lineLimit(1)
                    }
                    .foregroundColor(Color(hex: "#E8EAED"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(hex: "#0F141C").opacity(0.92))
                    .cornerRadius(10)
                }
            }
            Spacer()
            if let next = vm.nextItem {
                Button {
                    vm.navigateTo(next)
                } label: {
                    HStack(spacing: 4) {
                        Text(next.abbr ?? "")
                            .font(.system(size: 13))
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13))
                    }
                    .foregroundColor(Color(hex: "#E8EAED"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(hex: "#0F141C").opacity(0.92))
                    .cornerRadius(10)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 20)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(vm.item?.abbr ?? "SCP")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Color(hex: "#E8EAED"))
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if vm.isScpArticle {
                Button { vm.toggleFav() } label: {
                    heartIcon(filled: vm.item?.fav == 1)
                        .foregroundColor(Color(hex: "#E8EAED"))
                }
                Button { vm.toggleBookmark() } label: {
                    Image(systemName: vm.item?.bookmark == 1 ? "bookmark.fill" : "bookmark")
                        .foregroundColor(Color(hex: "#E8EAED"))
                }
                Button { vm.toggleSave() } label: {
                    Image(systemName: vm.item?.save == 1 ? "trash" : "arrow.down.circle")
                        .foregroundColor(Color(hex: "#E8EAED"))
                }
                Button { vm.requestAudio() } label: {
                    if AudioPlayer.shared.isLoading {
                        ProgressView().tint(Color(hex: "#E8EAED")).scaleEffect(0.7)
                    } else {
                        Image(systemName: AudioPlayer.shared.isPlaying ? "stop.circle" : "play.circle")
                            .foregroundColor(Color(hex: "#E8EAED"))
                    }
                }
            }
        }
    }
}

// MARK: - ViewModel

@MainActor
final class ArticleReaderViewModel: ObservableObject {
    @Published var item: ScpItem? = nil
    @Published var htmlContent: String = ""
    @Published var baseURL: URL? = nil
    @Published var isLoading = true
    @Published var showNavBar = true
    @Published var prevItem: ScpItem? = nil
    @Published var nextItem: ScpItem? = nil

    var isScpArticle: Bool {
        guard let abbr = item?.abbr else { return false }
        return abbr.lowercased().contains("scp-")
    }

    private let db = AppDatabase.shared
    private var scpId: Int
    private var readMarked = false

    init(scpId: Int) { self.scpId = scpId }

    func load() {
        isLoading = true
        readMarked = false
        let id = scpId
        let db = self.db
        Task.detached {
            let item = db.scpById(id)
            let prev = db.prevScp(beforeId: id)
            let next = db.nextScp(afterId: id)
            let (html, url): (String, URL?)
            if let item {
                (html, url) = await ContentProvider.shared.getContent(item)
            } else {
                (html, url) = ("<p>Not found</p>", URL(string: htmlBaseUrl()))
            }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.item = item
                self.htmlContent = html
                self.baseURL = url
                self.prevItem = prev
                self.nextItem = next
                self.isLoading = false
                if let item {
                    AppSettings.lastReadScpId  = item.id ?? -1
                    AppSettings.lastReadScpCat = item.cat ?? ""
                }
            }
        }
    }

    func navigateTo(_ target: ScpItem) {
        guard let id = target.id else { return }
        scpId = id
        load()
    }

    func toggleFav() {
        guard let item else { return }
        DownloadManager.shared.addTaskFav(item, position: 0)
        objectWillChange.send()
    }

    func toggleBookmark() {
        guard let item else { return }
        DownloadManager.shared.addTaskBookmark(item, position: 0)
        objectWillChange.send()
    }

    func toggleSave() {
        guard let item else { return }
        DownloadManager.shared.addTaskSave(item, position: 0)
        objectWillChange.send()
    }

    func requestAudio() {
        guard let item else { return }
        if AudioPlayer.shared.isPlaying {
            AudioPlayer.shared.reset()
        } else {
            AudioPlayer.shared.requestAndPlay(
                lang: AppSettings.language,
                htmlFile: item.file ?? ""
            )
        }
    }

    func handleScrollProgress(_ progress: Double) {
        showNavBar = progress < 0.9  // hide when near bottom
        if !readMarked && progress >= 0.8 {
            readMarked = true
            item?.eye = 1
            if let id = item?.id { db.updateEye(id, 1) }
        }
    }
}

// MARK: - WKWebView wrapper

struct ReaderWebView: UIViewRepresentable {
    @ObservedObject var vm: ArticleReaderViewModel

    func makeCoordinator() -> Coordinator { Coordinator(vm: vm) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptEnabled = true
        config.allowsInlineMediaPlayback = true

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.backgroundColor = UIColor(red: 8/255, green: 10/255, blue: 16/255, alpha: 1)
        wv.isOpaque = false
        wv.scrollView.bounces = true
        wv.navigationDelegate = context.coordinator
        wv.scrollView.delegate = context.coordinator

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh), for: .valueChanged)
        wv.scrollView.refreshControl = refresh

        context.coordinator.webView = wv
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        guard !vm.htmlContent.isEmpty else { return }
        // Only reload if content actually changed
        if context.coordinator.lastLoadedContent != vm.htmlContent {
            context.coordinator.lastLoadedContent = vm.htmlContent
            wv.loadHTMLString(vm.htmlContent, baseURL: vm.baseURL)
        }
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKNavigationDelegate, UIScrollViewDelegate {
        let vm: ArticleReaderViewModel
        weak var webView: WKWebView?
        var lastLoadedContent: String = ""

        init(vm: ArticleReaderViewModel) { self.vm = vm }

        // MARK: WKNavigationDelegate

        func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { decisionHandler(.allow); return }
            let str = url.absoluteString

            // Allow all non-http(s) navigations (data:, file:, about:, etc.)
            guard url.scheme == "http" || url.scheme == "https" else {
                decisionHandler(.allow); return
            }

            let base = AppSettings.baseUrl
            // Internal URLs: our server, known SCP sites, or any URL containing "scp-"
            if str.hasPrefix(base)
                || str.lowercased().hasPrefix(base.replacingOccurrences(of: "https://", with: "http://"))
                || str.contains("scp-wiki.wikidot.com")
                || str.contains("scp-int.wikidot.com")
                || str.lowercased().contains("scp-") {
                decisionHandler(.allow); return
            }

            // External URL: only open Safari for user-initiated taps
            if action.navigationType == .linkActivated {
                decisionHandler(.cancel)
                UIApplication.shared.open(url)
            } else {
                // Non-user-initiated navigation to external URL — cancel silently
                decisionHandler(.cancel)
            }
        }

        func webView(_ wv: WKWebView, didFinish navigation: WKNavigation!) {
            wv.clearHistory()
            wv.evaluateJavaScript(ReaderThemeJS.current) { _, _ in }
            // Apply zoom via pageZoom (WKWebView native, matches Android setTextZoom)
            let zoom = AppSettings.readerZoomPercent
            if #available(iOS 14.0, *) {
                wv.pageZoom = CGFloat(zoom) / 100.0
            } else if zoom != 100 {
                wv.evaluateJavaScript(
                    "document.documentElement.style.zoom='\(zoom)%';") { _, _ in }
            }
        }

        // MARK: UIScrollViewDelegate

        func scrollViewDidScroll(_ sv: UIScrollView) {
            let content = sv.contentSize.height
            let visible = sv.frame.height
            guard content > 0, visible > 0 else { return }
            let progress = (sv.contentOffset.y + visible) / content
            Task { @MainActor in self.vm.handleScrollProgress(Double(progress)) }
        }

        @objc func handleRefresh(_ control: UIRefreshControl) {
            // Calling reload() on a loadHTMLString-loaded WebView navigates to the base URL.
            // Instead re-trigger the ViewModel load so ContentProvider re-fetches the article.
            lastLoadedContent = ""
            control.endRefreshing()
            Task { @MainActor in vm.load() }
        }
    }
}

private extension WKWebView {
    func clearHistory() { evaluateJavaScript("history.pushState(null,'','')") { _, _ in } }
}

// MARK: - Color(hex:) local helper

private extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: .init(charactersIn: "#"))
        let val = UInt64(h, radix: 16) ?? 0
        self.init(red: Double((val >> 16) & 0xFF) / 255,
                  green: Double((val >> 8)  & 0xFF) / 255,
                  blue:  Double( val        & 0xFF) / 255)
    }
}
