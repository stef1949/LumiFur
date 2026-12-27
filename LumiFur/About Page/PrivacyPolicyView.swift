import SwiftUI

struct PrivacyPolicyView: View {
    @State private var policy: String?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                if let policy {
                    DocumentText(markdown: policy)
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

/// Preserve paragraph breaks in GitHub documents and expose headings to VoiceOver.
struct DocumentText: View {
    let markdown: String

    var body: some View {
        VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
            ForEach(Array(markdown.split(whereSeparator: \.isNewline).enumerated()), id: \.offset) { _, line in
                let hashes = line.prefix(while: { $0 == "#" })
                let remainder = line.dropFirst(hashes.count)
                if !hashes.isEmpty, remainder.first == " " {
                    inlineText(String(remainder.dropFirst()))
                        .font(hashes.count == 1 ? .title.bold() : .headline)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    inlineText(String(line))
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
    }

    private func inlineText(_ source: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return Text((try? AttributedString(markdown: source, options: options)) ?? AttributedString(source))
    }
}

#Preview {
    NavigationStack { PrivacyPolicyView() }
}
