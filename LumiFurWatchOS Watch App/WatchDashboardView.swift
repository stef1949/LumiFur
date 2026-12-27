import SwiftUI

/// Keeps the text of every row on the same line.
private let rowIconWidth: CGFloat = 32

/// The controller and its face at a glance, then the one action that makes sense now.
struct WatchDashboardView: View {
    @EnvironmentObject private var model: WatchConnectivityManager
    @State private var showsDisconnectConfirmation = false

    var body: some View {
        List {
            // The iPhone only matters when it can't be reached.
            if !model.sessionStatus.isReachable {
                PhoneProblemRow()
            }

            NavigationLink(value: WatchDestination.status) {
                ControllerStatusRow()
            }

            if model.controllerState.isConnected {
                NavigationLink(value: WatchDestination.faces) {
                    CurrentFaceRow(selectedView: model.selectedView)
                }
            } else {
                connectAction
            }

            NavigationLink(value: WatchDestination.settings) {
                HStack(spacing: 10) {
                    Image(systemName: WatchDestination.settings.systemImage)
                        .font(.title3)
                        .frame(width: rowIconWidth)
                        .accessibilityHidden(true)
                    Text(verbatim: WatchDestination.settings.title)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            if model.controllerState.isConnected {
                disconnectAction
            }
        }
        .navigationTitle("Dashboard")
        .task {
            model.refresh()
        }
    }

    @ViewBuilder
    private var connectAction: some View {
        if model.controllerState.isInProgress {
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .accessibilityLabel(Text(verbatim: model.controllerState.localizedLabel))
        } else {
            Button {
                model.connectController()
            } label: {
                Text("Connect")
                    .frame(maxWidth: .infinity)
            }
            .fontWeight(.semibold)
            .listRowBackground(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.appAccent.opacity(model.canRequestConnection ? 1 : 0.4))
            )
            .disabled(!model.canRequestConnection)
        }
    }

    private var disconnectAction: some View {
        Button("Disconnect", role: .destructive) {
            showsDisconnectConfirmation = true
        }
        .disabled(!model.sessionStatus.isReachable || model.isCommandInFlight)
        .confirmationDialog(
            "Disconnect from \(model.controllerName ?? ControllerName.fallback)?",
            isPresented: $showsDisconnectConfirmation,
            titleVisibility: .visible
        ) {
            Button("Disconnect", role: .destructive, action: model.disconnectController)
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct PhoneProblemRow: View {
    @EnvironmentObject private var model: WatchConnectivityManager

    var body: some View {
        Label {
            Text(verbatim: model.sessionStatus.title)
        } icon: {
            Image(systemName: model.sessionStatus.systemImage)
                .foregroundStyle(model.sessionStatus.tint)
                .symbolEffect(.rotate, isActive: model.sessionStatus == .activating)
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
    }
}

private struct ControllerStatusRow: View {
    @EnvironmentObject private var model: WatchConnectivityManager

    private var status: String { model.controllerState.localizedLabel }

    private var temperature: String? {
        guard model.controllerState.isConnected else { return nil }
        return model.temperatureC.map { Reading.temperature(celsius: $0, unit: model.temperatureUnit.unit) }
    }

    /// One line, or two on small watches and in longer languages.
    @ViewBuilder
    private var detail: some View {
        if let temperature {
            ViewThatFits(in: .horizontal) {
                Text(verbatim: "\(status) · \(temperature)").lineLimit(1)
                Text(verbatim: "\(status) · \(temperature)").lineLimit(1).font(.caption2)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: status)
                    Text(verbatim: temperature)
                }
            }
        } else {
            Text(verbatim: status)
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            ConnectionStatusSymbol(state: model.controllerState)
                .font(.title3)
                .frame(width: rowIconWidth)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: model.controllerName ?? status)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if model.controllerName != nil {
                    detail
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [
            model.controllerName ?? ControllerName.fallback,
            status,
            temperature
        ].compactMap(\.self).joined(separator: ", ")))
    }
}

private struct CurrentFaceRow: View {
    let selectedView: Int

    private var face: SharedOptions.ProtoAction? {
        let faces = SharedOptions.protoActionOptions
        return faces.indices.contains(selectedView - 1) ? faces[selectedView - 1] : nil
    }

    var body: some View {
        HStack(spacing: 10) {
            if let face {
                FaceArtwork(action: face, size: 24)
                    .frame(width: rowIconWidth)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: WatchDestination.faces.systemImage)
                    .frame(width: rowIconWidth)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: WatchDestination.faces.title)
                    .font(.headline)
                if let face {
                    Text(verbatim: face.accessibilityName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
