import Combine
@preconcurrency import CoreBluetooth
import Foundation
import SwiftUI
import os

#if canImport(UIKit)
import UIKit
#endif

#if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
import ActivityKit
#endif

private struct TemperatureWindowReducer: Sendable {
    let maxPoints: Int

    func callAsFunction(_ all: [TemperatureData]) -> [TemperatureData] {
        let cutoff = Date().addingTimeInterval(-5 * 60)
        var window = all.filter { $0.timestamp >= cutoff }

        if window.count > maxPoints {
            window.removeFirst(window.count - maxPoints)
        }

        return window
    }
}

/// The complete set of states the dashboard can present.
///
/// This keeps Bluetooth availability, connection progress, recovery, and controller
/// action availability in one place instead of making each view infer them separately.
enum DashboardState: Equatable {
    case checkingBluetooth
    case permissionDenied
    case bluetoothOff
    case unsupported
    case temporarilyUnavailable
    case disconnected
    case scanning
    case connecting
    case reconnecting
    case connected
    case failed(message: String)

    init(
        connectionState: ConnectionState,
        bluetoothState: CBManagerState,
        errorMessage: String = ""
    ) {
        switch bluetoothState {
        case .unauthorized:
            self = .permissionDenied
            return
        case .poweredOff:
            self = .bluetoothOff
            return
        case .unsupported:
            self = .unsupported
            return
        case .resetting:
            self = .temporarilyUnavailable
            return
        case .unknown:
            self = .checkingBluetooth
            return
        case .poweredOn:
            break
        @unknown default:
            self = .temporarilyUnavailable
            return
        }

        switch connectionState {
        case .disconnected:
            self = .disconnected
        case .scanning:
            self = .scanning
        case .connecting:
            self = .connecting
        case .connected:
            self = .connected
        case .failed:
            let message = errorMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            self = .failed(
                message: message.isEmpty
                    ? String(localized: "LumiFur couldn't connect to the controller.")
                    : message
            )
        case .bluetoothOff:
            self = .bluetoothOff
        case .reconnecting:
            self = .reconnecting
        case .unknown:
            let message = errorMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            self = .failed(
                message: message.isEmpty
                    ? String(localized: "Bluetooth status couldn't be determined.")
                    : message
            )
        }
    }

    var allowsControllerActions: Bool {
        self == .connected
    }

    var toolbarStatusText: String {
        switch self {
        case .checkingBluetooth:
            return String(localized: "Checking Bluetooth…", comment: "Toolbar status. One short line.")
        case .permissionDenied:
            return String(localized: "Bluetooth Permission", comment: "Toolbar status when Bluetooth access was denied: the app still needs permission. One short line.")
        case .bluetoothOff:
            return String(localized: "Bluetooth Off", comment: "Toolbar status. One short line.")
        case .unsupported:
            return String(localized: "Bluetooth Unsupported", comment: "Toolbar status. One short line.")
        case .temporarilyUnavailable:
            return String(localized: "Bluetooth Unavailable", comment: "Toolbar status. One short line.")
        case .disconnected:
            return String(localized: "Disconnected", comment: "Controller connection status.")
        case .scanning:
            return String(localized: "Scanning…", comment: "Toolbar status. One short line.")
        case .connecting:
            return String(localized: "Connecting…", comment: "Toolbar status. One short line.")
        case .reconnecting:
            return String(localized: "Reconnecting…", comment: "Toolbar status. One short line.")
        case .connected:
            return String(localized: "Connected", comment: "Controller connection status.")
        case .failed:
            return String(localized: "Connection Error", comment: "Toolbar status. One short line.")
        }
    }

    var statusConnectionState: ConnectionState {
        switch self {
        case .checkingBluetooth, .temporarilyUnavailable:
            return .unknown
        case .permissionDenied, .unsupported, .failed:
            return .failed
        case .bluetoothOff:
            return .bluetoothOff
        case .disconnected:
            return .disconnected
        case .scanning:
            return .scanning
        case .connecting:
            return .connecting
        case .reconnecting:
            return .reconnecting
        case .connected:
            return .connected
        }
    }
}

// MARK: - AccessoryViewModel

/// UI-facing state and orchestration for the LumiFur accessory.
@MainActor
final class AccessoryViewModel: ObservableObject {
    enum OTAState: Equatable {
        case idle
        case preparing
        case uploading(progress: Double)
        case finalizing
        case completed
        case aborted
        case failed(message: String)

        var userMessage: String {
            switch self {
            case .idle:
                return String(localized: "Idle", comment: "Firmware update status: nothing is happening.")
            case .preparing:
                return String(localized: "Starting OTA...", comment: "Firmware update status. OTA means over-the-air update.")
            case .uploading(let progress):
                let percentage = progress.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down))
                return String(localized: "Uploading... \(percentage)", comment: "Firmware update status. The argument is a formatted percentage, such as 45%.")
            case .finalizing:
                return String(localized: "Finalizing OTA...", comment: "Firmware update status. OTA means over-the-air update.")
            case .completed:
                return String(localized: "Update uploaded. Device will finalize and reboot.", comment: "Firmware update status. The device is the LumiFur controller.")
            case .aborted:
                return String(localized: "OTA Aborted", comment: "Firmware update status. OTA means over-the-air update.")
            case .failed(let message):
                return String(localized: "OTA Error: \(message)", comment: "Firmware update status. The argument is an error description.")
            }
        }

        var progress: Double {
            switch self {
            case .uploading(let progress):
                return min(max(progress, 0), 1)
            default:
                return 0
            }
        }

        var isActive: Bool {
            switch self {
            case .preparing, .uploading, .finalizing:
                return true
            default:
                return false
            }
        }
    }

    let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LumiFur", category: "AccessoryViewModel")

    // MARK: Published state

    @Published var deviceInfo: DeviceInfo?
    @Published var connectionState: ConnectionState = .disconnected
    @Published var isScanning = false
    @Published var discoveredDevices: [PeripheralDevice] = []
    private(set) var currentTempC: Double?
    @Published private(set) var temperature = "--"
    private(set) var temperatureData: [TemperatureData] = []
    @Published var brightness: UInt8 = 255
    @Published var luxValue: UInt16 = 0
    @Published var errorMessage = ""
    @Published var showError = false
    @Published var signalStrength = -100
    @Published var connectingPeripheral: PeripheralDevice?
    @Published var selectedView = 1
    @Published var strobeEnabled = false
    @Published var strobeCycleMs: UInt16 = 120
    @Published var strobeColor: Color = .white
    @Published var otaStatusMessage = String(localized: "Idle", comment: "Firmware update status: nothing is happening.")
    @Published var otaProgress = 0.0
    @Published private(set) var otaEstimatedRemainingSeconds: TimeInterval?
    @Published private(set) var otaState: OTAState = .idle
    /// What the controller said went wrong in the current update. Only for showing: it can arrive
    /// after the upload is complete, and `otaState` goes back to idle when it does.
    @Published private(set) var otaControllerError: String?
    @Published var autoBrightness = true
    @Published var staticColorEnabled = false
    @Published var mouthBrightnessOverrideEnabled = true
    @Published var disableBleIndicatorLight = false   // byte 6
    @Published var disableBleStatusIcon = false       // byte 7
    @Published var waveshareBrightnessBoost = false   // byte 8
    @Published var autoBrightnessFloor: UInt8 = 15    // separate characteristic, not a config byte
    @Published var accelerometerEnabled = true
    @Published var sleepModeEnabled = true
    @Published var matrixRainInsteadOfPlasma = false // config byte 9
    @Published var boopMode: UInt8 = 0 // config byte 10
    @Published var auroraModeEnabled = true
    @Published var customMessage = ""
    @Published var firmwareVersion = "N/A"
    @Published var previouslyConnectedDevices: [StoredPeripheral]
    @Published private(set) var targetPeripheral: CBPeripheral?
    @Published var autoReconnectEnabled = true
    @Published private(set) var isDownloadingHistory = false

    // MARK: Derived state

    var isConnected: Bool { connectionState == .connected }
    var isConnecting: Bool { connectionState == .connecting || connectionState == .reconnecting }
    var connectionStatus: String { connectionState.rawValue }
    var dashboardState: DashboardState {
        DashboardState(
            connectionState: connectionState,
            bluetoothState: bluetoothState,
            errorMessage: errorMessage
        )
    }
    var hasInlineFeedback: Bool {
        showError && !errorMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    var temperatureString: String {
        guard let currentTempC else { return "--" }
        return TemperatureData.celsiusText(currentTempC)
    }
    var isBluetoothReady: Bool { bluetoothState == .poweredOn }

    var connectedDevice: PeripheralDevice? {
        #if DEBUG
        if isRunningPreview {
            return discoveredDevices.first
        }
        #endif

        guard isConnected, let targetPeripheral else { return nil }
        if let device = discoveredDevices.first(where: { $0.id == targetPeripheral.identifier }) {
            return device
        }

        return PeripheralDevice(
            id: targetPeripheral.identifier,
            name: targetPeripheral.name ?? "Unknown",
            rssi: signalStrength,
            advertisementServiceUUIDs: nil,
            peripheral: targetPeripheral
        )
    }

    var connectedDeviceName: String? {
        #if DEBUG
        if isRunningPreview {
            return discoveredDevices.first?.name
        }
        #endif

        return targetPeripheral?.name
    }

    /// A throttled chart publisher that keeps only a rolling five-minute window.
    var temperatureChartPublisher: AnyPublisher<[TemperatureData], Never> {
        let maxPoints = maxTemperatureDataPoints
        let reducer = TemperatureWindowReducer(maxPoints: maxPoints)

        return temperatureDataSubject
            .receive(on: Self.chartProcessingQueue)
            .map(reducer.callAsFunction)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .throttle(for: .seconds(5), scheduler: RunLoop.main, latest: true)
            .eraseToAnyPublisher()
    }

    // MARK: Internal coordination state

    struct StateDigest: Equatable {
        let connectionState: ConnectionState
        let signalStrength: Int
        let temperature: String
        let selectedView: Int
        let configuration: AccessoryConfiguration
        let customMessage: String
        let connectedDeviceName: String?
        let temperatureCount: Int
        let lastTemperatureTimestamp: Date?
        let temperatureUnit: TempUnit
    }

    struct WatchStateDigest: Equatable {
        let connectionState: ConnectionState
        let temperature: String
        let selectedView: Int
        let configuration: AccessoryConfiguration
        let customMessage: String
        let connectedDeviceName: String?
        let temperatureUnit: TempUnit
    }

    let client: BLEClient
    private let store: StoredPeripheralStore
    private let defaults: UserDefaults
    private let widgetSnapshotStore: WidgetSnapshotStore
    private let isRunningPreview: Bool
    private let maxTemperatureDataPoints = 600
    private let maxDiscoveredDevices = 20
    private let liveTempChangeThresholdC = 0.1
    private let defaultRSSIInterval: TimeInterval = 1.0
    private let idleRSSIInterval: TimeInterval = 10.0
    private var notificationTokens: [NSObjectProtocol] = []
    private var bluetoothState: CBManagerState
    private let temperatureDataSubject = CurrentValueSubject<[TemperatureData], Never>([])
    private var lastPublishedTempC: Double?
    private var lastConnectedPeripheralUUID: String?
    /// The controller the current reconnect is for. It isn't always the last one used.
    private var reconnectTargetUUID: String?
    private var didAttemptAutoReconnect = false
    private var isManualDisconnect = false
    private var isAppActive = true
    private var lastProcessedWidgetCommandID: UUID?
    /// How long a tap on the widget's Next Face button stays valid, in seconds.
    private let widgetCommandLifetime: TimeInterval = 60
    var pendingExternalUpdateTask: Task<Void, Never>?
    var pendingWatchSyncTask: Task<Void, Never>?
    var lastSentStateDigest: StateDigest?
    var lastSentWatchDigest: WatchStateDigest?
    var lastWatchSyncAt = Date.distantPast
    private var pendingStrobeWriteTask: Task<Void, Never>?
    private var otaTask: Task<Void, Never>?
    private var otaGeneration: UInt64 = 0
    private var otaInProgress = false
    private static let chartProcessingQueue = DispatchQueue(
        label: "com.richies3d.lumifur3.chart-processing",
        qos: .utility
    )

    #if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
    var currentActivity: Activity<LumiFur_WidgetAttributes>?
    var activityStateTask: Task<Void, Never>?
    var lastSentActivityState: LumiFur_WidgetAttributes.ContentState?
    var pendingLiveActivityUpdateTask: Task<Void, Never>?
    var isCreatingActivity = false
    #endif

    // MARK: Init

    
    init(
        client: BLEClient = BLEClient(),
        store: StoredPeripheralStore = StoredPeripheralStore(),
        defaults: UserDefaults = .standard,
        widgetSnapshotStore: WidgetSnapshotStore = WidgetSnapshotStore()
    ) {
        let environment = ProcessInfo.processInfo.environment
        self.client = client
        self.store = store
        self.defaults = defaults
        self.widgetSnapshotStore = widgetSnapshotStore
        var isRunningPreview = environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        #if DEBUG
        isRunningPreview = isRunningPreview || DemoMode.isActive
        #endif
        self.isRunningPreview = isRunningPreview
        self.bluetoothState =
            environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" ||
            environment["XCTestConfigurationFilePath"] != nil
            ? .poweredOn
            : .unknown
        self.previouslyConnectedDevices = store.load()
        self.lastConnectedPeripheralUUID = store.lastConnectedPeripheralUUID()

        restorePersistedPreferences()

        configureTransport()
        registerObservers()

    }

    isolated deinit {
            notificationTokens.forEach {
                NotificationCenter.default.removeObserver($0)
            }

            pendingExternalUpdateTask?.cancel()
            pendingWatchSyncTask?.cancel()
            pendingStrobeWriteTask?.cancel()
            otaTask?.cancel()

            #if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
            if #available(iOS 16.1, *) {
                pendingLiveActivityUpdateTask?.cancel()
                activityStateTask?.cancel()
            }
            #endif
        }

    
    private func restorePersistedPreferences() {
        migrateLegacyPreferenceKeysIfNeeded(defaults)

        autoBrightness = persistedBool(
            in: defaults,
            key: "autoBrightness",
            defaultValue: autoBrightness
        )
        staticColorEnabled = persistedBool(
            in: defaults,
            key: "staticColor",
            defaultValue: staticColorEnabled
        )
        mouthBrightnessOverrideEnabled = persistedBool(
            in: defaults,
            key: "mouthBrightnessOverride",
            defaultValue: mouthBrightnessOverrideEnabled
        )
        accelerometerEnabled = persistedBool(
            in: defaults,
            key: "accelerometer",
            defaultValue: accelerometerEnabled
        )
        sleepModeEnabled = persistedBool(
            in: defaults,
            key: "sleepMode",
            defaultValue: sleepModeEnabled
        )
        auroraModeEnabled = persistedBool(
            in: defaults,
            key: "auroraMode",
            defaultValue: auroraModeEnabled
        )

        disableBleIndicatorLight = persistedBool(
            in: defaults, 
            key: "disableBleIndicatorLight", 
            defaultValue: disableBleIndicatorLight
        )
        disableBleStatusIcon = persistedBool(
            in: defaults, 
            key: "disableBleStatusIcon", 
            defaultValue: disableBleStatusIcon
        )
        waveshareBrightnessBoost = persistedBool(
            in: defaults, 
            key: "waveshareBrightnessBoost", 
            defaultValue: waveshareBrightnessBoost
        )
        matrixRainInsteadOfPlasma = persistedBool(
            in: defaults, 
            key: "matrixRainInsteadOfPlasma", 
            defaultValue: matrixRainInsteadOfPlasma
        )
        if let floor = defaults.object(forKey: "autoBrightnessFloor") as? Int {
            autoBrightnessFloor = UInt8(clamping: floor)
        }

        if let storedBoop = defaults.object(forKey: "boopMode") as? Int {
            boopMode = UInt8(clamping: storedBoop)
        }

        if let storedMessage = defaults.object(forKey: "customMessageText") as? String {
            customMessage = storedMessage
        }
    }

    private func migrateLegacyPreferenceKeysIfNeeded(_ defaults: UserDefaults) {
        if defaults.object(forKey: "auroraMode") == nil,
           let legacyAuroraMode = defaults.object(forKey: "arouraMode") as? Bool {
            defaults.set(legacyAuroraMode, forKey: "auroraMode")
        }

        if defaults.object(forKey: "customMessageEnabled") == nil,
           let legacyEnabled = defaults.object(forKey: "customMessage") as? Bool {
            defaults.set(legacyEnabled, forKey: "customMessageEnabled")
        }

        if defaults.object(forKey: "customMessageText") == nil,
           let legacyMessage = defaults.object(forKey: "customMessage") as? String {
            defaults.set(legacyMessage, forKey: "customMessageText")
        }

        if defaults.object(forKey: "auroraMode") != nil {
            defaults.removeObject(forKey: "arouraMode")
        }

        if defaults.object(forKey: "customMessageEnabled") != nil ||
            defaults.object(forKey: "customMessageText") != nil {
            defaults.removeObject(forKey: "customMessage")
        }
    }

    
    private func persistedBool(
        in defaults: UserDefaults,
        key: String,
        defaultValue: Bool
    ) -> Bool {
        guard let storedValue = defaults.object(forKey: key) as? Bool else {
            return defaultValue
        }

        return storedValue
    }

    private func persistCurrentPreferences() {
        defaults.set(autoBrightness, forKey: "autoBrightness")
        defaults.set(staticColorEnabled, forKey: "staticColor")
        defaults.set(mouthBrightnessOverrideEnabled, forKey: "mouthBrightnessOverride")
        defaults.set(disableBleIndicatorLight, forKey: "disableBleIndicatorLight")
        defaults.set(disableBleStatusIcon, forKey: "disableBleStatusIcon")
        defaults.set(waveshareBrightnessBoost, forKey: "waveshareBrightnessBoost")
        defaults.set(autoBrightnessFloor, forKey: "autoBrightnessFloor")
        defaults.set(accelerometerEnabled, forKey: "accelerometer")
        defaults.set(sleepModeEnabled, forKey: "sleepMode")
        defaults.set(auroraModeEnabled, forKey: "auroraMode")
        defaults.set(matrixRainInsteadOfPlasma, forKey: "matrixRainInsteadOfPlasma")
        defaults.set(boopMode, forKey: "boopMode")
        defaults.removeObject(forKey: "arouraMode")
        defaults.set(customMessage, forKey: "customMessageText")
        defaults.set(!customMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, forKey: "customMessageEnabled")
    }

    private func applyConfigurationState(_ configuration: AccessoryConfiguration, persist: Bool = true) {
        let didChangeAutoBrightness = assignIfChanged(
            "autoBrightness",
            current: &autoBrightness,
            newValue: configuration.autoBrightness
        )
        let didChangeStaticColor = assignIfChanged(
            "staticColorEnabled",
            current: &staticColorEnabled,
            newValue: configuration.staticColorEnabled
        )
        let didChangeMouthBrightnessOverride = assignIfChanged(
            "mouthBrightnessOverrideEnabled",
            current: &mouthBrightnessOverrideEnabled,
            newValue: configuration.mouthBrightnessOverrideEnabled
        )
        _ = assignIfChanged(
            "disableBleIndicatorLight", 
            current: &disableBleIndicatorLight, 
            newValue: configuration.disableBleIndicatorLight
        )
        _ = assignIfChanged(
            "disableBleStatusIcon", 
            current: &disableBleStatusIcon, 
            newValue: configuration.disableBleStatusIcon
        )
        _ = assignIfChanged(
            "waveshareBrightnessBoost", 
            current: &waveshareBrightnessBoost, 
            newValue: configuration.waveshareBrightnessBoost
        )

        _ = assignIfChanged(
            "matrixRainInsteadOfPlasma",
            current: &matrixRainInsteadOfPlasma,
            newValue: configuration.matrixRainInsteadOfPlasma
        )

        _ = assignIfChanged(
            "boopMode",
            current: &boopMode,
            newValue: configuration.boopMode
        )

        let didChangeAccelerometer = assignIfChanged(
            "accelerometerEnabled",
            current: &accelerometerEnabled,
            newValue: configuration.accelerometerEnabled
        )
        let didChangeSleepMode = assignIfChanged(
            "sleepModeEnabled",
            current: &sleepModeEnabled,
            newValue: configuration.sleepModeEnabled
        )
        let didChangeAuroraMode = assignIfChanged(
            "auroraModeEnabled",
            current: &auroraModeEnabled,
            newValue: configuration.auroraModeEnabled
        )

        if persist, didChangeAutoBrightness || didChangeAccelerometer || didChangeSleepMode || didChangeAuroraMode || didChangeStaticColor || didChangeMouthBrightnessOverride {
            persistCurrentPreferences()
        }

        if didChangeAutoBrightness || didChangeAccelerometer || didChangeSleepMode || didChangeAuroraMode || didChangeStaticColor || didChangeMouthBrightnessOverride {
            scheduleExternalStateSync()
        }
    }

    @discardableResult
    func applyUserConfiguration(_ configuration: AccessoryConfiguration, syncToDevice: Bool = true) -> Bool {
        applyConfigurationState(configuration)

        guard syncToDevice else { return true }
        guard isConnected else { return false }
        guard client.canWriteConfiguration() else {
            presentError(String(localized: "Accessory is not ready to accept configuration changes yet."))
            return false
        }

        client.writeConfiguration(configuration)
        return true
    }

    @discardableResult
    func updateCustomMessage(_ text: String, syncToDevice: Bool = true) -> Bool {
        customMessage = text
        persistCurrentPreferences()
        scheduleExternalStateSync()

        guard syncToDevice else { return true }
        guard isConnected else { return false }
        guard client.canWriteScrollText() else {
            presentError(String(localized: "Accessory is not ready to accept custom text yet."))
            return false
        }

        client.writeScrollText(text)
        return true
    }

    @discardableResult
    func resetConfigurationToDefaults(syncToDevice: Bool = true) -> Bool {
        applyUserConfiguration(
            AccessoryConfiguration(
                autoBrightness: true,
                accelerometerEnabled: false,
                sleepModeEnabled: true,
                auroraModeEnabled: true,
                staticColorEnabled: false,
                mouthBrightnessOverrideEnabled: true,
                disableBleIndicatorLight: false,  // byte 6
                disableBleStatusIcon: false,      // byte 7
                waveshareBrightnessBoost: false,  // byte 8
                matrixRainInsteadOfPlasma: false, // byte 9
                boopMode: 0                       // byte 10
            ),
            syncToDevice: syncToDevice
        )
    }

    func currentWatchSnapshot(deviceName: String? = nil) -> WatchStateSnapshot {
        WatchStateSnapshot(
            deviceName: deviceName,
            controllerName: connectedDeviceName,
            controllerConnectionState: connectionState,
            selectedView: selectedView,
            configuration: currentConfiguration(),
            customMessage: customMessage,
            temperatureText: temperature,
            temperatureC: temperatureData.last?.temperature,
            temperatureTimestamp: temperatureData.last?.timestamp,
            temperatureUnit: temperatureUnit
        )
    }

    /// The unit chosen in Settings, passed on to the Watch, widgets and Live Activity.
    var temperatureUnit: TempUnit {
        defaults.string(forKey: TempUnit.storageKey).flatMap(TempUnit.init) ?? .celsius
    }

    func currentWidgetSnapshot() -> WidgetSnapshot {
        WidgetSnapshot(
            isConnected: isConnected,
            connectionStatus: connectionStatus,
            controllerName: connectedDeviceName,
            signalStrength: signalStrength,
            temperatureText: temperature,
            temperatureHistory: Array(temperatureData.suffix(50)),
            selectedView: selectedView,
            availableViewCount: SharedOptions.protoActionOptions.count,
            configuration: currentConfiguration(),
            customMessage: customMessage,
            temperatureUnit: temperatureUnit
        )
    }

    func persistWidgetSnapshot() {
        widgetSnapshotStore.saveSnapshot(currentWidgetSnapshot())
    }

    @discardableResult
    func attemptRemoteConnect() -> String {
        guard isBluetoothReady else {
            connectionState = .bluetoothOff
            return "Bluetooth is unavailable."
        }

        if isConnected {
            return "Controller already connected."
        }

        if isConnecting {
            return "Connection already in progress."
        }

        if let lastConnectedPeripheralUUID {
            connectionState = .reconnecting
            connectingPeripheral = nil
            reconnectTargetUUID = lastConnectedPeripheralUUID
            client.connectToStoredUUID(lastConnectedPeripheralUUID)
            scheduleExternalStateSync()
            return "Reconnecting to the last controller."
        }

        scanForDevices()
        return "Scanning for LumiFur controllers."
    }

    func processPendingWidgetCommandIfNeeded() {
        #if DEBUG
        // A demo always shows its own sample data.
        if DemoMode.isActive { return }
        #endif
        guard let command = widgetSnapshotStore.loadPendingCommand() else { return }

        // Drop old commands, so a tap can't change the face long afterwards.
        let age = Date.now.timeIntervalSince(command.createdAt)
        guard command.id != lastProcessedWidgetCommandID,
              (0...widgetCommandLifetime).contains(age) else {
            widgetSnapshotStore.clearPendingCommand(id: command.id)
            return
        }

        // Right after connecting, the visor can't take a view yet. Keep the command until it reports its view.
        guard isConnected, client.canWriteView() else { return }

        // Clear it even if nothing is sent, for example when the visor already shows this view.
        lastProcessedWidgetCommandID = command.id
        widgetSnapshotStore.clearPendingCommand(id: command.id)

        switch command.kind {
        case .setView:
            setView(command.selectedView)
        }
    }

    // MARK: Public API

    func encodedAccessorySettingsPayload(
        autoBrightness: Bool,
        staticColorEnabled: Bool,
        mouthBrightnessOverrideEnabled: Bool,
        accelerometerEnabled: Bool,
        sleepModeEnabled: Bool,
        auroraModeEnabled: Bool,
        disableBleIndicatorLight: Bool,   // byte 6
        disableBleStatusIcon: Bool,       // byte 7
        waveshareBrightnessBoost: Bool,    // byte 8
        matrixRainInsteadOfPlasma: Bool,
        boopMode: UInt8
    ) -> Data {
        AccessoryCommandEncoder.accessorySettingsPayload(
            autoBrightness: autoBrightness,
            accelerometerEnabled: accelerometerEnabled,
            sleepModeEnabled: sleepModeEnabled,
            auroraModeEnabled: auroraModeEnabled,
            staticColorEnabled: staticColorEnabled,
            mouthBrightnessOverrideEnabled: mouthBrightnessOverrideEnabled,
            disableBleIndicatorLight: disableBleIndicatorLight,
            disableBleStatusIcon: disableBleStatusIcon,
            waveshareBrightnessBoost: waveshareBrightnessBoost,
            matrixRainInsteadOfPlasma: matrixRainInsteadOfPlasma,
            boopMode: boopMode
        )
    }

    func loadStoredPeripherals() -> [StoredPeripheral] {
        store.load()
    }

    func saveStoredPeripherals(_ devices: [StoredPeripheral]) {
        store.save(devices)
        previouslyConnectedDevices = devices
    }

    
    func deleteStoredPeripheral(_ stored: StoredPeripheral) {
        previouslyConnectedDevices = store.delete(id: stored.id)

        if lastConnectedPeripheralUUID == stored.id {
            lastConnectedPeripheralUUID = nil
            store.setLastConnectedPeripheralUUID(nil)
            didAttemptAutoReconnect = false

            if connectionState == .reconnecting {
                connectionState = .disconnected
            }
        }

        scheduleExternalStateSync()
    }


    func scanForDevices() {
        clearFeedback()

        if isRunningPreview {
            discoveredDevices = [
                PeripheralDevice(
                    id: UUID(),
                    name: "LumiFur-1234",
                    rssi: -55,
                    advertisementServiceUUIDs: ["FFF0"],
                    peripheral: nil
                ),
                PeripheralDevice(
                    id: UUID(),
                    name: "LumiFur-BBBB",
                    rssi: -68,
                    advertisementServiceUUIDs: ["FFF0"],
                    peripheral: nil
                ),
            ]
            isScanning = false
            connectionState = .disconnected
            return
        }

        guard isBluetoothReady else {
            connectionState = .bluetoothOff
            return
        }

        discoveredDevices.removeAll(keepingCapacity: true)
        connectingPeripheral = nil
        isScanning = true
        connectionState = .scanning
        client.startScan()
        scheduleExternalStateSync()
    }


    func stopScan() {
        client.stopScan()
        isScanning = false

        if connectionState == .scanning {
            connectionState = .disconnected
        }

        scheduleExternalStateSync()
    }


    func connect(to device: PeripheralDevice) {
        guard isBluetoothReady else {
            connectionState = .bluetoothOff
            return
        }
        guard let peripheral = device.peripheral else {
            logger.warning("Attempted to connect without a CoreBluetooth peripheral instance.")
            return
        }

        stopScan()
        connectingPeripheral = device
        connectionState = .connecting
        targetPeripheral = peripheral
        isManualDisconnect = false
        client.connect(to: peripheral)
        scheduleExternalStateSync()
    }


    func disconnect() {
        isManualDisconnect = true
        client.disconnect()
    }


    func connectToStoredPeripheral(_ stored: StoredPeripheral) {
        guard isBluetoothReady else {
            connectionState = .bluetoothOff
            return
        }

        // A running scan could find the last-used controller first and connect to that instead.
        if isScanning { stopScan() }
        connectionState = .reconnecting
        connectingPeripheral = nil
        reconnectTargetUUID = stored.id
        client.connectToStoredUUID(stored.id)
        scheduleExternalStateSync()
    }

    @discardableResult
    func setView(_ view: Int) -> Bool {
        guard (1...50).contains(view), selectedView != view else { return false }
        guard isConnected else {
            presentError(String(localized: "Connect to your LumiFur controller before changing the view."))
            return false
        }
        guard client.canWriteView() else {
            presentError(String(localized: "Accessory is not ready to accept a new view yet."))
            return false
        }
        selectedView = view
        client.writeView(view)
        scheduleExternalStateSync()
        return true
    }


    func faceButtonTapped(_ faceIndex: Int) {
        setView(faceIndex)
    }


    func sendScrollText(_ text: String) {
        _ = updateCustomMessage(text)
    }


    func sendScrollSpeed(_ speed: UInt8) {
        client.writeScrollSpeed(speed)
    }


    func setBrightness(_ value: UInt8) {
        guard brightness != value else { return }
        guard client.canWriteBrightness() else {
            presentError(String(localized: "Accessory is not ready to accept brightness updates yet."))
            return
        }
        brightness = value
        client.writeBrightness(value)
    }

    /// Writes the auto-brightness floor. Firmware treats anything below 15 as 15.
    func setAutoBrightnessFloor(_ value: UInt8) {
        autoBrightnessFloor = value
        defaults.set(value, forKey: "autoBrightnessFloor")
        client.writeAutoBrightnessFloor(value)
    }
    
    func setStrobeSettings(enabled: Bool, color: Color, cycleMs: UInt16) {
        guard client.canWriteStrobeSettings() else {
            presentError(String(localized: "Accessory is not ready to accept strobe settings yet."))
            return
        }
        let clampedCycle = UInt16(max(1, min(10_000, Int(cycleMs))))
        let rgb = color.toRGB8() ?? RGB8(r: 255, g: 255, b: 255)
        let payload = StrobeSettingsPayload(enabled: enabled, rgb: rgb, cycleMs: clampedCycle)

        strobeEnabled = enabled
        strobeColor = Color(rgb)
        strobeCycleMs = clampedCycle

        pendingStrobeWriteTask?.cancel()
        pendingStrobeWriteTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            self?.client.writeStrobe(payload)
        }
    }


    func writeConfigToCharacteristic() {
        _ = applyUserConfiguration(currentConfiguration())
    }


    func startRSSIMonitoring() {
        client.startRSSIMonitoring(interval: preferredRSSIMonitoringInterval())
    }


    func stopRSSIMonitoring() {
        client.stopRSSIMonitoring()
    }

    
    func startOTAUpdate(firmwareData: Data) {
        guard isConnected else {
            transitionOTAState(to: .failed(message: String(localized: "Peripheral not ready", comment: "Firmware update error. The peripheral is the LumiFur controller.")))
            return
        }

        guard client.canWriteOTA() else {
            let message = String(localized: "Accessory is not ready for OTA writes yet.", comment: "Firmware update error. The accessory is the LumiFur controller.")
            transitionOTAState(to: .failed(message: message))
            presentError(message)
            return
        }

        otaTask?.cancel()
        otaGeneration &+= 1
        otaControllerError = nil
        otaInProgress = true
        otaEstimatedRemainingSeconds = nil
        transitionOTAState(to: .preparing)

        let generation = otaGeneration

        otaTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.runOTAUpdate(firmwareData: firmwareData, generation: generation)
            } catch is CancellationError {
                return
            } catch {
                self.otaInProgress = false
                self.transitionOTAState(to: .failed(message: error.localizedDescription))
            }
        }
    }

    
    func abortOTAUpdate() {
        otaTask?.cancel()
        otaGeneration &+= 1
        otaInProgress = false
        otaEstimatedRemainingSeconds = nil
        transitionOTAState(to: .aborted)
        client.writeOTAAbort()
    }

    
    func syncStateToWatch() {
        let digest = makeWatchStateDigest()
        guard digest != lastSentWatchDigest else { return }

        lastSentWatchDigest = digest
        lastWatchSyncAt = Date()
        WatchConnectivityManager.shared.syncStateToWatch(from: self)
    }

    // MARK: Transport wiring

    
    private func configureTransport() {
        let selfBox = WeakUncheckedSendableBox(self)

        client.onEvent = { event in
            Task { @MainActor in
                selfBox.value?.handleTransportEvent(event)
            }
        }
    }

    
    private func registerObservers() {
        let selfBox = WeakUncheckedSendableBox(self)
        notificationTokens.append(
            NotificationCenter.default.addObserver(
                forName: .widgetCommandSaved,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    selfBox.value?.processPendingWidgetCommandIfNeeded()
                }
            }
        )
        #if canImport(UIKit)
        notificationTokens.append(
            NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    selfBox.value?.handleAppDidBecomeActive()
                }
            }
        )
        notificationTokens.append(
            NotificationCenter.default.addObserver(
                forName: UIApplication.willResignActiveNotification,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    selfBox.value?.handleAppWillResignActive()
                }
            }
        )
        #endif
    }

    
    private func handleTransportEvent(_ event: BLEClient.Event) {
        IdleCPUDiagnostics.shared.recordTransportEvent(event.idleCPUCounterName)

        switch event {
        case .stateChanged(let state):
            handleBluetoothStateChange(state)

        case .discovered(let discovery):
            let device = PeripheralDevice(
                id: discovery.id,
                name: discovery.name,
                rssi: discovery.rssi,
                advertisementServiceUUIDs: discovery.advertisementServiceUUIDs,
                peripheral: discovery.peripheral.value
            )

            if Self.isReconnectTarget(discovery.id, state: connectionState, target: reconnectTargetUUID) {
                connect(to: device)
            } else {
                upsertDiscoveredDevice(device)
            }

        case .connected(let connection):
            handleConnected(connection)

        case .failedToConnect(let failure):
            handleConnectionFailure(failure)

        case .disconnected(let disconnection):
            Task { [weak self] in
                await self?.handleDisconnect(disconnection)
            }

        case .storedPeripheralNotFound:
            connectionState = .disconnected
            scanForDevices()

        case .deviceInfoUpdated(let info):
            assignIfChanged("deviceInfo", current: &deviceInfo, newValue: info)
            assignIfChanged("firmwareVersion", current: &firmwareVersion, newValue: info.fw)
            scheduleExternalStateSync()

        case .selectedViewUpdated(let view):
            if selectedView != view {
                selectedView = view
                scheduleExternalStateSync()
            }
            processPendingWidgetCommandIfNeeded()

        case .configurationUpdated(let configuration):
            apply(configuration: configuration)

        case .liveTemperatureUpdated(let celsius):
            applyLiveTemperature(celsius)

        case .historyDownloadStarted:
            assignIfChanged("isDownloadingHistory", current: &isDownloadingHistory, newValue: true)

        case .historyDownloaded(let history):
            assignIfChanged("isDownloadingHistory", current: &isDownloadingHistory, newValue: false)
            apply(history: history)

        case .historyDownloadFailed(let message):
            assignIfChanged("isDownloadingHistory", current: &isDownloadingHistory, newValue: false)
            logger.warning("Temperature history download failed: \(message)")

        case .brightnessUpdated(let value):
            assignIfChanged("brightness", current: &brightness, newValue: value)

        case .autoBrightnessFloorUpdated(let value):
            assignIfChanged("autoBrightnessFloor", current: &autoBrightnessFloor, newValue: value)
            defaults.set(value, forKey: "autoBrightnessFloor")

        case .otaResponseUpdated(let response):
            if !response.statusMessage.isEmpty {
                otaStatusMessage = response.statusMessage
            }
            if response.isError {
                otaControllerError = response.statusMessage
            }
            if response.resetsProgress {
                transitionOTAState(to: .idle)
            }

        case .luxUpdated(let value):
            applyLuxValueIfNeeded(value)

        case .scrollTextUpdated(let text):
            if assignIfChanged("customMessage", current: &customMessage, newValue: text) {
                persistCurrentPreferences()
                scheduleExternalStateSync()
            }

        case .strobeUpdated(let state):
            assignIfChanged("strobeEnabled", current: &strobeEnabled, newValue: state.enabled)
            assignIfChanged("strobeCycleMs", current: &strobeCycleMs, newValue: state.cycleMs)
            strobeColor = Color(state.rgb)

        case .rssiUpdated(let rssi):
            if shouldPublishRSSI(rssi) {
                signalStrength = rssi
                IdleCPUDiagnostics.shared.recordPublishedChange("signalStrength")
                scheduleExternalStateSync()
            }

        case .pairingRequired:
            presentError(String(localized: "Pairing required. Enter the passkey shown on the device."))

        case .transportError(let message):
            logger.error("BLE transport error: \(message)")
            presentError(message)
        }
    }

    
    /// Whether a controller found while reconnecting is the one being waited for.
    nonisolated static func isReconnectTarget(_ id: UUID, state: ConnectionState, target: String?) -> Bool {
        state == .reconnecting && id.uuidString == target
    }

    private func handleBluetoothStateChange(_ state: CBManagerState) {
        bluetoothState = state

        switch state {
        case .poweredOn:
            if !didAttemptAutoReconnect, let lastConnectedPeripheralUUID {
                didAttemptAutoReconnect = true
                connectionState = .reconnecting
                reconnectTargetUUID = lastConnectedPeripheralUUID
                client.connectToStoredUUID(lastConnectedPeripheralUUID)
            } else if !isConnected && !isScanning {
                connectionState = .disconnected
                scanForDevices()
            }

        case .poweredOff:
            clearConnectionState()
            connectionState = .bluetoothOff
            didAttemptAutoReconnect = false

        case .unauthorized, .unsupported, .resetting, .unknown:
            clearConnectionState()
            connectionState = .unknown
            didAttemptAutoReconnect = false

        @unknown default:
            clearConnectionState()
            connectionState = .unknown
            didAttemptAutoReconnect = false
        }

        scheduleExternalStateSync()
    }

    
    private func handleConnected(_ connection: PeripheralConnection) {
        let peripheral = connection.peripheral.value
        let uuid = peripheral.identifier.uuidString

        targetPeripheral = peripheral
        connectionState = .connected
        clearFeedback()
        isScanning = false
        connectingPeripheral = nil
        retainOnlyConnectedDiscoveredDevice(peripheral)
        isManualDisconnect = false
        didAttemptAutoReconnect = false
        deviceInfo = nil

        lastConnectedPeripheralUUID = uuid
        store.setLastConnectedPeripheralUUID(uuid)
        previouslyConnectedDevices = store.upsert(id: uuid, name: connection.name ?? "Unknown")

        startRSSIMonitoring()
        scheduleExternalStateSync()
        processPendingWidgetCommandIfNeeded()

        #if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
        if #available(iOS 16.1, *) {
            Task { [weak self] in
                await self?.startLumiFur_WidgetLiveActivity()
            }
        }
        #endif
    }

    
    private func handleConnectionFailure(_ failure: PeripheralFailure) {
        if targetPeripheral?.identifier.uuidString == failure.id {
            targetPeripheral = nil
        }

        connectingPeripheral = nil
        connectionState = .failed
        didAttemptAutoReconnect = false
        scheduleExternalStateSync()

        if !isScanning {
            scanForDevices()
        }

        if let message = failure.message {
            presentError(message)
        } else if let name = failure.name {
            presentError(String(localized: "LumiFur couldn't connect to \(name).", comment: "The argument is the controller's Bluetooth name."))
        } else {
            presentError(String(localized: "LumiFur couldn't connect to the controller."))
        }
    }

    
    private func handleDisconnect(_ disconnection: PeripheralDisconnection) async {
        let wasManualDisconnect = isManualDisconnect
        isManualDisconnect = false

        clearConnectionState()
        connectionState = .disconnected
        connectingPeripheral = nil
        scheduleExternalStateSync()

        #if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
        if #available(iOS 16.1, *) {
            let finalState = createContentState(connected: false, status: ConnectionState.disconnected.rawValue)

            if wasManualDisconnect {
                await endLiveActivity(finalContent: finalState, dismissalPolicy: .immediate)
            } else if disconnection.message != nil {
                let dismissalDate = Date().addingTimeInterval(15 * 60)
                await endLiveActivity(finalContent: finalState, dismissalPolicy: .after(dismissalDate))
            } else {
                await endLiveActivity(finalContent: finalState, dismissalPolicy: .immediate)
            }
        }
        #endif

        if !wasManualDisconnect, autoReconnectEnabled, let lastConnectedPeripheralUUID {
            connectionState = .reconnecting
            reconnectTargetUUID = lastConnectedPeripheralUUID
            client.connectToStoredUUID(lastConnectedPeripheralUUID)
        } else if !wasManualDisconnect {
            scanForDevices()
        }
    }

    // MARK: State mutation helpers

    
    private func apply(configuration: AccessoryConfiguration) {
        applyConfigurationState(configuration)
    }

    
    private func applyLiveTemperature(_ celsius: Double) {
        currentTempC = celsius
        IdleCPUDiagnostics.shared.recordPublishedChange("currentTempC")
        let previousTemperature = temperature

        if lastPublishedTempC == nil || abs(celsius - (lastPublishedTempC ?? celsius)) >= liveTempChangeThresholdC {
            lastPublishedTempC = celsius
            temperature = temperatureString
            IdleCPUDiagnostics.shared.recordPublishedChange("temperature")
        }

        appendTemperatureSample(TemperatureData(timestamp: Date(), temperature: celsius))

        if temperature != previousTemperature {
            scheduleExternalStateSync()
        }
    }

    
    private func apply(history: [TemperatureData]) {
        let cappedHistory = Array(history.suffix(maxTemperatureDataPoints))
        temperatureData = cappedHistory
        currentTempC = cappedHistory.last?.temperature
        lastPublishedTempC = currentTempC
        temperature = temperatureString
        IdleCPUDiagnostics.shared.recordPublishedChange("temperature")
        publishTemperatureDataSnapshot()
        scheduleExternalStateSync()
    }

    
    private func appendTemperatureSample(_ sample: TemperatureData) {
        temperatureData.append(sample)

        let cutoff = Date().addingTimeInterval(-10 * 60)
        if let firstRetained = temperatureData.firstIndex(where: { $0.timestamp >= cutoff }), firstRetained > 0 {
            temperatureData.removeFirst(firstRetained)
        } else if temperatureData.first?.timestamp ?? .distantFuture < cutoff {
            temperatureData.removeAll(keepingCapacity: true)
            temperatureData.append(sample)
        }

        if temperatureData.count > maxTemperatureDataPoints {
            temperatureData.removeFirst(temperatureData.count - maxTemperatureDataPoints)
        }

        publishTemperatureDataSnapshot()
    }

    
    private func upsertDiscoveredDevice(_ device: PeripheralDevice) {
        if let existingIndex = discoveredDevices.firstIndex(where: { $0.id == device.id }) {
            discoveredDevices[existingIndex] = device
        } else {
            discoveredDevices.append(device)
        }

        if discoveredDevices.count > maxDiscoveredDevices {
            discoveredDevices.removeFirst(discoveredDevices.count - maxDiscoveredDevices)
        }
    }

    
    private func retainOnlyConnectedDiscoveredDevice(_ peripheral: CBPeripheral) {
        if let connectedDevice = discoveredDevices.first(where: { $0.id == peripheral.identifier }) {
            discoveredDevices = [connectedDevice]
            return
        }

        discoveredDevices = [
            PeripheralDevice(
                id: peripheral.identifier,
                name: peripheral.name ?? "Unknown",
                rssi: signalStrength,
                advertisementServiceUUIDs: nil,
                peripheral: peripheral
            )
        ]
    }

    
    private func clearConnectionState() {
        targetPeripheral = nil
        deviceInfo = nil
        currentTempC = nil
        lastPublishedTempC = nil

        temperature = "--"
        temperatureData.removeAll(keepingCapacity: true)
        publishTemperatureDataSnapshot()
        signalStrength = -100
        firmwareVersion = "N/A"
        luxValue = 0
        isScanning = false
        isDownloadingHistory = false
        discoveredDevices.removeAll(keepingCapacity: true)
        client.stopRSSIMonitoring()
    }

    
    private func presentError(_ message: String) {
        errorMessage = message
        showError = true
    }

    func clearFeedback() {
        errorMessage = ""
        showError = false
    }

    
    func currentConfiguration() -> AccessoryConfiguration {
        AccessoryConfiguration(
            autoBrightness: autoBrightness,
            accelerometerEnabled: accelerometerEnabled,
            sleepModeEnabled: sleepModeEnabled,
            auroraModeEnabled: auroraModeEnabled,
            staticColorEnabled: staticColorEnabled,
            mouthBrightnessOverrideEnabled: mouthBrightnessOverrideEnabled,
            disableBleIndicatorLight: disableBleIndicatorLight,
            disableBleStatusIcon: disableBleStatusIcon,
            waveshareBrightnessBoost: waveshareBrightnessBoost,
            matrixRainInsteadOfPlasma: matrixRainInsteadOfPlasma,
            boopMode: boopMode
        )
    }

    // MARK: OTA helpers

    
    private func runOTAUpdate(firmwareData: Data, generation: UInt64) async throws {
        try await client.writeCommandWithResponse(AccessoryCommandEncoder.otaStart(size: firmwareData.count))
        try? await Task.sleep(for: .milliseconds(120))

        let chunkSize = client.preferredOTAChunkPayloadSize()
        var offset = 0
        let uploadStart = Date()
        var lastProgressPublishAt = Date.distantPast

        while offset < firmwareData.count {
            try Task.checkCancellation()
            guard otaGeneration == generation else { throw CancellationError() }

            let end = min(offset + chunkSize, firmwareData.count)
            try await client.writeCommandWithResponse(
                AccessoryCommandEncoder.otaChunk(from: firmwareData, range: offset..<end)
            )

            offset = end
            let progress = Double(offset) / Double(max(firmwareData.count, 1))
            let now = Date()
            let shouldPublishProgress =
                offset == firmwareData.count ||
                now.timeIntervalSince(lastProgressPublishAt) >= 0.15

            if shouldPublishProgress {
                lastProgressPublishAt = now
                otaEstimatedRemainingSeconds = Self.estimatedRemainingSeconds(
                    progress: progress,
                    elapsed: now.timeIntervalSince(uploadStart)
                )
                transitionOTAState(to: .uploading(progress: progress))
            }
        }

        try await client.writeCommandWithResponse(AccessoryCommandEncoder.otaFinish())
        otaEstimatedRemainingSeconds = nil
        transitionOTAState(to: .finalizing)
        otaInProgress = false
        transitionOTAState(to: .completed)
    }

    
    private func transitionOTAState(to newState: OTAState) {
        otaState = newState
        otaProgress = newState.progress
        otaStatusMessage = newState.userMessage

        if !newState.isActive {
            otaEstimatedRemainingSeconds = nil
        }
    }

    private static func estimatedRemainingSeconds(progress: Double, elapsed: TimeInterval) -> TimeInterval? {
        guard progress > 0, progress < 1, elapsed > 0 else { return nil }
        let remainingFraction = 1 - progress
        return max((elapsed / progress) * remainingFraction, 0)
    }

    // MARK: Notifications

    
    private func handleAppDidBecomeActive() {
        isAppActive = true
        processPendingWidgetCommandIfNeeded()
        syncStateToWatch()
        guard isConnected else { return }
        startRSSIMonitoring()

        #if canImport(ActivityKit) && !targetEnvironment(macCatalyst) && !os(macOS) && !LUMIFUR_LEGACY_IOS15
        if #available(iOS 16.1, *) {
            Task { [weak self] in
                await self?.startLumiFur_WidgetLiveActivity()
            }
        }
        #endif
    }

    
    private func handleAppWillResignActive() {
        isAppActive = false
        stopRSSIMonitoring()
    }

    
    private func publishTemperatureDataSnapshot() {
        IdleCPUDiagnostics.shared.recordPublishedChange("temperatureData")
        temperatureDataSubject.send(temperatureData)
    }

    
    private func preferredRSSIMonitoringInterval() -> TimeInterval {
        guard isAppActive else { return idleRSSIInterval }

        guard defaults.bool(forKey: "rssiMonitoringEnabled") else {
            return idleRSSIInterval
        }

        let configured = defaults.double(forKey: "rssiUpdateInterval")
        return configured > 0 ? configured : defaultRSSIInterval
    }

    
    private func shouldPublishRSSI(_ rssi: Int) -> Bool {
        if defaults.bool(forKey: "rssiMonitoringEnabled") {
            return signalStrength != rssi
        }

        return signalStrengthBucket(for: signalStrength) != signalStrengthBucket(for: rssi)
    }

    
    private func signalStrengthBucket(for rssi: Int) -> Int {
        let normalized = Double(rssi + 100) / 30
        return min(max(Int(normalized * 4), 0), 4)
    }

    
    private func applyLuxValueIfNeeded(_ value: UInt16) {
        guard luxBucket(for: luxValue) != luxBucket(for: value) else { return }
        luxValue = value
        IdleCPUDiagnostics.shared.recordPublishedChange("luxValue")
    }

    
    func luxBucket(for value: UInt16) -> Int {
        guard value > 0 else { return -1 }
        let minLux = 1.0
        let maxLux = 4097.0
        let clamped = min(max(Double(value), minLux), maxLux)
        let progress = (log10(clamped) - log10(minLux)) / (log10(maxLux) - log10(minLux))
        return Int((progress * 24).rounded(.down))
    }

    @discardableResult
    private func assignIfChanged<Value: Equatable>(
        _ key: String,
        current: inout Value,
        newValue: Value
    ) -> Bool {
        guard current != newValue else { return false }
        current = newValue
        IdleCPUDiagnostics.shared.recordPublishedChange(key)
        return true
    }
}

// MARK: - Demo

#if DEBUG
extension AccessoryViewModel {
    /// Fills the model with sample data. See `DemoMode`.
    static func demo(_ mode: DemoMode) -> AccessoryViewModel {
        let model = AccessoryViewModel(
            store: StoredPeripheralStore(defaults: DemoMode.defaults),
            defaults: DemoMode.defaults
        )
        model.applyDemo(mode)
        model.scheduleExternalStateSync() // Simulators only. See the guard inside.
        #if targetEnvironment(simulator)
        if #available(iOS 16.1, *), mode == .connected {
            Task { await model.startLumiFur_WidgetLiveActivity() }
        }
        #endif
        return model
    }

    private func applyDemoUpdate() {
        switch DemoMode.updateStage {
        case "uploading":
            otaProgress = 0.63
            otaEstimatedRemainingSeconds = 95
            otaState = .uploading(progress: 0.63)
        case "completed": otaState = .completed
        case "failed": otaState = .failed(message: URLError(.timedOut).localizedDescription)
        case "aborted": otaState = .aborted
        default: break
        }
    }

    private func applyDemo(_ mode: DemoMode) {
        bluetoothState = switch mode {
        case .bluetoothOff: .poweredOff
        case .permissionDenied: .unauthorized
        default: .poweredOn
        }
        connectionState = mode.connectionState
        isScanning = mode == .scanning

        let controller = PeripheralDevice(
            id: UUID(),
            name: DemoMode.controllerName,
            rssi: -78,
            advertisementServiceUUIDs: nil,
            peripheral: nil
        )

        switch mode {
        case .connected:
            discoveredDevices = [controller]
            deviceInfo = DeviceInfo(
                fw: "2.1.0",
                commit: "0000000",
                branch: "main",
                build: "Release",
                model: "LumiFur Controller",
                compat: "2.0",
                id: "7C:DF:A1:05:26:18"
            )
            firmwareVersion = "2.1.0"
            signalStrength = -78
            luxValue = 120
            selectedView = 5
            apply(history: DemoMode.temperatureHistory())
            applyDemoUpdate()
        case .scanning:
            discoveredDevices = [controller]
        case .failed:
            errorMessage = String(localized: "LumiFur couldn't connect to the controller.")
        default:
            break
        }
        scheduleExternalStateSync()
    }
}
#endif

// MARK: - Preview Helpers

#if DEBUG
extension AccessoryViewModel {
    convenience init(
        isConnected: Bool,
        isScanning: Bool = false,
        firmwareVersion: String = "N/A",
        discoveredDevices: [PeripheralDevice] = [],
        errorMessage: String? = nil
    ) {
        self.init(client: BLEClient(), store: StoredPeripheralStore())

        if isConnected {
            connectionState = .connected
        } else if isScanning {
            connectionState = .scanning
        } else {
            connectionState = .disconnected
        }

        self.firmwareVersion = firmwareVersion
        self.discoveredDevices = discoveredDevices

        if let errorMessage {
            self.errorMessage = errorMessage
            showError = true
        }
    }

    static var previewDisconnected: AccessoryViewModel {
        AccessoryViewModel(isConnected: false)
    }

    static var previewScanning: AccessoryViewModel {
        AccessoryViewModel(isConnected: false, isScanning: true)
    }

    static var previewConnected: AccessoryViewModel {
        AccessoryViewModel(
            isConnected: true,
            firmwareVersion: "2.1.0",
            discoveredDevices: [
                PeripheralDevice(
                    id: UUID(),
                    name: "LumiFur-1234",
                    rssi: -55,
                    advertisementServiceUUIDs: ["FFF0"],
                    peripheral: nil
                )
            ]
        )
    }

    static var previewError: AccessoryViewModel {
        AccessoryViewModel(
            isConnected: false,
            errorMessage: "Failed to connect. The device is out of range."
        )
    }
}
#endif // DEBUG

#if DEBUG
#Preview("Connected") {
    SettingsView(
        bleModel: .previewConnected,
        selectedMatrix: .constant(.dot)
    )
    .preferredColorScheme(.dark)
}
#endif
