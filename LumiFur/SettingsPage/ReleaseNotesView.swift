import SwiftUI

struct ReleaseNotesView: View {
    let title: LocalizedStringResource
    let releases: [GitHubRelease]
    var isLoading = false
    var errorMessage: String?

    var body: some View {
        List {
            if isLoading {
                ProgressView("Loading release notes…")
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("Release notes failed to load.", systemImage: ConnectionState.failed.symbolName)
                } description: {
                    Text(verbatim: errorMessage)
                }
            } else if releases.isEmpty {
                ContentUnavailableView("No release notes yet", systemImage: "doc.text")
            }

            ForEach(releases) { release in
                Section {
                    ReleaseDetails(release: release)
                }
            }
        }
        .frame(maxWidth: DesignMetrics.readableWidth)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReleaseDetails: View {
    let release: GitHubRelease

    var body: some View {
        VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                Text(verbatim: release.displayName)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(release.publishedAt, style: .date)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let body = release.body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty {
                MarkdownTextView(markdown: body)
            } else {
                Text("No release notes provided.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, DesignMetrics.tightSpacing)
    }
}

#if DEBUG
#Preview("Loading") {
    NavigationStack { ReleaseNotesView(title: "App Releases", releases: [], isLoading: true) }
}

#Preview("Error") {
    NavigationStack { ReleaseNotesView(title: "App Releases", releases: [], errorMessage: URLError(.notConnectedToInternet).localizedDescription) }
}
#endif
