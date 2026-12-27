//
//  SettingsView.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 7/4/25.
//

import SwiftUI

enum MatrixStyle: String, CaseIterable, Identifiable {
    case array, dot, wled
    var id: Self { self }
}

struct SettingsView: View {
    @StateObject private var releaseViewModel: ReleaseViewModel
    @ObservedObject var bleModel: AccessoryViewModel

    @State private var showOnboarding = false
    @State private var showOTAUpdate = false

    @AppStorage(TempUnit.storageKey) private var temperatureUnit: TempUnit = .celsius
    @AppStorage(AlphaFirmware.storageKey) private var receivesAlphaFirmware = false

    let isActive: Bool

    @Binding var selectedMatrix: MatrixStyle

    init(
        bleModel: AccessoryViewModel,
        selectedMatrix: Binding<MatrixStyle>,
        isActive: Bool = true
    ) {
        self.bleModel = bleModel
        self._selectedMatrix = selectedMatrix
        self.isActive = isActive

        let appService = GitHubService(owner: "stef1949", repo: "LumiFur")
        let controllerService = GitHubService(owner: "stef1949", repo: "LumiFur_Controller")

        _releaseViewModel = StateObject(wrappedValue: ReleaseViewModel(
            appReleaseService: appService,
            controllerReleaseService: controllerService
        ))
    }

    // MARK: - Body

    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("SettingsView")

        List {
            ControllerHeroSection(accessoryViewModel: bleModel)

            if bleModel.hasInlineFeedback {
                Section {
                    ConnectionFeedbackView(
                        message: bleModel.errorMessage,
                        onDismiss: bleModel.clearFeedback
                    )
                }
            }

            if bleModel.isConnected {
                Section("Controller") {
                    NavigationLink {
                        ControllerDetails(bleModel: bleModel)
                    } label: {
                        SettingsLabel("About This Controller", systemImage: "info.circle.fill", color: .blue)
                    }
                    Button {
                        showOTAUpdate = true
                    } label: {
                        LabeledContent {
                            if isControllerUpdateAvailable { Text("Update available") }
                        } label: {
                            SettingsLabel("Firmware Update", systemImage: "arrow.down.circle.fill", color: .green)
                        }
                    }
                    .tint(.primary)
                }
                ConfigSections(bleModel: bleModel)
            } else {
                ControllerLists(bleModel: bleModel)
            }

            Section {
                NavigationLink {
                    AdvancedSettingsView(bleModel: bleModel, onResetToDefaults: resetAdvancedPreferences)
                } label: {
                    SettingsLabel("Advanced", systemImage: "gearshape.fill", color: .gray)
                }
                if bleModel.isConnected {
                    DisconnectButton(bleModel: bleModel)
                }
            }

            Section {
                Picker(selection: $temperatureUnit) {
                    ForEach(TempUnit.allCases) { unit in
                        Text(verbatim: unit.shortLabel).tag(unit)
                    }
                } label: {
                    SettingsLabel("Temperature Units", systemImage: Reading.temperatureSymbol, color: .red)
                }
                .pickerStyle(.menu)
                if AppIcon.canChange { AppIconRow() }
                Button {
                    showOnboarding = true
                } label: {
                    SettingsLabel("Show Introduction", systemImage: "sparkles", color: .pink)
                }
                .tint(.primary)
                releaseNotes
                NavigationLink {
                    InfoView()
                } label: {
                    SettingsLabel("About LumiFur", systemImage: "info.circle.fill", color: .blue)
                }
            } header: {
                Text("App")
            } footer: {
                Text("Version \(AppInfo.versionDisplay)", comment: "App version followed by the build number in brackets.")
                Text("© 2026 Richies 3D Ltd. All Rights Reserved.")
            }
        }
        .listStyle(.insetGrouped)
        .readableContentWidth()
        .navigationTitle("Settings")
        #if targetEnvironment(macCatalyst)
        .navigationBarTitleDisplayMode(.inline) // As on the Dashboard.
        #else
        .navigationBarTitleDisplayMode(.large)
        #endif
        .sheet(isPresented: $showOTAUpdate) {
            OTAUpdateView(viewModel: bleModel, releaseViewModel: releaseViewModel)
                .screenSheetSize()
        }
        #if targetEnvironment(macCatalyst)
        .sheet(isPresented: $showOnboarding) {
            OnboardingView {
                showOnboarding = false
            }
            .screenSheetSize()
        }
        #else
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                showOnboarding = false
            }
        }
        #endif
        #if DEBUG
        .onAppear {
            if isActive, DemoMode.updateStage != nil { showOTAUpdate = true }
        }
        #endif
        .task(id: isActive) {
            guard isActive else { return }
            await activateIfNeeded()
        }
    }

    /// True when the newest controller release this person is offered is newer than the connected firmware.
    private var isControllerUpdateAvailable: Bool {
        guard let latest = releaseViewModel.controllerReleases
            .latestFirmware(includingAlpha: receivesAlphaFirmware)?.semanticVersion,
              let installed = SemanticVersion.parse(bleModel.firmwareVersion) else {
            return false
        }
        return installed < latest
    }

    @ViewBuilder
    private var releaseNotes: some View {
        NavigationLink {
            ReleaseNotesView(
                title: "App Releases",
                releases: releaseViewModel.appReleases,
                isLoading: releaseViewModel.isLoadingAppReleases,
                errorMessage: releaseViewModel.appReleaseError?.localizedDescription,
                retry: releaseViewModel.loadAppReleases
            )
        } label: {
            SettingsLabel("App Release Notes", systemImage: "doc.text.fill", color: .blue)
        }

        NavigationLink {
            ReleaseNotesView(
                title: "Controller Releases",
                releases: releaseViewModel.controllerReleases,
                isLoading: releaseViewModel.isLoadingControllerReleases,
                errorMessage: releaseViewModel.controllerReleaseError?.localizedDescription,
                retry: releaseViewModel.loadControllerReleases
            )
        } label: {
            SettingsLabel("Controller Release Notes", systemImage: "doc.text.fill", color: .green)
        }
    }

    @MainActor
    private func activateIfNeeded() async {
        IdleCPUDiagnostics.shared.recordTaskFire("settings.activate")

        if releaseViewModel.appReleases.isEmpty {
            await releaseViewModel.loadAppReleases()
        }
        if releaseViewModel.controllerReleases.isEmpty {
            await releaseViewModel.loadControllerReleases()
        }
        // Don't scan over a controller someone has just chosen.
        if !Task.isCancelled, bleModel.isBluetoothReady, !bleModel.isConnected, !bleModel.isConnecting, !bleModel.isScanning {
            bleModel.scanForDevices()
        }
    }

    @MainActor
    private func resetAdvancedPreferences() {
        temperatureUnit = .celsius
        receivesAlphaFirmware = false

        _ = bleModel.resetConfigurationToDefaults(syncToDevice: bleModel.isConnected)
        _ = bleModel.updateCustomMessage("", syncToDevice: bleModel.isConnected)
    }

}

// MARK: - Device List Rows

// Card-styled device row, still used by DeviceListView.
struct DeviceRowButton: View {
    let leadingIcon: String?
    let title: String
    let rssi: Int?
    let isConnecting: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let leadingIcon {
                    Image(systemName: leadingIcon)
                        .foregroundStyle(.secondary)
                }
                Text(title)
                Spacer()
                if isConnecting {
                    ProgressView()
                } else if let rssi {
                    SignalSymbol(rssi: rssi)
                }
            }
        }
        .disabled(isDisabled)
        .connectionRow(interactive: true)
    }
}

private struct ControllerHeroSection: View {
    @ObservedObject var accessoryViewModel: AccessoryViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isConnected: Bool { accessoryViewModel.isConnected }

    private var controllerName: String {
        accessoryViewModel.connectedDeviceName ?? ControllerName.fallback
    }

    private var isScanning: Bool {
        accessoryViewModel.isScanning || accessoryViewModel.connectionState == .scanning
    }

    var body: some View {
        Section {
            VStack(spacing: 0) {
                // At the largest text sizes the space goes to the status and the button.
                if !dynamicTypeSize.isAccessibilitySize {
                    productImage
                        .padding(.vertical, DesignMetrics.spacing)
                }

                VStack(spacing: DesignMetrics.tightSpacing) {
                    Text(verbatim: controllerName)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    statusLine
                }
                .padding(.horizontal)

                if !isConnected {
                    ScanControl(bleModel: accessoryViewModel)
                        .padding(.top, DesignMetrics.spacing)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, DesignMetrics.spacing)
            .sensoryFeedback(trigger: isConnected) { _, connected in
                connected ? .success : .impact(weight: .light)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    // MARK: Image

    private var productImage: some View {
        Image(decorative: "mps3") // The name sits directly below.
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 280, maxHeight: 200)
            .saturation(isConnected ? 1 : 0)
            .accessibilityHidden(true)
    }

    // MARK: Status

    private var statusLine: some View {
        // Stacks rather than a Label, which gets a fixed-width icon column in list rows.
        // At the largest text sizes the symbol moves above the text so the text can wrap.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignMetrics.tightSpacing) {
                statusSymbol
                Text(verbatim: status.localizedLabel)
            }
            VStack(spacing: DesignMetrics.tightSpacing) {
                statusSymbol
                Text(verbatim: status.localizedLabel)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    private var statusSymbol: some View {
        ConnectionStatusSymbol(state: status)
            .symbolEffect(.bounce, value: reduceMotion ? false : isConnected)
    }

    /// The model can be scanning while its last connection state is still shown as disconnected.
    private var status: ConnectionState {
        switch accessoryViewModel.dashboardState.statusConnectionState {
        case .disconnected, .unknown: isScanning ? .scanning : .disconnected
        case let state: state
        }
    }

}

struct ScanControl: View {
    @ObservedObject var bleModel: AccessoryViewModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        if bleModel.isScanning || bleModel.connectionState == .scanning {
            Button(action: bleModel.stopScan) {
                Text("Stop Scanning").fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        } else if case .permissionDenied = bleModel.dashboardState {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .mainActionStyle()
        } else if bleModel.isBluetoothReady && !bleModel.connectionState.isInProgress {
            Button(action: bleModel.scanForDevices) {
                Text("Scan for Controllers")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .mainActionStyle()
        }
    }
}

struct DisconnectButton: View {
    @ObservedObject var bleModel: AccessoryViewModel
    @State private var confirmsDisconnect = false

    var body: some View {
        Button("Disconnect", role: .destructive) { confirmsDisconnect = true }
            .confirmationDialog(
                "Disconnect from \(bleModel.connectedDeviceName ?? ControllerName.fallback)?",
                isPresented: $confirmsDisconnect,
                titleVisibility: .visible
            ) {
                Button("Disconnect", role: .destructive, action: bleModel.disconnect)
                Button("Cancel", role: .cancel) {}
            }
    }
}

private struct ControllerDetails: View {
    @ObservedObject var bleModel: AccessoryViewModel

    var body: some View {
        List {
            if let info = bleModel.deviceInfo {
                LabeledContent("Model", value: info.model)
                LabeledContent("Firmware", value: info.fw)
                LabeledContent("Branch", value: info.branch)
                LabeledContent("Build", value: info.build)
                LabeledContent("Compatibility", value: "\(info.compat)+")
                LabeledContent("ID") {
                    Text(verbatim: info.id)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                }
                .contextMenu {
                    Button("Copy ID", systemImage: "doc.on.doc") {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = info.id
                        #endif
                    }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Reading controller information…")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .readableContentWidth()
        .navigationTitle("About This Controller")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ControllerLists: View {
    @ObservedObject var bleModel: AccessoryViewModel
    @State private var finishedScan = false

    var body: some View {
        let nearby = Set(bleModel.discoveredDevices.map(\.id.uuidString))
        let previous = bleModel.previouslyConnectedDevices.filter { !nearby.contains($0.id) }
        Section {
            if nearby.isEmpty, finishedScan, bleModel.dashboardState == .disconnected {
                Text("No controllers found. Check that yours is on and nearby.")
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: bleModel.isScanning) { _, scanning in finishedScan = !scanning }
        if !nearby.isEmpty {
            Section("Nearby") {
                ForEach(bleModel.discoveredDevices) { device in
                    row(device.displayName, rssi: device.rssi) {
                        bleModel.connect(to: device)
                    }
                    .swipeActions {
                        if let stored = bleModel.previouslyConnectedDevices.first(where: { $0.id == device.id.uuidString }) {
                            deleteButton(stored)
                        }
                    }
                }
            }
        }
        if !previous.isEmpty {
            Section("Previously Connected") {
                ForEach(previous) { device in
                    row(device.displayName) {
                        bleModel.connectToStoredPeripheral(device)
                    }
                    .swipeActions { deleteButton(device) }
                }
            }
        }
    }

    private func deleteButton(_ device: StoredPeripheral) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            bleModel.deleteStoredPeripheral(device)
        }
    }

    private func row(_ name: String, rssi: Int? = nil, connect: @escaping () -> Void) -> some View {
        Button(action: connect) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DesignMetrics.spacing) {
                    Text(verbatim: name)
                    Spacer()
                    if let rssi { SignalSymbol(rssi: rssi) }
                    Text("Connect").foregroundStyle(.tint)
                }
                VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                    Text(verbatim: name)
                    if let rssi { SignalSymbol(rssi: rssi) }
                    Text("Connect").foregroundStyle(.tint)
                }
            }
            .frame(maxWidth: .infinity, minHeight: DesignMetrics.targetSize, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(bleModel.isConnecting || !bleModel.isBluetoothReady)
    }
}

private struct AppIconRow: View {
    @State private var shownIconName: String? = UIApplication.shared.alternateIconName
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 29

    var body: some View {
        NavigationLink {
            AppIconPickerView { iconName in
                shownIconName = iconName
            }
        } label: {
            LabeledContent {
                Text(displayName(for: shownIconName))
            } label: {
                Label {
                    Text("App Icon")
                } icon: {
                    iconPreview
                }
            }
        }
    }
}

private extension AppIconRow {
    @ViewBuilder
    var iconPreview: some View {
        if let image = UIImage(named: iconAssetName(for: shownIconName)) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(1, contentMode: .fit)
                .frame(width: iconSize, height: iconSize)
                .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.24, style: .continuous))
                .accessibilityHidden(true)
        } else {
            // The default icon lives in the app icon set, which isn't loadable as an image.
            SettingsIcon(systemImage: "app.fill", color: .gray)
        }
    }
}

// MARK: App Icon Helpers
private func displayName(for iconName: String?) -> String {
        if iconName == nil { return String(localized: "Default", comment: "The default app icon, or the default boop behaviour.") }
        return appIcons.first(where: { $0.iconName == iconName }).map { String(localized: $0.displayName) }
            ?? String(localized: "Custom", comment: "Tab title, and the label of an app icon that isn't in the list.")
    }
private func iconAssetName(for iconName: String?) -> String {
        if let iconName,
           let icon = appIcons.first(where: { $0.iconName == iconName }) {
            return icon.assetName
        } else {
            // This must match a real image asset in the catalog
            return appIcons.first(where: { $0.iconName == nil })?.assetName ?? "AppIcon"
        }
    }

// MARK: - Controller Configuration

/// Controller configuration, split into Display, Effects, Sensors & Power,
/// Status Indicators and Hardware sections.
private struct ConfigSections: View {
    @ObservedObject var bleModel: AccessoryViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var autoBrightnessBindingWithAnimation: Binding<Bool> {
        Binding(
            get: { bleModel.autoBrightness },
            set: { newValue in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                    bleModel.autoBrightness = newValue
                }
                bleModel.writeConfigToCharacteristic()
            }
        )
    }
    private var mouthBrightnessOverrideBinding: Binding<Bool> {
        Binding(
            get: { bleModel.mouthBrightnessOverrideEnabled },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.mouthBrightnessOverrideEnabled = newValue
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }
    private var indicatorBinding: Binding<Bool> {
        Binding(
            get: { !bleModel.disableBleIndicatorLight },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.disableBleIndicatorLight = !newValue // byte 6
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }

    private var statusIconBinding: Binding<Bool> {
        Binding(
            get: { !bleModel.disableBleStatusIcon },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.disableBleStatusIcon = !newValue // byte 7
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }

    private var waveshareBoostBinding: Binding<Bool> {
        Binding(
            get: { bleModel.waveshareBrightnessBoost },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.waveshareBrightnessBoost = newValue // byte 8, controller reboots
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }

    // Config byte 9. Face masks render matrix rain instead of plasma.
    private var matrixRainInsteadOfPlasmaBinding: Binding<Bool> {
        Binding(
            get: { bleModel.matrixRainInsteadOfPlasma },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.matrixRainInsteadOfPlasma = newValue
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }

    private var boopModeBinding: Binding<UInt8> {
        Binding(
            get: { bleModel.boopMode },
            set: { newValue in
                var configuration = bleModel.currentConfiguration()
                configuration.boopMode = newValue // byte 10
                bleModel.applyUserConfiguration(configuration)
            }
        )
    }

    private var accelerometerBinding: Binding<Bool> {
        Binding(
            get: { bleModel.accelerometerEnabled },
            set: { newValue in
                bleModel.accelerometerEnabled = newValue
                bleModel.writeConfigToCharacteristic()
            }
        )
    }

    private var sleepModeBinding: Binding<Bool> {
        Binding(
            get: { bleModel.sleepModeEnabled },
            set: { newValue in
                bleModel.sleepModeEnabled = newValue
                bleModel.writeConfigToCharacteristic()
            }
        )
    }

    private var auroraModeBinding: Binding<Bool> {
        Binding(
            get: { bleModel.auroraModeEnabled },
            set: { newValue in
                bleModel.auroraModeEnabled = newValue
                bleModel.writeConfigToCharacteristic()
            }
        )
    }

    private var brightnessBinding: Binding<Double> {
        Binding(
            get: { Double(bleModel.brightness) },
            set: { bleModel.setBrightness(UInt8($0)) }
        )
    }

    // Not a config byte. Writes the floor characteristic. Minimum on device is 15.
    private var autoBrightnessFloorBinding: Binding<Double> {
        Binding(
            get: { Double(bleModel.autoBrightnessFloor) },
            set: { bleModel.setAutoBrightnessFloor(UInt8($0)) }
        )
    }

    var body: some View {
        displaySection
        effectsSection
        sensorsAndPowerSection
        statusIndicatorsSection
        hardwareSection
    }

    private var displaySection: some View {
        Section {
            Toggle(isOn: autoBrightnessBindingWithAnimation) {
                SettingsLabel(.autoBrightness)
            }

            if !bleModel.autoBrightness {
                brightnessSlider("Brightness", value: brightnessBinding, minimum: 0, step: 15)
            } else {
                Toggle(isOn: mouthBrightnessOverrideBinding) {
                    SettingsLabel(.mawBrightnessOverride)
                }

                brightnessSlider("Auto-Brightness Floor", value: autoBrightnessFloorBinding, minimum: 15, step: 5)
            }
        } header: {
            Text("Display")
        } footer: {
            Text("Changes are saved to the controller immediately.")
        }
    }

    private func brightnessSlider(
        _ title: LocalizedStringKey, value: Binding<Double>, minimum: Double, step: Double
    ) -> some View {
        let percent = Text(value.wrappedValue / 255, format: .percent.precision(.fractionLength(0)))
        // Rounded here because a slider with a step draws a tick for every one.
        let stepped = Binding(get: { value.wrappedValue }, set: { new in
            let rounded = min(minimum + ((new - minimum) / step).rounded() * step, 255)
            if rounded != value.wrappedValue { value.wrappedValue = rounded }
        })
        return VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
            LabeledContent { percent.monospacedDigit() } label: { Text(title) }
                .accessibilityHidden(true)
            Slider(value: stepped, in: minimum...255) { Text(title) }
                .labelsHidden()
                .accessibilityValue(percent)
                .frame(minHeight: DesignMetrics.targetSize)
        }
        .padding(.vertical, DesignMetrics.tallRowPadding)
    }

    private var effectsSection: some View {
        Section("Effects") {
            Toggle(isOn: auroraModeBinding) {
                SettingsLabel(.auroraMode)
            }

            Toggle(isOn: matrixRainInsteadOfPlasmaBinding) {
                SettingsLabel("Matrix Rain Instead of Plasma", systemImage: "character.textbox", color: .purple)
            }

            Picker(selection: boopModeBinding) {
                Text("Default").tag(UInt8(0))
                Text("Advanced Boop 1").tag(UInt8(1))
                Text("Advanced Boop 2").tag(UInt8(2))
                Text("Advanced Boop 4").tag(UInt8(3))
            } label: {
                SettingsLabel("Boop Behaviour", systemImage: "hand.tap.fill", color: .purple)
            }
            #if targetEnvironment(macCatalyst)
            .pickerStyle(.menu)
            #else
            .pickerStyle(.navigationLink)
            #endif
        }
    }

    private var sensorsAndPowerSection: some View {
        Section("Sensors & Power") {
            Toggle(isOn: accelerometerBinding) {
                SettingsLabel(.accelerometer)
            }

            Toggle(isOn: sleepModeBinding) {
                SettingsLabel(.sleepMode)
            }
        }
    }

    private var statusIndicatorsSection: some View {
        Section("Status Indicators") {
            Toggle(isOn: indicatorBinding) {
                SettingsLabel("Bluetooth Indicator Light", systemImage: "lightbulb.fill", color: .blue)
            }

            Toggle(isOn: statusIconBinding) {
                SettingsLabel("Bluetooth Status Icon", systemImage: "eye.fill", color: .blue)
            }
        }
    }

    private var hardwareSection: some View {
        Section {
            Toggle(isOn: waveshareBoostBinding) {
                SettingsLabel("Waveshare Brightness Boost", systemImage: "sun.max.trianglebadge.exclamationmark", color: .orange)
            }
        } header: {
            Text("Hardware")
        } footer: {
            Text("Changing brightness boost restarts the controller.")
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Disconnected") {
    NavigationStack {
        SettingsView(
            bleModel: .previewDisconnected,
            selectedMatrix: .constant(.array)
        )
    }
}

#Preview("Scanning") {
    NavigationStack {
        SettingsView(
            bleModel: .previewScanning,
            selectedMatrix: .constant(.array)
        )
    }
}

#Preview("Connected") {
    NavigationStack {
        SettingsView(
            bleModel: .previewConnected,
            selectedMatrix: .constant(.dot)
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Error State") {
    NavigationStack {
        SettingsView(
            bleModel: .previewError,
            selectedMatrix: .constant(.wled)
        )
    }
}
#endif
