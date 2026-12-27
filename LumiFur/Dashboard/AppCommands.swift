//
//  AppCommands.swift
//  LumiFur
//
//  The menu bar on Mac and iPad. Items never disappear; they are disabled when they don't apply.
//

import SwiftUI

/// What the menus need from the window in front. Compared by value, so sensor readings
/// don't rebuild the menus.
struct AppCommandContext: Equatable {
    enum Action {
        case openDashboard, openSettings
        case scan, stopScanning, disconnect
        case previousFace, nextFace
        case toggleQuickControls
    }

    let isConnected: Bool
    let isScanning: Bool
    let canScan: Bool
    let selectedView: Int
    let showsQuickControls: Bool
    let perform: (Action) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.isConnected == rhs.isConnected &&
        lhs.isScanning == rhs.isScanning &&
        lhs.canScan == rhs.canScan &&
        lhs.selectedView == rhs.selectedView &&
        lhs.showsQuickControls == rhs.showsQuickControls
    }
}

private struct AppCommandContextKey: FocusedValueKey {
    typealias Value = AppCommandContext
}

extension FocusedValues {
    var appCommandContext: AppCommandContext? {
        get { self[AppCommandContextKey.self] }
        set { self[AppCommandContextKey.self] = newValue }
    }
}

struct AppCommands: Commands {
    @FocusedValue(\.appCommandContext) private var context

    private var isConnected: Bool { context?.isConnected ?? false }

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…", systemImage: "gearshape") { context?.perform(.openSettings) }
                .keyboardShortcut(",")
                .disabled(context == nil)
        }

        // One window shows everything, so there is nothing to create.
        CommandGroup(replacing: .newItem) {}

        CommandGroup(before: .sidebar) {
            Button("Dashboard", systemImage: "house") { context?.perform(.openDashboard) }
                .keyboardShortcut("1")
                .disabled(context == nil)
            Button(
                context?.showsQuickControls == true ? "Hide Quick Controls" : "Show Quick Controls",
                systemImage: "slider.horizontal.3"
            ) {
                context?.perform(.toggleQuickControls)
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
            .disabled(!isConnected)
            Divider()
        }

        CommandMenu("Controller") {
            Button("Scan for Controllers", systemImage: "antenna.radiowaves.left.and.right") {
                context?.perform(.scan)
            }
            .keyboardShortcut("r")
            .disabled(context?.canScan != true)
            Button("Stop Scanning", systemImage: "stop.circle") { context?.perform(.stopScanning) }
                .disabled(context?.isScanning != true)
            Divider()
            Button("Previous Face", systemImage: "chevron.left") { context?.perform(.previousFace) }
                .keyboardShortcut("[")
                .disabled(!isConnected || (context?.selectedView ?? 1) <= 1)
            Button("Next Face", systemImage: "chevron.right") { context?.perform(.nextFace) }
                .keyboardShortcut("]")
                .disabled(!isConnected || (context?.selectedView ?? 0) >= SharedOptions.protoActionOptions.count)
            Divider()
            Button("Disconnect…", systemImage: "xmark.circle") { context?.perform(.disconnect) }
                .disabled(!isConnected)
        }
    }
}
