import SwiftUI
internal import Combine

// MARK: - SearchView

struct SearchView: View {
    @StateObject private var vm = SearchViewModel()
    @State private var searchText = ""
    @State private var hideRead = false
    @State private var selectedClasses: Set<String> = []
    @State private var sortByRating = false

    private let objectClasses = ["Safe", "Euclid", "Keter", "Thaumiel", "Neutralized", "Explained", "Unknown"]

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            VStack(spacing: 0) {
                filterRow
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                if vm.results.isEmpty && !vm.isLoading {
                    Spacer()
                    Text(searchText.isEmpty ? "Type to search" : "No results")
                        .foregroundColor(Color(hex: "#8B95A5"))
                    Spacer()
                } else if vm.isLoading {
                    Spacer()
                    ProgressView().tint(.white)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(filteredResults, id: \.id) { item in
                                NavigationLink(value: AppDestination.articleReader(scpId: item.id ?? 0)) {
                                    SearchCard(item: item)
                                        .padding(.horizontal, 16)
                                        .padding(.bottom, 10)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.top, 6)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .searchable(text: $searchText, prompt: "SCP number or name…")
        .onChange(of: searchText) { _ in vm.search(searchText) }
        .onAppear { vm.loadAll() }
    }

    // MARK: - Filter row

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(label: "Hide read", isOn: $hideRead)
                FilterChip(label: "By rating", isOn: $sortByRating)
                Divider().frame(height: 24)
                ForEach(objectClasses, id: \.self) { cls in
                    let isOn = Binding(
                        get: { selectedClasses.contains(cls) },
                        set: { on in
                            if on { selectedClasses.insert(cls) }
                            else { selectedClasses.remove(cls) }
                        }
                    )
                    FilterChip(label: cls, isOn: isOn)
                }
            }
        }
    }

    // MARK: - Filtered results

    private var filteredResults: [ScpItem] {
        var list = vm.results
        if hideRead { list = list.filter { $0.eye == 0 } }
        if !selectedClasses.isEmpty {
            list = list.filter { item in
                let normalized = normalizeObjectClass(item.objectClass)
                return selectedClasses.contains { cls in
                    normalized.contains(cls.lowercased())
                }
            }
        }
        if sortByRating { list.sort { $0.objectRating > $1.objectRating } }
        return list
    }
}

// MARK: - ViewModel

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var results: [ScpItem] = []
    @Published var isLoading = false

    private let db = AppDatabase.shared
    private var allItems: [ScpItem] = []

    func loadAll() {
        isLoading = true
        Task.detached { [weak self] in
            guard let self else { return }
            let all = self.db.getAllScp()
            await MainActor.run {
                self.allItems = all
                self.isLoading = false
            }
        }
    }

    func search(_ q: String) {
        guard !q.isEmpty else { results = allItems; return }
        let lower = q.lowercased()
        results = allItems.filter {
            ($0.abbr?.lowercased().contains(lower) ?? false) ||
            ($0.name?.lowercased().contains(lower) ?? false)
        }
    }
}

// MARK: - Helpers

private func normalizeObjectClass(_ value: String) -> String {
    var v = value.lowercased().trimmingCharacters(in: .whitespaces)
    if v.isEmpty { return "unknown" }
    v = v.replacingOccurrences(of: "object class", with: "")
         .replacingOccurrences(of: "класс объекта", with: "")
         .replacingOccurrences(of: ":", with: " ")
         .replacingOccurrences(of: "-", with: " ")
    return v.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
}

// MARK: - SearchCard

private struct SearchCard: View {
    let item: ScpItem
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.abbr ?? "")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color(hex: "#E8EAED"))
                    .lineLimit(1)
                if let name = item.name, !name.isEmpty {
                    Text(name)
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "#8B95A5"))
                        .lineLimit(2)
                }
            }
            Spacer()
            if item.eye == 1 {
                Image(systemName: "eye")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#8B95A5"))
                    .opacity(0.7)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(hex: "#0F141C"))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
        .cornerRadius(12)
    }
}

// MARK: - FilterChip

private struct FilterChip: View {
    let label: String
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(isOn ? Color(hex: "#080A10") : Color(hex: "#8B95A5"))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isOn ? Color(hex: "#8AB4FF") : Color(hex: "#0F141C"))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
                .cornerRadius(8)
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
