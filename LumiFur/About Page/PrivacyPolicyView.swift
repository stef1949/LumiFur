import SwiftUI

struct PrivacyPolicyView: View {
    @State private var policy: String?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                if let policy {
                    MarkdownTextView(markdown: policy)
                } else if let errorMessage {
                    Text("Failed to load privacy policy")
                        .font(.headline)
                    Text(errorMessage)
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView()
                        .accessibilityLabel("Privacy Policy")
                }
            }
            .frame(maxWidth: DesignMetrics.readableWidth)
            .padding(DesignMetrics.groupSpacing)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadMarkdown() }
    }

    private func loadMarkdown() async {
        guard let url = URL(string: "https://raw.githubusercontent.com/stef1949/LumiFur/main/docs/PRIVACY_POLICY.md") else {
            errorMessage = String(localized: "Invalid URL.")
            return
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty else {
                throw URLError(.badServerResponse)
            }
            policy = String(decoding: data, as: UTF8.self)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack { PrivacyPolicyView() }
}
