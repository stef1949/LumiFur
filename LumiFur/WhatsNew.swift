//
//  WhatsNew.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 6/10/25.
//
import SwiftUI

struct WhatsNew: View {
    @Environment(\.dismiss) private var dismiss

    let appReleases: [GitHubRelease]
    let isLoadingReleases: Bool
    let releaseError: NetworkError?
    let onRetry: (() -> Void)?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: DesignMetrics.groupSpacing) {
                        Text("What's New in LumiFur")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        releaseNotesContent
                    }
                    .frame(maxWidth: DesignMetrics.readableWidth, alignment: .leading)
                    .padding(DesignMetrics.groupSpacing)
                    .frame(maxWidth: .infinity)
                }
                Button {
                    dismiss()
                } label: {
                    Text("Continue")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                .mainActionStyle()
                .frame(maxWidth: DesignMetrics.readableWidth)
                .padding(DesignMetrics.groupSpacing)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var releaseNotesContent: some View {
        if !appReleases.isEmpty {
            ForEach(appReleases) { release in
                VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                    Divider()
                    Text(verbatim: release.displayName)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(release.publishedAt, style: .date)
                        .foregroundStyle(.secondary)
                    if let notes = release.body?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                        DocumentText(markdown: notes)
                    } else {
                        Text("No Release Notes")
                    }
                }
            }
        } else if isLoadingReleases {
            ProgressView("Loading release notes…")
                .frame(maxWidth: .infinity)
        } else if let releaseError {
            ContentUnavailableView {
                Label("Release notes failed to load.", systemImage: "exclamationmark.triangle")
            } description: {
                Text(releaseError.localizedDescription)
            } actions: {
                if let onRetry {
                    Button("Try Again", action: onRetry)
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            ContentUnavailableView(
                "No Release Notes",
                systemImage: "doc.text.magnifyingglass",
                description: Text("No app release notes are available right now.")
            )
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension WhatsNew {
    init(
        appReleases: [GitHubRelease],
        isLoadingReleases: Bool = false,
        releaseError: NetworkError? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.appReleases = appReleases
        self.isLoadingReleases = isLoadingReleases
        self.releaseError = releaseError
        self.onRetry = onRetry
    }
}
