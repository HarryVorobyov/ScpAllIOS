import SwiftUI

struct AboutView: View {
    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 60))
                        .foregroundColor(Color(hex: "#8AB4FF"))
                        .padding(.top, 40)

                    Text("SCP Reader")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(Color(hex: "#E8EAED"))

                    Text("SCP Foundation Database Reader\nUnofficial mobile client")
                        .font(.system(size: 15))
                        .foregroundColor(Color(hex: "#8B95A5"))
                        .multilineTextAlignment(.center)

                    Divider().background(Color(hex: "#1E2A3A"))

                    VStack(spacing: 16) {
                        AboutRow(icon: "info.circle", label: "Version", value: appVersion())
                        AboutRow(icon: "globe", label: "Source", value: "scp-wiki.wikidot.com")
                        AboutRow(icon: "shield", label: "License", value: "CC BY-SA 3.0")
                    }
                    .padding(.horizontal, 16)

                    Divider().background(Color(hex: "#1E2A3A"))

                    NavigationLink(value: AppDestination.agentStatus) {
                        HStack {
                            Image(systemName: "person.badge.key.fill")
                                .foregroundColor(Color(hex: "#8AB4FF"))
                            Text("Agent Status")
                                .font(.system(size: 15))
                                .foregroundColor(Color(hex: "#E8EAED"))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13))
                                .foregroundColor(Color(hex: "#5C6B7A"))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(Color(hex: "#0F141C"))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
                        .cornerRadius(12)
                        .padding(.horizontal, 16)
                    }

                    Button {
                        let subject = "SCP Reader Feedback"
                        let body = "Hello,\n\nFeedback:"
                        let urlStr = "mailto:harryvorobyov@gmail.com?subject=\(subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")&body=\(body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
                        if let url = URL(string: urlStr) { UIApplication.shared.open(url) }
                    } label: {
                        Label("Send Feedback", systemImage: "envelope")
                            .font(.system(size: 15))
                            .foregroundColor(Color(hex: "#8AB4FF"))
                    }
                    .padding(.top, 8)

                    Text("SCP content © SCP Foundation\nLicensed under CC BY-SA 3.0")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#5C6B7A"))
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                        .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private func appVersion() -> String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

private struct AboutRow: View {
    let icon: String
    let label: String
    let value: String
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundColor(Color(hex: "#8B95A5"))
                .frame(width: 24)
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(Color(hex: "#8B95A5"))
            Spacer()
            Text(value)
                .font(.system(size: 14))
                .foregroundColor(Color(hex: "#E8EAED"))
        }
    }
}

// MARK: - AgentStatusView

struct AgentStatusView: View {
    var body: some View {
        ZStack {
            Color(hex: "#080A10").ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "person.badge.shield.checkmark.fill")
                        .font(.system(size: 50))
                        .foregroundColor(Color(hex: "#8AB4FF"))
                        .padding(.top, 40)

                    Text("FIELD AGENT STATUS")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Color(hex: "#E8EAED"))
                        .tracking(3)

                    Text("CLEARANCE LEVEL: ██")
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "#8B95A5"))
                        .tracking(2)

                    Divider().background(Color(hex: "#1E2A3A")).padding(.horizontal)

                    statusBlock(
                        title: "CURRENT STATUS",
                        content: "ACTIVE\nField operations nominal.\nAll anomaly containment protocols in effect."
                    )

                    statusBlock(
                        title: "CLEARANCE LEVELS",
                        content: """
                        Level 0 — Uncleared Personnel
                        Level 1 — Confidential
                        Level 2 — Restricted
                        Level 3 — Secret
                        Level 4 — Top Secret
                        Level 5 — Thaumiel
                        """
                    )

                    statusBlock(
                        title: "HINT",
                        content: "Access to higher clearance levels\nrequires O5 Council authorization.\nUnauthorized access is a Class-A offense."
                    )

                    Spacer().frame(height: 40)
                }
                .padding(.horizontal, 16)
            }
        }
        .navigationTitle("Agent Status")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(hex: "#0D1117"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private func statusBlock(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(hex: "#5C6B7A"))
                .tracking(2)
            Text(content)
                .font(.system(size: 14))
                .foregroundColor(Color(hex: "#A9B7C6"))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "#0F141C"))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#1E2A3A"), lineWidth: 1))
                .cornerRadius(10)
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
