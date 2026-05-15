import SwiftUI

// MARK: - Цвета

private extension Color {
    static let scpBackground  = Color(hex: "#080A10")
    static let scpCard        = Color(hex: "#0F141C")
    static let scpCardStroke  = Color(hex: "#1E2A3A")
    static let scpTextPrimary = Color(hex: "#E8EAED")
    static let scpTextMuted   = Color(hex: "#8B95A5")
    static let scpChevron     = Color(hex: "#5C6B7A")
    static let scpToolbar     = Color(hex: "#0D1117")

    init(hex: String) {
        let h = hex.trimmingCharacters(in: .init(charactersIn: "#"))
        let val = UInt64(h, radix: 16) ?? 0
        self.init(red:   Double((val >> 16) & 0xFF) / 255,
                  green: Double((val >> 8)  & 0xFF) / 255,
                  blue:  Double( val        & 0xFF) / 255)
    }
}

// MARK: - CategoriesView

struct CategoriesView: View {
    @StateObject private var vm = CategoriesViewModel()
    @State private var showDrawer = false

    var body: some View {
        ZStack(alignment: .leading) {
            // Main content
            Color.scpBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    GalleryCarouselCard(items: vm.galleryItems)
                    quickAccessRow
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                    continueReadingCard
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                    agentAccessCard
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                    seriesList
                }
                .padding(.bottom, 20)
            }

            // Dim background — separate condition so it fades independently
            if showDrawer {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .zIndex(5)
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.25)) { showDrawer = false }
                    }
            }

            // Panel — separate condition so it slides independently
            if showDrawer {
                SideMenuView(isShowing: $showDrawer)
                    .frame(width: 280)
                    .zIndex(10)
                    .transition(.move(edge: .leading))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showDrawer)
        .preferredColorScheme(.dark)
        .navigationTitle("SCP")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.scpToolbar, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar { navToolbar }
        .onAppear { vm.load() }
    }

    // MARK: Toolbar buttons

    @ToolbarContentBuilder
    private var navToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                withAnimation(.easeInOut(duration: 0.22)) { showDrawer = true }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .foregroundColor(.scpTextPrimary)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: AppDestination.search) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.scpTextPrimary)
            }
        }
    }

    // MARK: Quick Access

    private var quickAccessRow: some View {
        HStack(spacing: 8) {
            NavigationLink(value: AppDestination.favorites) {
                QuickCard(icon: "heart", label: "Favorites", count: vm.favCount)
            }
            .buttonStyle(.plain)
            NavigationLink(value: AppDestination.saved) {
                QuickCard(icon: "arrow.down.circle", label: "Saved", count: vm.saveCount)
            }
            .buttonStyle(.plain)
            NavigationLink(value: AppDestination.bookmarks) {
                QuickCard(icon: "bookmark", label: "Bookmarks", count: vm.bookmarkCount)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Continue Reading

    private var continueReadingCard: some View {
        let title = vm.continueAbbr.isEmpty
            ? "Continue reading"
            : "Continue reading: \(vm.continueAbbr)"
        let cat = AppSettings.lastReadScpCat
        return NavigationLink(value: cat.isEmpty ? AppDestination.search : AppDestination.articleList(cat: cat)) {
            ActionCard(title: title)
        }
        .buttonStyle(.plain)
    }

    // MARK: Agent Access (Series -1)

    private var agentAccessCard: some View {
        NavigationLink(value: AppDestination.webArticle(url: "asset://scp_access_terminal_puzzle.html")) {
            SeriesCard(title: "Agent Access Series", subtitle: "-██-9█9")
        }
        .buttonStyle(.plain)
    }

    // MARK: Series list

    private var seriesList: some View {
        LazyVStack(spacing: 0) {
            ForEach(vm.series, id: \.self) { cat in
                NavigationLink(value: seriesDestination(cat)) {
                    SeriesCard(title: cat, subtitle: seriesRangeSubtitle(cat))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
        }
    }

    private func seriesDestination(_ cat: String) -> AppDestination {
        let t = cat.trimmingCharacters(in: .whitespaces).lowercased()
        if t == "series -1" || t == "серия -1" {
            return .webArticle(url: "asset://scp_access_terminal_puzzle.html")
        }
        return .articleList(cat: cat)
    }
}

// MARK: - Gallery Carousel

private struct GalleryCarouselCard: View {
    let items: [GalleryEntry]
    @State private var currentIndex = 0
    @State private var timer: Timer? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if items.isEmpty {
                Rectangle()
                    .fill(Color.scpCard)
                    .frame(height: 202)
                    .overlay(
                        Image(systemName: "photo.stack")
                            .font(.system(size: 40))
                            .foregroundColor(.scpTextMuted)
                    )
            } else {
                TabView(selection: $currentIndex) {
                    ForEach(Array(items.enumerated()), id: \.offset) { idx, entry in
                        NavigationLink(value: AppDestination.galleryDetail(scpId: entry.scpId ?? 0, startIndex: idx)) {
                            SCPAsyncImage(url: entry.imageUrl) { Color.scpCard }
                                .clipped()
                        }
                        .buttonStyle(.plain)
                        .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 202)

                if let abbr = items[safe: currentIndex]?.abbr {
                    Text(abbr)
                        .font(.system(size: 12))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.55))
                        .cornerRadius(8)
                        .padding(.leading, 12)
                        .padding(.bottom, 12)
                }

                VStack {
                    HStack {
                        Spacer()
                        NavigationLink(value: AppDestination.gallery) {
                            Image(systemName: "squareshape.split.3x3")
                                .font(.system(size: 14))
                                .foregroundColor(.white)
                                .padding(6)
                                .background(Color.black.opacity(0.55))
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                        .padding(.trailing, 10)
                    }
                    Spacer()
                }
            }
        }
        .frame(height: 202)
        .padding(.bottom, 10)
        .onAppear { startTimer() }
        .onDisappear { stopTimer() }
        .onChange(of: items.count) { _ in currentIndex = 0; restartTimer() }
    }

    private func startTimer() {
        guard items.count > 1 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            withAnimation { currentIndex = (currentIndex + 1) % items.count }
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }
    private func restartTimer() { stopTimer(); startTimer() }
}

// MARK: - QuickCard

private struct QuickCard: View {
    let icon: String
    let label: String
    let count: Int

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(.scpTextPrimary)
                Text(label)
                    .font(.system(size: 12))
                    .foregroundColor(.scpTextPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 72)
            .background(Color.scpCard)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.scpCardStroke, lineWidth: 1))
            .cornerRadius(12)

            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 10))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(6)
                    .padding(.top, 6)
                    .padding(.trailing, 6)
            }
        }
    }
}

// MARK: - ActionCard

private struct ActionCard: View {
    let title: String
    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .foregroundColor(.scpTextPrimary)
                .lineLimit(1)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13))
                .foregroundColor(.scpChevron)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Color.scpCard)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.scpCardStroke, lineWidth: 1))
        .cornerRadius(12)
    }
}

// MARK: - SeriesCard

private struct SeriesCard: View {
    let title: String
    let subtitle: String?

    init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.scpTextPrimary)
                if let sub = subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 13))
                        .foregroundColor(.scpTextMuted)
                }
            }
            Spacer()
            Text("›")
                .font(.system(size: 22))
                .foregroundColor(.scpChevron)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.scpCard)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.scpCardStroke, lineWidth: 1))
        .cornerRadius(12)
    }
}

// MARK: - Array safe subscript

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#Preview {
    NavigationStack {
        CategoriesView()
    }
}
