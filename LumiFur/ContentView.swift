//
//  ContentView.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 03/09/2024.
//  Copyright © (Richies3D Ltd). All rights reserved.
//
//

import Combine
import SwiftUI
import os

#if canImport(UIKit)
import UIKit
#endif

private let contentLogger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "com.richies3d.LumiFur3.app",
    category: "ContentView"
)

// IOS 18.0 features
//import AccessorySetupKit

// ----- iOSViewModel Definition -----
// (Technically possible to put it here)
@MainActor
final class iOSViewModel: ObservableObject {
    @Published var receivedCommand: String = "None"
    @Published var receivedFaceFromWatch: String? = nil

    private let bleModel: AccessoryViewModel
    private var cancellables = Set<AnyCancellable>()

    init(bleModel: AccessoryViewModel) {
        self.bleModel = bleModel

        let isPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        if isPreview { return }

        WatchConnectivityManager.shared.messageSubject
            .receive(on: DispatchQueue.main)
            .sink { [weak self] messageData in
                guard let self else { return }

                if let command = messageData["command"] as? String, command == "setFace" {
                    self.receivedCommand = command

                    if let view = messageData["view"] as? Int {
                        contentLogger.debug("Received legacy watch setFace command for view \(view, privacy: .public)")
                        _ = self.bleModel.setView(view)
                        self.receivedFaceFromWatch = nil
                    } else if let face = messageData["faceValue"] as? String {
                        contentLogger.notice("Received legacy faceValue payload from watch")
                        self.receivedFaceFromWatch = face
                    } else {
                        contentLogger.error("Received legacy setFace command without a valid view value")
                    }
                } else if let command = messageData["command"] as? String {
                    self.receivedCommand = command
                    contentLogger.debug("Received legacy watch command \(command, privacy: .public)")
                }
            }
            .store(in: &cancellables)
    }
}
struct AppInfo {
    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "N/A"
    }

    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            ?? "N/A"
    }

    static var versionDisplay: String {
        "\(appVersion) (\(buildNumber))"
    }
}

#if targetEnvironment(macCatalyst)
/// In the accent colour, and white on the selected row, where the system would draw it black.
private struct SidebarIcon: View {
    let systemName: String
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Image(systemName: systemName)
            .foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
    }
}
#endif

// MARK: ContentView
struct ContentView: View {
    @ObservedObject var bleModel: AccessoryViewModel
    @StateObject private var viewModel: iOSViewModel

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedSidebarItem: SidebarItem? = Self.initialSidebarItem
    @State private var matrixStyle: MatrixStyle = .array
    @State private var showsDisconnectConfirmation = false

    /// Wide windows keep Quick Controls open beside the faces until someone hides them.
    @AppStorage("showsQuickControlsPanel") private var showsQuickControlsPanel = true
    @State private var showsQuickControlsSheet = false
    @AppStorage(TempUnit.storageKey) private var temperatureUnit: TempUnit = .celsius
    /// Lives here so unsent text survives when the panel turns into a sheet.
    @State private var messageDraft: String?
    @State private var draftController: UUID?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #if targetEnvironment(macCatalyst)
    @State private var sidebarVisibility: NavigationSplitViewVisibility = .all
    @State private var fitsSidebar = true
    @State private var lastResize = Date.distantPast
    /// The person's own choice, which a small window overrides but doesn't change.
    @State private var wantsSidebar = true
    #endif

    init(bleModel: AccessoryViewModel) {
        self.bleModel = bleModel
        _viewModel = StateObject(wrappedValue: iOSViewModel(bleModel: bleModel))
    }

    private static var initialSidebarItem: SidebarItem {
        #if DEBUG
        if let tab = DemoMode.initialTab.flatMap(SidebarItem.init) { return tab }
        #endif
        return .dashboard
    }

    enum SidebarItem: String, CaseIterable, Hashable, Identifiable {
        case dashboard = "Dashboard"
        // Add more cases here, e.g.:
        case profile = "Custom"
        case settings = "Settings"
        var id: String { rawValue }

        /// The text to show. Raw values are identifiers and stay in English.
        var title: LocalizedStringResource {
            switch self {
            case .dashboard: LocalizedStringResource("Dashboard", comment: "Title of the main tab. Keep it to one short word.")
            case .profile: LocalizedStringResource("Custom", comment: "Tab title, and the label of an app icon that isn't in the list.")
            case .settings: LocalizedStringResource("Settings", comment: "Title of the settings tab. Keep it to one short word.")
            }
        }

        /// Keep the editor implementation available to development builds while
        /// removing the unfinished destination from the shipped navigation.
        static let isCustomEditorAvailable = false
        static var visibleCases: [SidebarItem] {
            allCases.filter { item in
                item != .profile || isCustomEditorAvailable
            }
        }

        var iconName: String {
            switch self {
            case .dashboard: return "house"
            case .profile: return "inset.filled.center.rectangle.badge.plus"
            case .settings: return "gearshape"
            }
        }
    }
    
    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("ContentView")

        navigation
            .onAppear(perform: normalizeSidebarSelection)
            .onChange(of: isConnected) { _, isConnected in
                if !isConnected { showsQuickControlsSheet = false }
            }
            // Text meant for one controller is never sent to another.
            .onChange(of: bleModel.connectedDevice?.id) { _, id in
                guard let id else { return }
                if let draftController, draftController != id { messageDraft = nil }
                draftController = id
            }
            // The Watch, widgets and Live Activity show the same unit.
            .onChange(of: temperatureUnit) { bleModel.scheduleExternalStateSync() }
            .focusedSceneValue(\.appCommandContext, commandContext)
            .alert(
                "Disconnect from \(bleModel.connectedDeviceName ?? ControllerName.fallback)?",
                isPresented: $showsDisconnectConfirmation
            ) {
                Button("Disconnect", role: .destructive, action: bleModel.disconnect)
                Button("Cancel", role: .cancel) {}
            }
    }

    private var isCompact: Bool { horizontalSizeClass == .compact }
    private var isConnected: Bool { bleModel.dashboardState.allowsControllerActions }

    @ViewBuilder
    private var navigation: some View {
        #if targetEnvironment(macCatalyst)
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            List(selection: $selectedSidebarItem) {
                ForEach(SidebarItem.visibleCases) { item in
                    Label { Text(item.title) } icon: { SidebarIcon(systemName: item.iconName) }
                        .tag(item)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 280)
        } detail: {
            CompatibleNavigationStack {
                switch selectedSidebarItem ?? .dashboard {
                case .settings:
                    settings(isActive: true)
                case .profile where SidebarItem.isCustomEditorAvailable:
                    CustomLedView()
                default:
                    dashboard
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        // Below this, the faces and Quick Controls no longer fit next to the sidebar.
        .onGeometryChange(for: Bool.self) { $0.size.width >= 960 } action: { fits in
            fitsSidebar = fits
            sidebarVisibility = fits && wantsSidebar ? .all : .detailOnly
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in lastResize = .now }
        .onChange(of: sidebarVisibility) { _, visibility in
            // The system also shows and hides the sidebar while the window is resized. Wait until
            // the new size is known, so that isn't mistaken for the person's choice.
            Task {
                if fitsSidebar {
                    wantsSidebar = visibility != .detailOnly
                } else if visibility != .detailOnly, lastResize.timeIntervalSinceNow > -0.5 {
                    sidebarVisibility = .detailOnly
                }
            }
        }
        // Much narrower, and the split view turns into a single column with a back button.
        .frame(minWidth: 780, minHeight: 520)
        .toggleStyle(.switch) // Checkboxes would sit in front of the icon tiles.
        #else
        TabView(selection: $selectedSidebarItem) {
            if SidebarItem.isCustomEditorAvailable {
                CompatibleNavigationStack {
                    CustomLedView()
                        .navigationTitle("Custom View")
                }
                .tabItem { tabLabel(.profile) }
                .tag(SidebarItem.profile)
            }

            CompatibleNavigationStack {
                dashboard
            }
            .tabItem { tabLabel(.dashboard) }
            .tag(SidebarItem.dashboard)

            CompatibleNavigationStack {
                settings(isActive: selectedSidebarItem == .settings)
            }
            .tabItem { tabLabel(.settings) }
            .tag(SidebarItem.settings)
        }
        #endif
    }

    private func tabLabel(_ item: SidebarItem) -> some View {
        Label {
            Text(item.title)
        } icon: {
            Image(systemName: item.iconName)
        }
    }

    private var dashboard: some View {
        DashboardView(
            bleModel: bleModel,
            receivedFaceFromWatch: viewModel.receivedFaceFromWatch,
            onHandleWatchFaceSelection: handleWatchFaceSelection
        )
        .inspector(isPresented: quickControlsPanel) {
            QuickControlsView(bleModel: bleModel, messageDraft: $messageDraft)
                .inspectorColumnWidth(min: 280, ideal: 320, max: 380)
        }
        // An inspector in a narrow window becomes a sheet without a title or a way to close it.
        .sheet(isPresented: isCompact ? quickControls : .constant(false)) {
            QuickControlsView(bleModel: bleModel, messageDraft: $messageDraft, onClose: { showsQuickControlsSheet = false })
        }
        // After the inspector: on Mac, a title and toolbar inside it don't reach the window.
        .navigationTitle(Text(SidebarItem.dashboard.title))
        #if targetEnvironment(macCatalyst)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .toolbarTitleDisplayMode(.inlineLarge)
        #endif
        .toolbar {
            if isConnected {
                #if targetEnvironment(macCatalyst)
                ToolbarItem(placement: .primaryAction) { quickControlsButton }
                #else
                if #available(iOS 27, *) {
                    // Stays in reach when a small or folded window moves other items to a menu.
                    ToolbarItem(placement: .topBarPinnedTrailing) { quickControlsButton }
                } else {
                    ToolbarItem(placement: .primaryAction) { quickControlsButton }
                }
                #endif
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var quickControlsButton: some View {
        Button("Quick Controls", systemImage: "slider.horizontal.3") {
            quickControls.wrappedValue.toggle()
        }
        .help("Quick Controls")
    }

    private func settings(isActive: Bool) -> some View {
        SettingsView(bleModel: bleModel, selectedMatrix: $matrixStyle, isActive: isActive)
            .navigationTitle(Text(SidebarItem.settings.title))
    }

    /// A panel in wide windows and a sheet in narrow ones, each with its own memory.
    private var quickControls: Binding<Bool> {
        if isCompact {
            return Binding(
                get: { isConnected && showsQuickControlsSheet },
                set: { showsQuickControlsSheet = $0 }
            )
        }
        return Binding(
            get: { isConnected && showsQuickControlsPanel && !sidebarTakesPanelSpace },
            set: { shows in
                showsQuickControlsPanel = shows
                #if targetEnvironment(macCatalyst)
                if shows, sidebarTakesPanelSpace { sidebarVisibility = .detailOnly }
                #endif
            }
        )
    }

    /// In a small Mac window the sidebar and the panel take turns. With both open, the system
    /// lays the panel over the faces and dims them.
    private var sidebarTakesPanelSpace: Bool {
        #if targetEnvironment(macCatalyst)
        !fitsSidebar && sidebarVisibility != .detailOnly
        #else
        false
        #endif
    }

    /// The system closes the panel itself when a window gets narrow or the connection is lost.
    /// Ignore that, so only the button and the menu decide whether it comes back.
    private var quickControlsPanel: Binding<Bool> {
        Binding(get: { !isCompact && quickControls.wrappedValue }, set: { _ in })
    }

    private var commandContext: AppCommandContext {
        AppCommandContext(
            isConnected: isConnected,
            isScanning: bleModel.isScanning,
            canScan: bleModel.isBluetoothReady && !isConnected && !bleModel.isConnecting && !bleModel.isScanning,
            selectedView: bleModel.selectedView,
            showsQuickControls: selectedSidebarItem == .dashboard && quickControls.wrappedValue,
            perform: perform
        )
    }

    private func perform(_ action: AppCommandContext.Action) {
        switch action {
        case .openDashboard:
            selectedSidebarItem = .dashboard
        case .openSettings:
            selectedSidebarItem = .settings
        case .scan:
            // The results are listed on the dashboard.
            selectedSidebarItem = .dashboard
            bleModel.scanForDevices()
        case .stopScanning:
            bleModel.stopScan()
        case .disconnect:
            showsDisconnectConfirmation = true
        case .previousFace:
            selectFace(bleModel.selectedView - 1)
        case .nextFace:
            selectFace(bleModel.selectedView + 1)
        case .toggleQuickControls:
            if selectedSidebarItem == .dashboard {
                quickControls.wrappedValue.toggle()
            } else {
                selectedSidebarItem = .dashboard
                quickControls.wrappedValue = true
            }
        }
    }

    private func selectFace(_ number: Int) {
        guard (1...SharedOptions.protoActionOptions.count).contains(number) else { return }
        _ = bleModel.setView(number)
    }

    private func normalizeSidebarSelection() {
        guard let selectedSidebarItem,
              SidebarItem.visibleCases.contains(selectedSidebarItem) else {
            self.selectedSidebarItem = .dashboard
            return
        }
    }

    /// Handles processing the face selection received from the watch.
    private func handleWatchFaceSelection(face: String?) {
        guard let selectedFace = face else {
            contentLogger.notice("Ignored empty watch face selection")
            return
        }

        guard bleModel.dashboardState.allowsControllerActions else {
            contentLogger.notice("Ignored watch face selection while no controller is available")
            return
        }
        
        // Find the index where the enum's String == selectedFace
        if let index = SharedOptions.protoActionOptions.firstIndex(where: {
            action in
            switch action {
            case .emoji(let e): return e == selectedFace
            case .symbol(let s): return s == selectedFace
            }
        }) {
            let viewToSet = index + 1
            contentLogger.debug("Applying watch face selection for view \(viewToSet, privacy: .public)")
            _ = bleModel.setView(viewToSet)
        } else {
            contentLogger.error("Received unknown watch face selection")
        }
    }
}

struct ConnectedDeviceView: View {
    let peripheral: PeripheralDevice

    var body: some View {
        HStack {
            Image("LumiFur_Controller_AK")
                .resizable()
                .aspectRatio(contentMode: .fit)
            VStack(alignment: .leading) {
                Text(verbatim: peripheral.displayName)
                    .font(.headline)
                Text(verbatim: peripheral.id.uuidString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding()
    }
}

struct AdvancedSettingsView: View {
    @ObservedObject var bleModel: AccessoryViewModel

    let onResetToDefaults: () -> Void

    @State private var showResetConfirmation = false
    @AppStorage(TempUnit.storageKey) private var temperatureUnit: TempUnit = .celsius
    @AppStorage("autoReconnect") private var autoReconnect = true
    @AppStorage("rssiMonitoringEnabled") private var rssiMonitoringEnabled = false
    @AppStorage("rssiUpdateInterval") private var rssiUpdateInterval = 1.0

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

    /// The exact value is only kept up to date while monitoring is on.
    private var signal: String {
        guard bleModel.isConnected else { return "—" }
        return rssiMonitoringEnabled
            ? "\(bleModel.signalStrength.formatted()) dBm"
            : SignalLevel(rssi: bleModel.signalStrength).label
    }

    private var face: String {
        let faces = SharedOptions.protoActionOptions
        let number = bleModel.selectedView
        guard faces.indices.contains(number - 1) else { return number.formatted() }
        return "\(number.formatted()) · \(faces[number - 1].accessibilityName)"
    }

    var body: some View {
        List {
            Section {
                Toggle("Auto-Reconnect", isOn: $autoReconnect)
                    .onChange(of: autoReconnect) { _, newValue in
                        bleModel.autoReconnectEnabled = newValue
                        contentLogger.debug("Auto reconnect changed to \(newValue, privacy: .public)")
                    }
                Toggle("Signal Monitoring", isOn: $rssiMonitoringEnabled)
                    .onChange(of: rssiMonitoringEnabled) { _, newValue in
                        Task { @MainActor in
                            if newValue {
                                bleModel.startRSSIMonitoring()
                            } else {
                                bleModel.stopRSSIMonitoring()
                            }
                        }
                    }
                if rssiMonitoringEnabled {
                    Stepper(
                        "Update Interval: \(rssiUpdateInterval, format: .number.precision(.fractionLength(1))) sec",
                        value: $rssiUpdateInterval,
                        in: 0.5...5.0,
                        step: 0.5
                    )
                    .onChange(of: rssiUpdateInterval) { _, newValue in
                        contentLogger.debug("RSSI interval changed to \(newValue, privacy: .public)")
                    }
                }
            } header: {
                Text("Connection Options")
            } footer: {
                Text("Checking the Bluetooth signal more often uses more battery power.")
            }

            Section("Controller") {
                LabeledContent("Connection Status") {
                    HStack(spacing: DesignMetrics.tightSpacing) {
                        ConnectionStatusSymbol(state: bleModel.connectionState)
                        Text(verbatim: bleModel.connectionState.localizedLabel)
                    }
                }
                LabeledContent("Face", value: bleModel.isConnected ? face : "—")
                LabeledContent("Temperature", value: bleModel.currentTempC.map {
                    Reading.temperature(celsius: $0, unit: temperatureUnit.unit)
                } ?? "—")
                LabeledContent("Signal Strength", value: signal)
            }

            Section {
                Toggle(isOn: waveshareBoostBinding) {
                    SettingsLabel("Waveshare Brightness Boost", systemImage: "sun.max.trianglebadge.exclamationmark", color: .orange)
                }
                .disabled(!bleModel.isConnected)
            } header: {
                Text("Hardware")
            } footer: {
                Text("Changing brightness boost restarts the controller.")
            }

            Section {
                Button("Reset to Defaults", role: .destructive) { showResetConfirmation = true }
                    .confirmationDialog(
                        "Reset all settings to their defaults?",
                        isPresented: $showResetConfirmation,
                        titleVisibility: .visible
                    ) {
                        Button("Reset to Defaults", role: .destructive, action: onResetToDefaults)
                        Button("Cancel", role: .cancel) {}
                    }
            } footer: {
                Text("Restores app preferences and the controller configuration to their defaults.")
            }
        }
        .listStyle(.insetGrouped)
        .readableContentWidth()
        .navigationTitle("Advanced")
        .navigationBarTitleDisplayMode(.inline)
    }
}



 


#Preview("ContentView") {
    ContentView(bleModel: AccessoryViewModel())
}
 
#Preview("Whats New") {
    let appReleases: [GitHubRelease] = []
    
    WhatsNew(appReleases: appReleases)
}

#Preview("Info View") {
    InfoView()
}

#Preview("Settings") {
    SettingsView(
        bleModel: AccessoryViewModel(),
        selectedMatrix: .constant(MatrixStyle.array)
    )
}

#Preview("Custom View") {
    CustomLedView()
}

#Preview("Release Notes (Populated)") {
    // --- OPTIMIZATION 1: Create sample data for the preview ---
    // This allows you to design and test your view with realistic content
    // without needing to make a network call.
    let sampleReleases: [GitHubRelease] = [
        GitHubRelease(
            id: 1,
            tagName: "v1.2.0",
            name: "Major Feature Update",
            body: """
            ## New Features
            
            - You can now sync your settings across devices using iCloud.
            - Added support for new **WLED** matrix styles.
            - The UI has been updated with a fresh, modern look.
            
            ### Bug Fixes
            
            *   Fixed a bug where the app would occasionally crash on launch.
            *   Improved Bluetooth connection stability.
            *   The battery indicator is now more accurate.
            """,
            publishedAt: Date() // Represents "now"
        ),
        GitHubRelease(
            id: 2,
            tagName: "v1.1.1",
            name: "Minor Bug Fixes",
            body: "This update addresses minor bugs and improves performance.",
            publishedAt: Date().addingTimeInterval(-86400 * 7) // Represents 1 week ago
        ),
        GitHubRelease(
            id: 3,
            tagName: "v1.1.0",
            name: nil, // Test how it looks when 'name' is nil
            body: nil, // Test how it looks when 'body' is nil
            publishedAt: Date().addingTimeInterval(-86400 * 30) // Represents 1 month ago
        )
    ]
    
    // --- OPTIMIZATION 2: Preview the view inside a NavigationStack ---
    // This is crucial for seeing the navigation title correctly.
    CompatibleNavigationStack {
        ReleaseNotesView(
            title: "App Releases",
            releases: sampleReleases // Pass the mock data to the view
        )
    }
}

#Preview("Release Notes (Empty)") {
    // It's also good practice to preview the empty state.
    CompatibleNavigationStack {
        ReleaseNotesView(
            title: "Controller Releases",
            releases: [] // Pass an empty array
        )
    }
}


/*
 // ——————— Three separate #Preview entries at file-scope ———————
 #Preview("Connected") {
 @Previewable @StateObject var accessoryViewModel = MockViewModel(state: .connected)
 ContentView(accessoryViewModel: accessoryViewModel)
 }

 #Preview("Disconnected") {
 @Previewable @StateObject var accessoryViewModel = MockViewModel(state: .disconnected, rssi: -100)
 ContentView(accessoryViewModel: accessoryViewModel)
 }

 #Preview("Connecting") {
 @Previewable @StateObject var accessoryViewModel = MockViewModel(state: .connecting, rssi: -70)
 ContentView(accessoryViewModel: accessoryViewModel)
 }
 }
 */
