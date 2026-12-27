import SwiftUI
import UniformTypeIdentifiers

struct OTAUpdateView: View {
    @ObservedObject var viewModel: AccessoryViewModel
    @ObservedObject var releaseViewModel: ReleaseViewModel
    @StateObject private var coordinator = FirmwareUpdateCoordinator()
    @Environment(\.dismiss) private var dismiss
    @State private var showingFileImporter = false
    @State private var pendingFile: URL?
    @State private var confirmingCancel = false
    @State private var uploadResult: FirmwarePhase?
    @State private var retry: FirmwareAction = .check
    @State private var downloadedAsset: GitHubReleaseAsset?
    @State private var initialCheck = true
    @AppStorage(AlphaFirmware.storageKey) private var receivesAlphaFirmware = false

    var body: some View {
        FirmwareScreen(
            phase: phase,
            installed: versionText(coordinator.installedVersionDisplay),
            latest: versionText(coordinator.latestVersionDisplay),
            connected: viewModel.isConnected,
            busy: coordinator.isBusy,
            release: coordinator.selectedRelease,
            asset: coordinator.selectedAsset,
            receivesAlpha: $receivesAlphaFirmware,
            perform: perform
        )
        .interactiveDismissDisabled(viewModel.otaState.isActive)
        .task {
            #if DEBUG
            if DemoMode.updateStage != nil { recordResult(viewModel.otaState) }
            #endif
            coordinator.attach(releaseViewModel: releaseViewModel, includingAlpha: receivesAlphaFirmware)
            coordinator.updateInstalledVersion(viewModel.firmwareVersion)
            await coordinator.refresh(usingInstalledFirmware: viewModel.firmwareVersion)
            initialCheck = false
        }
        .onChange(of: viewModel.firmwareVersion) { _, newValue in
            coordinator.updateInstalledVersion(newValue)
        }
        .onChange(of: releaseViewModel.controllerReleases) {
            coordinator.refreshSelection(usingInstalledFirmware: viewModel.firmwareVersion)
        }
        .onChange(of: receivesAlphaFirmware) { _, includingAlpha in
            uploadResult = nil
            retry = .check
            coordinator.setIncludesAlpha(includingAlpha, installedFirmware: viewModel.firmwareVersion)
        }
        .onReceive(viewModel.$otaState.dropFirst(), perform: recordResult)
        .onReceive(viewModel.$otaControllerError.dropFirst()) { error in
            if let error { uploadResult = .failed(error) }
        }
        .fileImporter(isPresented: $showingFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let files): pendingFile = files.first
            case .failure: importFirmware(result)
            }
        }
        .alert("Install \(pendingFile?.lastPathComponent ?? "")?", isPresented: Binding(
            get: { pendingFile != nil },
            set: { if !$0 { pendingFile = nil } }
        ), presenting: pendingFile) { file in
            Button("Install") { importFirmware(.success([file])) }
                .disabled(!viewModel.isConnected || viewModel.otaState.isActive)
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Keep the controller on and nearby.")
        }
        .alert("Cancel installation?", isPresented: $confirmingCancel) {
            Button("Cancel Installation", role: .destructive) {
                if viewModel.otaState.isActive { viewModel.abortOTAUpdate() }
            }
            Button("Keep Installing", role: .cancel) {}
        } message: {
            Text("The upload will stop. You’ll need to start again from the beginning.")
        }
    }

    // A controller reply can reset the model to idle before the result is read.
    private func recordResult(_ state: AccessoryViewModel.OTAState) {
        switch state {
        case .completed:
            // The controller's own error matters more than the upload having been sent.
            if viewModel.otaControllerError == nil { uploadResult = .finished }
        case .failed(let message): uploadResult = .failed(message)
        case .aborted: uploadResult = .cancelled
        default: break
        }
    }

    private var phase: FirmwarePhase {
        if viewModel.otaControllerError != nil, let uploadResult { return uploadResult }
        switch viewModel.otaState {
        case .preparing: return .installing(nil, nil)
        case .uploading: return .installing(viewModel.otaProgress, viewModel.otaEstimatedRemainingSeconds)
        case .finalizing: return .installing(1, nil)
        default: break
        }
        if let uploadResult { return uploadResult }
        if coordinator.isDownloading { return .downloading(coordinator.downloadProgress) }
        if !viewModel.isConnected { return .disconnected }
        if initialCheck || coordinator.isCheckingReleases || releaseViewModel.isLoadingControllerReleases { return .checking }
        if let error = coordinator.lastError {
            return retry == .check ? .checkFailed(error) : .fileFailed(error, download: retry == .download)
        }
        if coordinator.downloadedFirmwareData != nil, downloadedAsset == coordinator.selectedAsset {
            return .ready(coordinator.downloadedAssetName, coordinator.downloadIntegrityMessage)
        }
        switch coordinator.firmwareStatus {
        case .upToDate: return .current
        case .updateAvailable: return coordinator.canDownloadLatest ? .available : .checkFailed(nil)
        case .unableToDetermine: return coordinator.canDownloadLatest ? .incomparable : .checkFailed(nil)
        }
    }

    private func versionText(_ version: String) -> String {
        version == FirmwareUpdateCoordinator.unknownVersion ? String(localized: "Unknown") : version
    }

    private func perform(_ action: FirmwareAction) {
        switch action {
        case .done: dismiss()
        case .cancel: confirmingCancel = true
        case .choose: showingFileImporter = true
        case .retry: perform(retry)
        case .check:
            uploadResult = nil
            retry = .check
            Task { await coordinator.refresh(usingInstalledFirmware: viewModel.firmwareVersion, force: true) }
        case .download:
            uploadResult = nil
            retry = .download
            downloadedAsset = coordinator.selectedAsset
            Task { await coordinator.downloadLatestFirmware() }
        case .install:
            if let downloaded = coordinator.consumeDownloadedFirmwareData() {
                retry = .download
                viewModel.startOTAUpdate(firmwareData: downloaded)
            }
        }
    }

    private func importFirmware(_ result: Result<[URL], Error>) {
        uploadResult = nil
        retry = .choose
        coordinator.handleLocalFirmwareSelection(result: result) { data in
            viewModel.startOTAUpdate(firmwareData: data)
        }
    }
}

private enum FirmwareAction {
    case check, download, install, done, retry, choose, cancel
}

private enum FirmwarePhase: Equatable {
    case checking, current, incomparable, available, downloading(Double), ready(String, String?)
    case installing(Double?, TimeInterval?), finished, failed(String), cancelled
    case disconnected, checkFailed(String?), fileFailed(String, download: Bool)

    var status: (title: String, symbol: String) {
        switch self {
        case .checking: (String(localized: "Checking for updates…"), "arrow.clockwise")
        case .current: (String(localized: "Up to date"), "checkmark.circle")
        case .incomparable: (String(localized: "Check the version"), "questionmark.circle")
        case .available: (String(localized: "Update available"), "arrow.down.circle")
        case .downloading: (String(localized: "Downloading…"), "arrow.down.circle")
        case .ready: (String(localized: "Ready to install"), "checkmark.circle")
        case .installing: (String(localized: "Installing…"), "arrow.up.circle")
        case .finished: (String(localized: "Upload complete"), "checkmark.circle")
        case .failed: (String(localized: "Update failed"), ConnectionState.failed.symbolName)
        case .cancelled: (String(localized: "Update cancelled"), "xmark.circle")
        case .disconnected: (ConnectionState.disconnected.localizedLabel, ConnectionState.disconnected.symbolName)
        case .checkFailed: (String(localized: "Couldn’t check for updates"), ConnectionState.failed.symbolName)
        case .fileFailed(_, let download):
            (download ? String(localized: "Download failed") : String(localized: "Couldn’t open the file"), ConnectionState.failed.symbolName)
        }
    }

    var color: Color {
        switch self {
        case .failed, .cancelled, .checkFailed, .fileFailed: .orange
        default: .secondary
        }
    }

    var waiting: Bool {
        switch self {
        case .checking, .downloading: true
        default: false
        }
    }

    var installing: Bool {
        if case .installing = self { return true }
        return false
    }

    var announcement: String? {
        switch self {
        case .finished, .failed, .cancelled, .checkFailed, .fileFailed: status.title
        default: nil
        }
    }
}

private struct FirmwareScreen: View {
    let phase: FirmwarePhase
    let installed: String
    let latest: String
    let connected: Bool
    var busy = false
    var release: GitHubRelease?
    var asset: GitHubReleaseAsset?
    @Binding var receivesAlpha: Bool
    let perform: (FirmwareAction) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Installed", value: installed)
                    LabeledContent("Latest", value: latest)
                    VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                        Label {
                            Text(verbatim: phase.status.title)
                        } icon: {
                            Image(systemName: phase.status.symbol).foregroundStyle(phase.color)
                        }
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                        details
                    }
                    .padding(.vertical, DesignMetrics.tightSpacing)
                }

                if phase.installing {
                    Button("Cancel Installation", role: .destructive) { perform(.cancel) }
                        .frame(maxWidth: .infinity)
                } else {
                    primaryAction
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                if !phase.installing {
                    Section {
                        Button("Check Again", systemImage: "arrow.clockwise") { perform(.check) }
                        if phase == .current || phase == .incomparable {
                            Button("Download \(latest)", systemImage: "arrow.down.circle") { perform(.download) }
                        }
                        Button("Choose Firmware File", systemImage: "folder") { perform(.choose) }
                            .disabled(!connected)
                    }
                    .disabled(busy || phase.waiting)

                    Section {
                        Toggle("Alpha Firmware", isOn: $receivesAlpha)
                            .disabled(busy || phase.waiting)
                    } footer: {
                        Text("Get early versions before everyone else. They may have problems. To go back, turn this off and download the latest stable version.")
                    }
                }

                Section("Release Notes") {
                    if let release {
                        ReleaseDetails(release: release)
                        if let asset {
                            Text(verbatim: "\(asset.name) (\(ByteCountFormatter.string(fromByteCount: Int64(asset.size), countStyle: .file)))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } else if phase == .checking {
                        Text("Loading release notes…")
                    } else {
                        Text("No firmware release data is available yet.")
                    }
                }
            }
            .readableContentWidth()
            .navigationTitle("Firmware Update")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if phase != .finished {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { perform(.done) }
                            .disabled(phase.installing)
                    }
                }
            }
        }
        .onChange(of: phase.announcement) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }

    @ViewBuilder
    private var primaryAction: some View {
        switch phase {
        case .available: action("Download", .download)
        case .ready: action("Install", .install)
        case .finished: action("Done", .done)
        case .checkFailed, .fileFailed:
            action("Try Again", .retry).disabled(busy)
        case .failed, .cancelled:
            action("Try Again", .retry).disabled(!connected || busy)
        default: EmptyView()
        }
    }

    private func action(_ title: LocalizedStringResource, _ action: FirmwareAction) -> some View {
        Button { perform(action) } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .mainActionStyle()
    }

    @ViewBuilder
    private var details: some View {
        switch phase {
        case .checking: progress(nil)
        case .downloading(let value): progress(value)
        case .ready(let name, let integrity):
            Text(verbatim: name)
            if let integrity { Text(verbatim: integrity).font(.footnote) }
        case .installing(let value, let remaining):
            progress(value)
            if let remaining {
                Text("Estimated remaining: \(formatRemainingTime(remaining))")
            }
            Text("Keep the controller on and nearby.")
        case .finished:
            Text("The controller will finish installing the update and restart.")
        case .failed(let error):
            Text(verbatim: error)
            recovery
        case .cancelled: recovery
        case .fileFailed(let error, _):
            Text(verbatim: error)
        case .checkFailed(let error):
            if let error { Text(verbatim: error) }
        case .incomparable:
            Text("LumiFur can’t tell whether the latest version is newer than yours. Compare them before you download it.")
        case .disconnected:
            Text("Connect your controller to install firmware.")
        default: EmptyView()
        }
    }

    private var recovery: some View {
        Text("Leave the controller on. Reconnect if needed, then try the same firmware again. If the controller still doesn’t respond, turn it off and on.")
            .font(.callout)
    }

    private func progress(_ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .accessibilityLabel(Text(verbatim: phase.status.title))
            if let value {
                Text(value, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            } else {
                Text(0, format: .percent).hidden()
            }
        }
    }

    private func formatRemainingTime(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(Int(seconds.rounded()), 0)
        if totalSeconds < 60 {
            return String(localized: "< 1 min", comment: "Remaining time: less than one minute.")
        }

        let minutes = totalSeconds / 60
        let hours = minutes / 60
        let remainingMinutes = minutes % 60

        // Whole minutes only, so the duration never rounds up.
        let duration = Duration.seconds((hours * 60 + remainingMinutes) * 60)
        if hours > 0 {
            return duration.formatted(
                .units(allowed: [.hours, .minutes], width: .narrow, zeroValueUnits: .show(length: 1))
            )
        }

        return duration.formatted(.units(allowed: [.minutes], width: .narrow))
    }
}

@MainActor
private final class FirmwareUpdateCoordinator: ObservableObject {
    enum FirmwareStatus {
        case upToDate
        case updateAvailable
        case unableToDetermine
    }

    static let unknownVersion = "Unknown"

    @Published private(set) var selectedRelease: GitHubRelease?
    @Published private(set) var selectedAsset: GitHubReleaseAsset?
    @Published private(set) var firmwareStatus: FirmwareStatus = .unableToDetermine
    @Published private(set) var installedVersionDisplay: String = unknownVersion
    @Published private(set) var latestVersionDisplay: String = unknownVersion
    @Published private(set) var isCheckingReleases = false
    @Published private(set) var isDownloading = false
    @Published private(set) var downloadProgress: Double = 0
    @Published private(set) var downloadedFirmwareData: Data?
    @Published private(set) var downloadedAssetName = "firmware.bin"
    @Published private(set) var downloadIntegrityMessage: String?
    @Published private(set) var lastError: String?

    var isBusy: Bool { isCheckingReleases || isDownloading }
    var canDownloadLatest: Bool { selectedRelease != nil && selectedAsset != nil }

    private var releaseViewModel: ReleaseViewModel?
    private var includesAlpha = false
    private let firmwareService = GitHubService(owner: "stef1949", repo: "LumiFur_Controller")

    func attach(releaseViewModel: ReleaseViewModel, includingAlpha: Bool) {
        self.releaseViewModel = releaseViewModel
        includesAlpha = includingAlpha
    }

    /// Offers the right release at once; the list on hand already has both kinds.
    func setIncludesAlpha(_ includesAlpha: Bool, installedFirmware: String) {
        self.includesAlpha = includesAlpha
        if releaseViewModel?.controllerReleases.isEmpty == false { lastError = nil }
        refreshSelection(usingInstalledFirmware: installedFirmware)
    }

    func consumeDownloadedFirmwareData() -> Data? {
        guard let data = downloadedFirmwareData else { return nil }
        downloadedFirmwareData = nil
        return data
    }

    func refresh(usingInstalledFirmware installedVersion: String, force: Bool = false) async {
        guard let releaseViewModel else { return }

        isCheckingReleases = true
        lastError = nil
        defer { isCheckingReleases = false }

        if force || releaseViewModel.controllerReleases.isEmpty {
            await releaseViewModel.loadControllerReleases()
        }

        if let fetchError = releaseViewModel.controllerReleaseError {
            lastError = fetchError.localizedDescription
        }

        refreshSelection(usingInstalledFirmware: installedVersion)
    }

    func refreshSelection(usingInstalledFirmware installedVersion: String) {
        updateInstalledVersion(installedVersion)

        let releases = releaseViewModel?.controllerReleases ?? []
        selectedRelease = releases.latestFirmware(includingAlpha: includesAlpha)

        selectedAsset = selectedRelease?.preferredFirmwareAsset
        latestVersionDisplay = selectedRelease
            .flatMap { SemanticVersion.parse($0.tagName)?.displayString }
            ?? selectedRelease?.tagName
            ?? Self.unknownVersion

        evaluateFirmwareStatus()

        if selectedRelease != nil, selectedAsset == nil {
            lastError = String(localized: "No suitable OTA firmware binary was found in the latest release assets.")
        }
    }

    func updateInstalledVersion(_ installedVersion: String) {
        let parsed = SemanticVersion.parse(installedVersion)
        installedVersionDisplay = parsed?.displayString ?? normalizeVersionDisplay(installedVersion)
        evaluateFirmwareStatus()
    }

    func downloadLatestFirmware() async {
        guard let asset = selectedAsset else {
            lastError = String(localized: "No downloadable firmware asset is available.")
            return
        }

        isDownloading = true
        downloadProgress = 0
        downloadIntegrityMessage = nil
        lastError = nil
        defer { isDownloading = false }

        do {
            let data = try await firmwareService.downloadAssetData(asset) { progress in
                Task { @MainActor [weak self = self] in
                    self?.downloadProgress = progress
                }
            }

            guard !data.isEmpty else {
                lastError = String(localized: "Downloaded firmware file is empty.")
                downloadedFirmwareData = nil
                return
            }

            downloadedFirmwareData = data
            downloadedAssetName = asset.name
            // A file that doesn't match has already been refused by the download.
            downloadIntegrityMessage = asset.expectedSHA256Digest.map {
                String(localized: "Checksum verified against \(String($0.prefix(12)))…", comment: "The argument is the start of a SHA-256 checksum.")
            }
        } catch let error as NetworkError {
            lastError = error.localizedDescription
            downloadedFirmwareData = nil
            downloadIntegrityMessage = nil
        } catch {
            lastError = error.localizedDescription
            downloadedFirmwareData = nil
            downloadIntegrityMessage = nil
        }
    }

    func handleLocalFirmwareSelection(
        result: Result<[URL], Error>,
        onReady: (Data) -> Void
    ) {
        do {
            guard let selectedFile = try result.get().first else { return }
            guard selectedFile.startAccessingSecurityScopedResource() else {
                lastError = String(localized: "Cannot access selected file (security scope denied).")
                return
            }
            defer { selectedFile.stopAccessingSecurityScopedResource() }

            let firmwareData = try Data(contentsOf: selectedFile)
            guard !firmwareData.isEmpty else {
                lastError = String(localized: "Selected firmware file is empty.")
                return
            }

            downloadedFirmwareData = firmwareData
            downloadedAssetName = selectedFile.lastPathComponent
            lastError = nil
            onReady(firmwareData)
            downloadedFirmwareData = nil
        } catch {
            lastError = String(localized: "Failed to load firmware: \(error.localizedDescription)")
            downloadIntegrityMessage = nil
        }
    }

    private func evaluateFirmwareStatus() {
        guard let latest = selectedRelease?.semanticVersion else {
            firmwareStatus = .unableToDetermine
            return
        }

        guard let installed = SemanticVersion.parse(installedVersionDisplay) else {
            firmwareStatus = .unableToDetermine
            return
        }

        firmwareStatus = installed < latest ? .updateAvailable : .upToDate
    }

    private func normalizeVersionDisplay(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "N/A" || trimmed == "--" {
            return Self.unknownVersion
        }
        return trimmed
    }
}

#if DEBUG
@MainActor
private func firmwarePreview(_ phase: FirmwarePhase) -> some View {
    FirmwareScreen(
        phase: phase,
        installed: "2.1.0",
        latest: phase == .current ? "2.1.0" : "2.2.0",
        connected: phase != .disconnected,
        receivesAlpha: .constant(false),
        perform: { _ in }
    )
}

#Preview("Checking") { firmwarePreview(.checking) }
#Preview("Up to date") { firmwarePreview(.current) }
#Preview("Can't compare") { firmwarePreview(.incomparable) }
#Preview("Available") { firmwarePreview(.available) }
#Preview("Downloading") { firmwarePreview(.downloading(0.42)) }
#Preview("Ready") { firmwarePreview(.ready("firmware.bin", nil)) }
#Preview("Preparing") { firmwarePreview(.installing(nil, nil)) }
#Preview("Installing") { firmwarePreview(.installing(0.63, 95)) }
#Preview("Finished") { firmwarePreview(.finished) }
#Preview("Failed") { firmwarePreview(.failed(URLError(.timedOut).localizedDescription)) }
#Preview("Cancelled") { firmwarePreview(.cancelled) }
#Preview("Disconnected") { firmwarePreview(.disconnected) }
#Preview("Check failed") { firmwarePreview(.checkFailed(URLError(.notConnectedToInternet).localizedDescription)) }
#endif
