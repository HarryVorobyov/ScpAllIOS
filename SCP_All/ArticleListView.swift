import SwiftUI

struct ArticleListView: View {
    let category: String
    @StateObject private var vm: ArticleListViewModel

    init(category: String) {
        self.category = category
        _vm = StateObject(wrappedValue: ArticleListViewModel(category: category))
    }

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()

            if vm.isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.4)
            } else if vm.items.isEmpty {
                Text("No articles")
                    .foregroundColor(Color(hex: "#8B95A5"))
            } else {
                articleList
            }
        }
        .navigationTitle(category)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: AppDestination.search) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(Color(hex: "#E8EAED"))
                }
            }
        }
        .onAppear { vm.load() }
    }

    private var articleList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(vm.items.enumerated()), id: \.element.id) { idx, item in
                    // ZStack: NavigationLink on bottom, action buttons on top.
                    // Buttons on top intercept touches in their area; NavigationLink gets the rest.
                    ZStack(alignment: .topTrailing) {
                        NavigationLink(value: AppDestination.articleReader(scpId: item.id ?? 0)) {
                            ArticleCardBody(item: item)
                        }
                        .buttonStyle(.plain)

                        ArticleCardActions(item: item) { flag in
                            vm.handleAction(item: item, position: idx, flag: flag)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .id(item.id)
                    .onAppear {
                        if idx == vm.items.count - 10 { vm.loadNextPage() }
                    }
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .onAppear { vm.scrollToLastRead() }
    }
}

// MARK: - Card body (tappable, no buttons)

private struct ArticleCardBody: View {
    let item: ScpItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let firstImg = item.images.first, !firstImg.isEmpty {
                let url = URL(string: imgBaseUrl() + firstImg)
                SCPAsyncImage(url: url) {
                    Color(hex: "#0F141C")
                        .overlay(Image(systemName: "photo").foregroundColor(Color(hex: "#8B95A5")))
                }
                .frame(height: 170)
                .clipped()
                .clipShape(TopRoundedShape(radius: 12))
            }

            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.abbr ?? "")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Color(hex: "#E8EAED"))
                        .lineLimit(1)
                    if let name = item.name, !name.isEmpty {
                        Text(ArticleListViewModel.trimName(name))
                            .font(.system(size: 13))
                            .foregroundColor(Color(hex: "#8B95A5"))
                            .lineLimit(2)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 12)
                .padding(.leading, 14)
                // Reserve space on right for the three-dot menu button
                .padding(.trailing, 40)

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "#0F141C"))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
        .cornerRadius(12)
        .opacity(item.id == AppSettings.lastReadScpId ? 0.75 : 1.0)
    }
}

// MARK: - Card action buttons (three-dot context menu, Android-style)

private struct ArticleCardActions: View {
    let item: ScpItem
    let onAction: (DownloadFlag) -> Void

    var body: some View {
        Menu {
            Button { onAction(.fav) } label: {
                Label(
                    item.fav == 1 ? "Remove from favorites" : "Add to favorites",
                    systemImage: item.fav == 1 ? "heart.fill" : "heart"
                )
            }
            Button { onAction(.bookmark) } label: {
                Label(
                    item.bookmark == 1 ? "Remove bookmark" : "Add bookmark",
                    systemImage: item.bookmark == 1 ? "bookmark.fill" : "bookmark"
                )
            }
            Button { onAction(.save) } label: {
                Label(
                    item.save == 1 ? "Delete saved" : "Save offline",
                    systemImage: item.save == 1 ? "trash" : "arrow.down.circle"
                )
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Color(hex: "#8B95A5"))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .padding(.top, 8)
        .padding(.trailing, 10)
    }
}

// MARK: - Heart icon helper (uses branded asset if available)

func heartIcon(filled: Bool) -> Image {
    if filled, UIImage(named: "heart_gg") != nil {
        return Image("heart_gg")
    }
    return Image(systemName: filled ? "heart.fill" : "heart")
}

// MARK: - TopRoundedShape

private struct TopRoundedShape: Shape {
    let radius: CGFloat
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY),
                          control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius),
                          control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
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

#Preview {
    NavigationStack {
        ArticleListView(category: "Series I")
    }
}
