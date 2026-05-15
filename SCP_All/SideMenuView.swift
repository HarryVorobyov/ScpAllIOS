import SwiftUI

// MARK: - SideMenuView  (Android DrawerLayout equivalent)

struct SideMenuView: View {
    @Binding var isShowing: Bool
    @EnvironmentObject var router: AppRouter

    var body: some View {
        drawerPanel
    }

    // MARK: - Drawer panel

    private var drawerPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            drawerHeader
            Divider().background(Color(hex: "#1E2A3A"))

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    menuItem(icon: "globe", label: "Language / Язык") {
                        navigate(to: .languageChoice)
                    }
                    menuDivider
                    menuItem(icon: "magnifyingglass", label: "Search") {
                        navigate(to: .search)
                    }
                    menuItem(icon: "photo.stack", label: "Gallery") {
                        navigate(to: .gallery)
                    }
                    menuDivider
                    menuItem(icon: "heart", label: "Favorites") {
                        navigate(to: .favorites)
                    }
                    menuItem(icon: "arrow.down.circle", label: "Saved") {
                        navigate(to: .saved)
                    }
                    menuItem(icon: "bookmark", label: "Bookmarks") {
                        navigate(to: .bookmarks)
                    }
                    menuDivider
                    menuItem(icon: "gear", label: "Settings") {
                        navigate(to: .settings)
                    }
                    menuItem(icon: "info.circle", label: "About") {
                        navigate(to: .about)
                    }
                    menuDivider
                    menuItem(icon: "envelope", label: "Send Feedback") {
                        sendFeedbackEmail()
                    }
                    menuItem(icon: "square.and.arrow.up", label: "Share App") {
                        shareApp()
                    }
                }
            }

            Spacer()
        }
        .background(Color(hex: "#0D1117"))
        .ignoresSafeArea(edges: .vertical)
    }

    // MARK: - Header

    private var drawerHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "hazardsign")
                .font(.system(size: 36))
                .foregroundColor(Color(hex: "#8AB4FF"))
                .padding(.bottom, 4)
            Text("SCP Reader")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(Color(hex: "#E8EAED"))
            Text("Foundation Database")
                .font(.system(size: 12))
                .foregroundColor(Color(hex: "#5C6B7A"))
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .padding(.bottom, 16)
    }

    // MARK: - Menu item

    private func menuItem(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(Color(hex: "#8B95A5"))
                    .frame(width: 24)
                Text(label)
                    .font(.system(size: 15))
                    .foregroundColor(Color(hex: "#E8EAED"))
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(Color.clear)
    }

    private var menuDivider: some View {
        Divider()
            .background(Color(hex: "#1E2A3A"))
            .padding(.horizontal, 20)
    }

    // MARK: - Helpers

    private func navigate(to dest: AppDestination) {
        withAnimation(.easeOut(duration: 0.22)) { isShowing = false }
        // Small delay so the drawer close animation runs before pushing
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            router.push(dest)
        }
    }

    private func sendFeedbackEmail() {
        withAnimation(.easeOut(duration: 0.22)) { isShowing = false }
        if let url = URL(string: "mailto:support@scpreader.app") {
            UIApplication.shared.open(url)
        }
    }

    private func shareApp() {
        withAnimation(.easeOut(duration: 0.22)) { isShowing = false }
        let text = "SCP Reader — SCP Foundation Database"
        let av = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let vc = scene.windows.first?.rootViewController else { return }
        vc.present(av, animated: true)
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
