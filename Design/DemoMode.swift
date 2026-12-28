//
//  DemoMode.swift
//  LumiFur
//
//  Sample data for looking at screens that need a controller. Debug builds only: this
//  whole file, and every use of it, is left out of release builds.
//
//  Start the app with the launch arguments `-LumiFurDemo connected`, or another `DemoMode`
//  value. Add `-LumiFurDemoTab Settings` to open another tab first. No Bluetooth or Watch
//  connection is opened.
//

#if DEBUG
import Foundation

enum DemoMode: String {
    case connected
    case disconnected
    case scanning
    case connecting
    case failed
    case bluetoothOff
    case permissionDenied

    static let current = UserDefaults.standard.string(forKey: "LumiFurDemo").flatMap(DemoMode.init)
    static var isActive: Bool { current != nil }

    static let initialTab = UserDefaults.standard.string(forKey: "LumiFurDemoTab")

    /// `-LumiFurDemoUpdate uploading|completed|failed|aborted` opens Firmware Update at that stage
    /// when Settings is shown. Any other value opens it without an update running.
    static let updateStage = UserDefaults.standard.string(forKey: "LumiFurDemoUpdate")

    /// `-LumiFurDemoDark YES` shows dark mode without changing the Mac's own appearance.
    static let prefersDark = UserDefaults.standard.bool(forKey: "LumiFurDemoDark")

    /// Kept apart from real preferences, so a demo never changes someone's saved settings.
    static var defaults: UserDefaults {
        UserDefaults(suiteName: "com.richies3d.LumiFur.demo") ?? .standard
    }

    static let controllerName = "LF-052618"

    var connectionState: ConnectionState {
        switch self {
        case .connected: .connected
        case .disconnected, .permissionDenied: .disconnected
        case .scanning: .scanning
        case .connecting: .connecting
        case .failed: .failed
        case .bluetoothOff: .bluetoothOff
        }
    }

    /// Five minutes of readings that end now.
    static func temperatureHistory(now: Date = .now) -> [TemperatureData] {
        (0...60).map { index in
            let position = Double(index)
            return TemperatureData(
                timestamp: now.addingTimeInterval((position - 60) * 5),
                temperature: 33.5 + sin(position / 9) * 1.6 + position * 0.03
            )
        }
    }
}
#endif
