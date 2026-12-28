//
//  ConnectionStatus.swift
//  LumiFur
//
//  How a controller connection looks and reads. Every screen, the Watch and the widgets
//  use these, so a state always has the same words, symbol and colour.
//

import SwiftUI

extension ConnectionState {
    /// The status text to show to people.
    ///
    /// Raw values are identifiers: they are saved in the widget snapshot and sent to the
    /// Watch, so they must stay in English. Convert to this label only when drawing.
    var localizedLabel: String {
        switch self {
        case .connected:
            String(localized: "Connected", comment: "Controller connection status.")
        case .scanning:
            String(localized: "Scanning…", comment: "Controller connection status while searching over Bluetooth. One short line.")
        case .connecting:
            String(localized: "Connecting…", comment: "Controller connection status. One short line.")
        case .reconnecting:
            String(localized: "Reconnecting…", comment: "Controller connection status. One short line.")
        case .disconnected, .unknown:
            String(localized: "Not Connected", comment: "Controller connection status. One short line.")
        case .failed:
            String(localized: "Connection Failed", comment: "Controller connection status. One short line.")
        case .bluetoothOff:
            String(localized: "Bluetooth Off", comment: "Controller connection status. One short line.")
        }
    }

    /// Converts a stored raw status into display text, falling back to the raw text itself.
    static func localizedLabel(forRawStatus rawStatus: String) -> String {
        ConnectionState(rawValue: rawStatus)?.localizedLabel ?? rawStatus
    }

    /// Each kind of state has its own shape, so the colour is never the only difference.
    var symbolName: String {
        switch self {
        case .connected:
            "checkmark.circle.fill"
        case .scanning, .connecting, .reconnecting:
            "antenna.radiowaves.left.and.right"
        case .disconnected, .unknown:
            "antenna.radiowaves.left.and.right.slash"
        case .failed, .bluetoothOff:
            "exclamationmark.circle.fill"
        }
    }

    /// Green means connected and orange means something needs attention. Being disconnected or
    /// busy is ordinary, so it stays grey. Red is kept for destructive actions.
    var color: Color {
        switch self {
        case .connected: .green
        case .failed, .bluetoothOff: .orange
        case .scanning, .connecting, .reconnecting, .disconnected, .unknown: .secondary
        }
    }

    var isInProgress: Bool {
        switch self {
        case .scanning, .connecting, .reconnecting: true
        default: false
        }
    }
}

/// The status symbol in its shared colour. The words next to it carry the meaning for VoiceOver.
struct ConnectionStatusSymbol: View {
    let state: ConnectionState

    var body: some View {
        Image(systemName: state.symbolName)
            .foregroundStyle(state.color)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}

/// The controller's name when it doesn't have one of its own.
enum ControllerName {
    static var fallback: String {
        String(localized: "LumiFur Controller", comment: "The product name, shown when the controller has no name of its own.")
    }
}
