import SwiftUI
import WebKit

// MARK: - SettingsView

struct SettingsView: View {
    @State private var isDark = AppSettings.isDarkTheme
    @State private var fontSize = AppSettings.fontSize
    @State private var zoomPercent = AppSettings.readerZoomPercent

    private let zoomSteps = Array(stride(from: 60, through: 250, by: 10))  // 20 steps

    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    themeSection
                    fontSection
                    previewSection
                }
                .padding(16)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .preferredColorScheme(.dark)
    }

    // MARK: - Theme

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Appearance")
            HStack {
                Text("Night theme")
                    .font(.system(size: 15))
                    .foregroundColor(Color(hex: "#E8EAED"))
                Spacer()
                Toggle("", isOn: $isDark)
                    .tint(Color(hex: "#8AB4FF"))
                    .onChange(of: isDark) { val in
                        AppSettings.isDarkTheme = val
                        ContentProvider.shared.invalidateCssCache()
                    }
            }
            .padding(14)
            .background(Color(hex: "#0F141C"))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
            .cornerRadius(12)
        }
    }

    // MARK: - Font size

    private var fontSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Font size")
            VStack(spacing: 12) {
                HStack {
                    Text("Base font")
                        .font(.system(size: 15))
                        .foregroundColor(Color(hex: "#E8EAED"))
                    Spacer()
                    Stepper("\(fontSize)px", value: $fontSize, in: 10...32, step: 1)
                        .foregroundColor(Color(hex: "#E8EAED"))
                        .onChange(of: fontSize) { AppSettings.fontSize = $0 }
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Zoom: \(zoomPercent)%")
                            .font(.system(size: 14))
                            .foregroundColor(Color(hex: "#8B95A5"))
                        Spacer()
                    }
                    .padding(.horizontal, 14)

                    let idx = Binding<Double>(
                        get: { Double(zoomSteps.firstIndex(of: zoomPercent) ?? 4) },
                        set: { i in
                            let step = zoomSteps[Int(i.rounded())]
                            zoomPercent = step
                            AppSettings.readerZoomPercent = step
                        }
                    )
                    Slider(value: idx, in: 0...Double(zoomSteps.count - 1), step: 1)
                        .tint(Color(hex: "#8AB4FF"))
                        .padding(.horizontal, 14)
                        .padding(.bottom, 14)
                }
            }
            .background(Color(hex: "#0F141C"))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
            .cornerRadius(12)
        }
    }

    // MARK: - Preview WebView

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Preview")
            PreviewWebView(fontSize: fontSize, isDark: isDark, zoomPercent: zoomPercent)
                .frame(height: 120)
                .background(Color(hex: "#0F141C"))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
                .cornerRadius(12)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Color(hex: "#5C6B7A"))
            .padding(.bottom, 6)
    }
}

// MARK: - Preview WebView

private struct PreviewWebView: UIViewRepresentable {
    let fontSize: Int
    let isDark: Bool
    let zoomPercent: Int

    func makeUIView(context: Context) -> WKWebView {
        let wv = WKWebView()
        wv.isOpaque = false
        wv.backgroundColor = .clear
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        let bg    = isDark ? "#323232" : "#ffffff"
        let text  = isDark ? "#A9B7C6" : "#000000"
        let html = """
        <html><head>
        <meta name='viewport' content='width=device-width'>
        <style>
        body{background:\(bg);color:\(text);font-size:\(fontSize)px;
             display:flex;align-items:center;justify-content:center;height:100vh;margin:0;}
        </style></head><body>
        <div style='text-align:center'>SCP Reader Preview 123<br>
        <small>Zoom: \(zoomPercent)%</small></div>
        </body></html>
        """
        wv.loadHTMLString(html, baseURL: nil)
        wv.evaluateJavaScript(
            "document.documentElement.style.webkitTextSizeAdjust='\(zoomPercent)%';") { _, _ in }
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
