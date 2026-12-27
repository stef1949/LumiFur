import SwiftUI

struct ReleaseNotesView: View {
    let title: LocalizedStringResource
    let releases: [GitHubRelease]
    var isLoading = false
    var errorMessage: String?
    var retry: (() async -> Void)?

    var body: some View {
        List {
            if !releases.isEmpty {
                EmptyView()
            } else if isLoading {
                ProgressView("Loading release notes…")
                    .frame(maxWidth: .infinity)
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("Release notes failed to load.", systemImage: ConnectionState.failed.symbolName)
                } description: {
                    Text(verbatim: errorMessage)
                } actions: {
                    if let retry {
                        Button("Try Again") { Task { await retry() } }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                    }
                }
            } else {
                ContentUnavailableView("No release notes yet", systemImage: "doc.text")
            }

            ForEach(releases) { release in
                Section {
                    ReleaseDetails(release: release)
                }
            }
        }
        .readableContentWidth()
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
