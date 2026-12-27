//
//  ControllerSearchView.swift
//  LumiFur
//
//  What the dashboard shows without a controller: what's wrong, what to do, and the
//  controllers that can be chosen right here.
//

import SwiftUI

struct ControllerSearchView: View {
    @ObservedObject var bleModel: AccessoryViewModel

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var state: DashboardState { bleModel.dashboardState }

    /// Controllers can be chosen only while Bluetooth works and nothing is connecting.
    private var showsControllers: Bool {
        switch state {
        case .disconnected, .scanning, .failed: true
        default: false
        }
    }

    private var knownControllers: [StoredPeripheral] {
        let nearby = Set(bleModel.discoveredDevices.map(\.id.uuidString))
        return bleModel.previouslyConnectedDevices.filter { !nearby.contains($0.id) }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DesignMetrics.groupSpacing) {
                    explanation

                    if showsControllers {
                        controllers
                    }
                }
                .frame(maxWidth: DesignMetrics.readableWidth)
                .padding()
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                .animation(reduceMotion ? nil : .smooth, value: bleModel.discoveredDevices.map(\.id))
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var explanation: some View {
        ContentUnavailableView {
            Label {
                Text(state.title)
            } icon: {
                state.image
            }
        } description: {
            Text(state.message)
        } actions: {
            actions
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var actions: some View {
        switch state {
        case .checkingBluetooth, .connecting, .reconnecting, .temporarilyUnavailable:
            ProgressView()
                .controlSize(.large)
                .accessibilityLabel(state.title)

        case .scanning:
            VStack(spacing: DesignMetrics.groupSpacing) {
                ProgressView()
                    .controlSize(.large)
                    .accessibilityLabel("Scanning for controllers")
                Button("Stop Scanning", action: bleModel.stopScan)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            }

        case .disconnected, .failed:
            Button("Scan for Controllers", action: bleModel.scanForDevices)
                .mainActionStyle()

        case .permissionDenied:
            Button("Open Settings") {
                guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
                openURL(settingsURL)
            }
            .mainActionStyle()

        case .bluetoothOff, .unsupported, .connected:
            EmptyView()
        }
    }

    @ViewBuilder
    private var controllers: some View {
        if !bleModel.discoveredDevices.isEmpty {
            group("Nearby") {
                ForEach(bleModel.discoveredDevices) { device in
                    row(name: device.displayName, rssi: device.rssi) {
                        bleModel.connect(to: device)
                    }
                    if device.id != bleModel.discoveredDevices.last?.id { Divider().padding(.leading, 16) }
                }
            }
        }

        if !knownControllers.isEmpty {
            group("Previously Connected") {
                ForEach(knownControllers) { device in
                    row(name: device.displayName, rssi: nil) {
                        // A scan that keeps running can connect to the last used controller instead.
                        bleModel.stopScan()
                        bleModel.connectToStoredPeripheral(device)
                    }
                    if device.id != knownControllers.last?.id { Divider().padding(.leading, 16) }
                }
            }
        }
    }

    private func group(_ title: LocalizedStringKey, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0, content: rows)
                .cardBackground()
        }
    }

    private func row(name: String, rssi: Int?, connect: @escaping () -> Void) -> some View {
        Button(action: connect) {
            HStack(spacing: 12) {
                Text(verbatim: name)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                if let rssi {
                    SignalSymbol(rssi: rssi)
                }
                Text("Connect", comment: "At the end of a controller's row: tapping the row connects to it. One short word.")
                    .foregroundStyle(.tint)
            }
            .font(.body)
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect()
    }
}

private extension DashboardState {
    var title: String {
        switch self {
        case .checkingBluetooth:
            String(localized: "Checking Bluetooth")
        case .permissionDenied:
            String(localized: "Bluetooth Access Required")
        case .bluetoothOff:
            String(localized: "Bluetooth Is Off")
        case .unsupported:
            String(localized: "Bluetooth Isn't Supported")
        case .temporarilyUnavailable:
            String(localized: "Bluetooth Is Temporarily Unavailable")
        case .disconnected:
            String(localized: "No Controller Connected")
        case .scanning:
            String(localized: "Looking for Controllers")
        case .connecting:
            String(localized: "Connecting to Controller")
        case .reconnecting:
            String(localized: "Reconnecting to Controller")
        case .connected:
            String(localized: "Controller Connected")
        case .failed:
            String(localized: "Couldn't Connect")
        }
    }

    var message: String {
        switch self {
        case .checkingBluetooth:
            String(localized: "LumiFur is checking whether Bluetooth is available.")
        case .permissionDenied:
            String(localized: "Allow LumiFur to use Bluetooth in Settings so it can find and connect to your controller.")
        case .bluetoothOff:
            String(localized: "Turn on Bluetooth in Control Centre or Settings. LumiFur will resume automatically.")
        case .unsupported:
            String(localized: "This device can't use the Bluetooth features required by LumiFur.")
        case .temporarilyUnavailable:
            String(localized: "iOS is restoring Bluetooth. LumiFur will try again automatically.")
        case .disconnected:
            String(localized: "Make sure your LumiFur controller is nearby and powered on, then scan to connect.")
        case .scanning:
            String(localized: "Keep your controller nearby and powered on while LumiFur searches.")
        case .connecting:
            String(localized: "Keep your controller nearby while LumiFur finishes connecting.")
        case .reconnecting:
            String(localized: "LumiFur is reconnecting to your previous controller.")
        case .connected:
            String(localized: "Your controller is ready.")
        case .failed(let message):
            String(localized: "\(message) Try scanning again.", comment: "The argument is a complete sentence that says what went wrong.")
        }
    }

    /// The same symbols as everywhere else, except where a more exact one exists.
    var image: Image {
        switch self {
        case .permissionDenied:
            Image(systemName: "hand.raised.fill")
        case .bluetoothOff:
            // A custom symbol from the asset catalog. SF Symbols has no Bluetooth symbol.
            Image("bluetooth.slash.fill")
        case .checkingBluetooth:
            Image(systemName: ConnectionState.scanning.symbolName)
        case .temporarilyUnavailable, .unsupported:
            Image(systemName: ConnectionState.failed.symbolName)
        case .disconnected, .scanning, .connecting, .reconnecting, .connected, .failed:
            Image(systemName: statusConnectionState.symbolName)
        }
    }
}
