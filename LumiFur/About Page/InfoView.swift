import SwiftUI

struct InfoView: View {
    var body: some View {
        List {
            VStack(spacing: DesignMetrics.spacing) {
                Image("TextLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 200)
                    .accessibilityLabel("LumiFur")
                Text("Version \(AppInfo.versionDisplay)", comment: "App version followed by the build number in brackets.")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)

            Section {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
            }

            Section("Credits") {
                Text(verbatim: "Richies 3D Ltd")
            }

            Section("Links") {
                SocialLink(
                    name: "Bluesky",
                    imageName: "bluesky.fill",
                    appURL: URL(string: "bsky://profile/richies.uk")!,
                    webURL: URL(string: "https://bsky.app/profile/richies.uk")!
                )
                SocialLink(
                    name: "Facebook",
                    imageName: "facebook.fill",
                    appURL: URL(string: "fb://profile/richies3d")!,
                    webURL: URL(string: "https://www.facebook.com/richies3d/")!
                )
                SocialLink(
                    name: "X",
                    imageName: "x",
                    appURL: URL(string: "twitter://user?screen_name=richies3d")!,
                    webURL: URL(string: "https://x.com/Richies3D")!
                )
                SocialLink(
                    name: "GitHub",
                    imageName: "github.fill",
                    appURL: URL(string: "github://user?username=stef1949")!,
                    webURL: URL(string: "https://github.com/stef1949")!
                )
                SocialLink(
                    name: "LinkedIn",
                    imageName: "linkedin.fill",
                    appURL: URL(string: "linkedin://in/stefan-ritchie")!,
                    webURL: URL(string: "https://www.linkedin.com/in/stefan-ritchie/")!
                )
            }
        }
        .environment(\.defaultMinListRowHeight, 44)
        .listStyle(.insetGrouped)
        .frame(maxWidth: DesignMetrics.readableWidth)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { InfoView() }
}
