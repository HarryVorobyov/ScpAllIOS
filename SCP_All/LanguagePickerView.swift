import SwiftUI

struct LanguageModel: Identifiable {
    let id: String
    let code: String
    let title: String
    let subtitle: String
    let iconName: String
    let baseUrl: String
}

private let languages: [LanguageModel] = [
    LanguageModel(id: "En", code: "En", title: "SCP Foundation",    subtitle: "English",    iconName: "icon_en", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Ru", code: "Ru", title: "Фонд SCP",          subtitle: "Russian",    iconName: "icon_ru", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Ko", code: "Ko", title: "SCP 재단",           subtitle: "Korean",     iconName: "icon_ko", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Zh", code: "Zh", title: "SCP基金会",          subtitle: "Chinese",    iconName: "icon_cn", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Fr", code: "Fr", title: "Fondation SCP",     subtitle: "French",     iconName: "icon_fr", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Pl", code: "Pl", title: "Fundacja SCP",      subtitle: "Polish",     iconName: "icon_pl", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Es", code: "Es", title: "La Fundación SCP",  subtitle: "Spanish",    iconName: "icon_es", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Th", code: "Th", title: "สถาบัน SCP",        subtitle: "Thai",       iconName: "icon_th", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Ja", code: "Ja", title: "SCP財団",            subtitle: "Japanese",   iconName: "icon_jp", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "De", code: "De", title: "SCP auf Deutsch",   subtitle: "German",     iconName: "icon_de", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "It", code: "It", title: "Fondazione SCP",    subtitle: "Italian",    iconName: "icon_it", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Pt", code: "Pt", title: "Fundação SCP",      subtitle: "Portuguese", iconName: "icon_pt", baseUrl: "https://scp-world.space/"),
    LanguageModel(id: "Cs", code: "Cs", title: "SCP Nadace",        subtitle: "Czech",      iconName: "icon_cs", baseUrl: "https://scp-world.space/"),
]

struct LanguagePickerView: View {
    @State private var selectedId: String = "En"
    @State private var isLoading: Bool = false
    @State private var downloadTask: Task<Void, Never>? = nil

    // Вызывается когда каталог скачан и БД заполнена
    var onReady: (() -> Void)?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(red: 0.1, green: 0.1, blue: 0.1)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Toolbar
                HStack {
                    Text("Language")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color(red: 0.15, green: 0.15, blue: 0.15))

                // Language list
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(languages) { lang in
                            LanguageRow(lang: lang, isSelected: selectedId == lang.id)
                                .onTapGesture {
                                    if !isLoading { selectedId = lang.id }
                                }
                        }
                    }
                }

                // Select button
                Button {
                    guard !isLoading else { return }
                    startDownload()
                } label: {
                    Text("Select language")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(red: 0.18, green: 0.18, blue: 0.55))
                }
            }

            // Loading overlay
            if isLoading {
                Color.black.opacity(0.64)
                    .ignoresSafeArea()
                VStack(spacing: 16) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(1.4)
                    Text("Loading catalog…")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Logic

    private func startDownload() {
        guard let lang = languages.first(where: { $0.id == selectedId }) else { return }

        AppSettings.language    = lang.code
        AppSettings.baseUrl     = lang.baseUrl
        AppSettings.isFirstOpen = 1

        initFolders()
        isLoading = true

        downloadTask = Task {
            await Repository.shared.first()
            await MainActor.run {
                isLoading = false
                onReady?()
            }
        }
    }
}

// MARK: - LanguageRow

private struct LanguageRow: View {
    let lang: LanguageModel
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Image(lang.iconName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 70, height: 70)
                    .clipped()

                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.title)
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                    Text(lang.subtitle)
                        .font(.system(size: 14))
                        .foregroundColor(Color(white: 0.7))
                }
                .padding(.horizontal, 8)

                Spacer()

                if isSelected {
                    Image(systemName: "play.fill")
                        .foregroundColor(.white)
                        .frame(width: 70, height: 70)
                }
            }
            .frame(height: 70)
            .background(isSelected ? Color(white: 0.18) : Color.clear)

            Divider()
                .background(Color(white: 0.3))
        }
    }
}

#Preview {
    LanguagePickerView()
}
