import Testing
@testable import LumiFur
import CoreBluetooth
import Foundation

@Suite("AccessoryViewModel - Logic Tests")
struct AccessoryViewModelLogicTests {
    @MainActor
    private func makeViewModel(testName: String = #function) -> AccessoryViewModel {
        let suiteName = "com.richies3d.LumiFur.tests.\(testName)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = StoredPeripheralStore(defaults: defaults)
        return AccessoryViewModel(client: BLEClient(), store: store, defaults: defaults)
    }

    @Test("Zero lux has a distinct publication bucket")
    @MainActor
    func testLuxZeroBucket() {
        let vm = makeViewModel()

        #expect(vm.luxBucket(for: 0) != vm.luxBucket(for: 1))
        #expect(vm.luxBucket(for: 0) != vm.luxBucket(for: 4))
        #expect(vm.luxBucket(for: 1) == 0)
    }

    @Test("Lux keeps nearby large readings in the same publication bucket")
    @MainActor
    func testLuxSameBucketReadings() {
        let vm = makeViewModel()

        #expect(vm.luxBucket(for: 2000) == vm.luxBucket(for: 2010))
        #expect(vm.luxBucket(for: 2000) == 21)
    }

    @Test("Lux parser decodes little-endian readings", arguments: [UInt16(0), 1, 4, 2000, 65535])
    func testLuxParser(value: UInt16) {
        let data = Data([UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)])
        #expect(AccessoryNotificationParser.lux(from: data) == value)
    }

    @Test("Accessory settings encoding produces correct payload")
    @MainActor
    func testEncodedAccessorySettingsPayload() throws {
        let vm = makeViewModel()
        let data = vm.encodedAccessorySettingsPayload(
            autoBrightness: true,
            staticColorEnabled: false,
            mouthBrightnessOverrideEnabled: false,
            accelerometerEnabled: false,
            sleepModeEnabled: true,
            auroraModeEnabled: false,
            disableBleIndicatorLight: true,
            disableBleStatusIcon: false,
            waveshareBrightnessBoost: true,
            matrixRainInsteadOfPlasma: true,
            boopMode: 3
        )
        // Order: autoBrightness, accelerometer, sleep, aurora, staticColor, mouthOverride,
        // bleIndicator, statusIcon, boost, matrixRain, boopMode.
        #expect(data == Data([1, 0, 1, 0, 0, 0, 1, 0, 1, 1, 3]), "Payload should include all eleven settings bytes in wire order")
    }
    
    @Test("Saving and loading StoredPeripheral roundtrips")
    @MainActor
    func testStoredPeripheralPersistence() throws {
        let vm = makeViewModel()
        let testDevices = [StoredPeripheral(id: "UUID-1234", name: "TestDevice")]
        vm.saveStoredPeripherals(testDevices)
        let loaded = vm.loadStoredPeripherals()
        #expect(loaded == testDevices, "Loaded devices should match saved devices.")
    }

    @Test("Deleting StoredPeripheral updates persisted devices")
    @MainActor
    func testDeleteStoredPeripheralPersistence() throws {
        let vm = makeViewModel()
        let firstDevice = StoredPeripheral(id: "UUID-1234", name: "TestDevice")
        let secondDevice = StoredPeripheral(id: "UUID-5678", name: "OtherDevice")

        vm.saveStoredPeripherals([firstDevice, secondDevice])
        vm.deleteStoredPeripheral(firstDevice)

        #expect(vm.previouslyConnectedDevices == [secondDevice])
        #expect(vm.loadStoredPeripherals() == [secondDevice])
    }

    @Test("Deleting last connected StoredPeripheral clears remote reconnect target")
    @MainActor
    func testDeleteStoredPeripheralClearsLastConnectedPeripheral() throws {
        let suiteName = "com.richies3d.LumiFur.tests.\(#function)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = StoredPeripheralStore(defaults: defaults)
        let device = StoredPeripheral(id: "39F13A98-47D1-46B7-9F2D-8699A03C577C", name: "TestDevice")

        store.save([device])
        store.setLastConnectedPeripheralUUID(device.id)

        let vm = AccessoryViewModel(client: BLEClient(), store: store, defaults: defaults)
        vm.deleteStoredPeripheral(device)

        let reloadedVM = AccessoryViewModel(client: BLEClient(), store: store, defaults: defaults)
        #expect(reloadedVM.attemptRemoteConnect() == "Scanning for LumiFur controllers.")
    }

    @Test("setView ignores invalid values and does not update selectedView")
    @MainActor
    func testSetViewValidation() throws {
        let vm = makeViewModel()
        let original = vm.selectedView
        _ = vm.setView(0) // Below valid range
        #expect(vm.selectedView == original)
        _ = vm.setView(51) // Above valid range
        #expect(vm.selectedView == original)
        _ = vm.setView(original) // Same as current
        #expect(vm.selectedView == original)
    }

    @Test("Dashboard state distinguishes recovery and connected states")
    func testDashboardStateMapping() {
        #expect(
            DashboardState(
                connectionState: .disconnected,
                bluetoothState: .poweredOn
            ) == .disconnected
        )
        #expect(
            DashboardState(
                connectionState: .connected,
                bluetoothState: .poweredOn
            ) == .connected
        )
        #expect(
            DashboardState(
                connectionState: .disconnected,
                bluetoothState: .unauthorized
            ) == .permissionDenied
        )
        #expect(
            DashboardState(
                connectionState: .disconnected,
                bluetoothState: .poweredOff
            ) == .bluetoothOff
        )
        #expect(
            DashboardState(
                connectionState: .failed,
                bluetoothState: .poweredOn,
                errorMessage: "Controller is out of range."
            ) == .failed(message: "Controller is out of range.")
        )
    }

    @Test("Only a connected dashboard allows controller actions")
    func testDashboardActionAvailability() {
        #expect(DashboardState.connected.allowsControllerActions)
        #expect(!DashboardState.disconnected.allowsControllerActions)
        #expect(!DashboardState.scanning.allowsControllerActions)
        #expect(!DashboardState.permissionDenied.allowsControllerActions)
        #expect(!DashboardState.failed(message: "No controller").allowsControllerActions)
    }

    @Test("Reconnecting ignores every controller but the chosen one")
    func testReconnectTarget() {
        let chosen = UUID(), lastUsed = UUID()
        #expect(AccessoryViewModel.isReconnectTarget(chosen, state: .reconnecting, target: chosen.uuidString))
        #expect(!AccessoryViewModel.isReconnectTarget(lastUsed, state: .reconnecting, target: chosen.uuidString))
        #expect(!AccessoryViewModel.isReconnectTarget(chosen, state: .scanning, target: chosen.uuidString))
        #expect(!AccessoryViewModel.isReconnectTarget(chosen, state: .reconnecting, target: nil))
    }

    @Test("The Watch and widgets get the chosen temperature unit, and older data still opens")
    @MainActor
    func testTemperatureUnitIsShared() throws {
        let vm = makeViewModel()
        #expect(vm.currentWatchSnapshot().temperatureUnit == .celsius)

        UserDefaults(suiteName: "com.richies3d.LumiFur.tests.\(#function)")!
            .set(TempUnit.fahrenheit.rawValue, forKey: TempUnit.storageKey)
        #expect(vm.currentWatchSnapshot().temperatureUnit == .fahrenheit)
        #expect(vm.currentWidgetSnapshot().temperatureUnit == .fahrenheit)

        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(vm.currentWatchSnapshot())) as? [String: Any])
        #expect(old.removeValue(forKey: "temperatureUnit") != nil)
        let decoded = try JSONDecoder().decode(WatchStateSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.temperatureUnit == nil)
    }

    @Test("Inline connection feedback can be dismissed")
    @MainActor
    func testClearFeedback() {
        let vm = makeViewModel()
        vm.errorMessage = "Controller is unavailable."
        vm.showError = true

        #expect(vm.hasInlineFeedback)

        vm.clearFeedback()

        #expect(!vm.hasInlineFeedback)
        #expect(vm.errorMessage.isEmpty)
        #expect(!vm.showError)
    }
}

@Suite("Scroll message length")
struct ScrollMessageLengthTests {
    /// The text the visor receives: everything after the 0x01 command byte.
    private func sentText(_ text: String) -> String? {
        let packet = AccessoryCommandEncoder.scrollText(text)
        #expect(packet.first == 0x01)
        #expect(packet.count <= 1 + 63)
        return String(data: packet.dropFirst(), encoding: .utf8)
    }

    @Test("Messages that fit are sent byte for byte", arguments: [
        "", "Hi", "Grüße!", "C’est l’été", "👩‍👩‍👧 e\u{301}", String(repeating: "a", count: 62), String(repeating: "a", count: 63)
    ])
    func testShortMessagesAreUnchanged(text: String) {
        #expect(AccessoryCommandEncoder.scrollText(text) == Data([0x01]) + Data(text.utf8))
        #expect(!ScrollMessageLimit.isTooLong(text))
    }

    @Test("Empty text sends only the command byte")
    func testEmptyMessage() {
        #expect(AccessoryCommandEncoder.scrollText("") == Data([0x01]))
        #expect(ScrollMessageLimit.freeShare(for: "") == 1)
    }

    @Test("The limit is 63 bytes")
    func testLimit() {
        let full = String(repeating: "a", count: 63)
        #expect(sentText(full) == full)
        #expect(!ScrollMessageLimit.isTooLong(full))
        #expect(ScrollMessageLimit.freeShare(for: full) == 0)

        #expect(sentText(full + "b") == full)
        #expect(ScrollMessageLimit.isTooLong(full + "b"))
        #expect(ScrollMessageLimit.freeShare(for: full + "b") == 0)
    }

    @Test("A character that crosses the limit is left out whole", arguments: [
        "ü", "’", "🦊", "e\u{301}", "👩‍👩‍👧", "🏳️‍🌈", "🇩🇪"
    ])
    func testCharacterCrossingLimit(character: String) {
        // From one byte that fits to all but one byte.
        for fittingBytes in 1..<character.utf8.count {
            let start = String(repeating: "a", count: 63 - fittingBytes)
            #expect(sentText(start + character + "z") == start)
            #expect(ScrollMessageLimit.isTooLong(start + character))
        }
        let start = String(repeating: "a", count: 63 - character.utf8.count)
        #expect(sentText(start + character + "z") == start + character)
    }

    @Test("A long accented message survives the echo from the visor")
    func testLongAccentedMessageRoundTrip() {
        // The 63rd byte is the first half of an "ü".
        let message = String(repeating: "ü", count: 40)
        let echo = AccessoryCommandEncoder.scrollText(message).dropFirst()
        let parsed = AccessoryNotificationParser.scrollText(from: Data(echo))
        #expect(!parsed.isEmpty)
        #expect(parsed == String(repeating: "ü", count: 31))
    }
}

@Suite("Scroll speed")
struct ScrollSpeedTests {
    @Test("Speeds are sent unchanged in a two-byte packet", arguments: [UInt8(1), 4, 37, 105, 240, 255])
    func testSpeedIsUnchanged(speed: UInt8) {
        #expect(AccessoryCommandEncoder.scrollSpeed(speed) == Data([0x02, speed]))
    }

    @Test("Zero becomes 1")
    func testZeroSpeed() {
        #expect(AccessoryCommandEncoder.scrollSpeed(0) == Data([0x02, 1]))
    }

    @Test("Speed buttons 1 to 4 go from slowest to fastest", arguments: zip(1...4, [UInt8(240), 105, 37, 4]))
    @MainActor
    func testButtonValues(position: Int, value: UInt8) {
        #expect(CustomMessageSection.speeds.count == 4)
        #expect(CustomMessageSection.speeds[position - 1] == value)
        #expect(AccessoryCommandEncoder.scrollSpeed(value) == Data([0x02, value]))
    }

    @Test func controllerUpdateErrorsAreToldApartFromAborts() {
        let error = AccessoryNotificationParser.otaResponse(from: Data([0xFF, 0x02]))
        let aborted = AccessoryNotificationParser.otaResponse(from: Data([0x04, 0x00]))
        let complete = AccessoryNotificationParser.otaResponse(from: Data([0x03, 0x00]))

        #expect(error?.isError == true)
        #expect(aborted?.isError == false)
        #expect(complete?.isError == false)
    }
}

@Suite("Shared app group")
struct SharedAppGroupTests {
    /// The app groups a built program was signed with, read from the program file itself.
    private func appGroups(ofExecutableIn bundle: Bundle) throws -> [String] {
        let program = try Data(contentsOf: #require(bundle.executableURL))
        let key = try #require(program.range(of: Data("<key>com.apple.security.application-groups</key>".utf8)))
        let start = try #require(program.range(of: Data("<?xml".utf8), options: .backwards, in: 0..<key.lowerBound))
        let end = try #require(program.range(of: Data("</plist>".utf8), in: key.upperBound..<program.count))
        let plist = try PropertyListSerialization.propertyList(
            from: program.subdata(in: start.lowerBound..<end.upperBound),
            format: nil
        )
        let entitlements = try #require(plist as? [String: Any])
        return try #require(entitlements["com.apple.security.application-groups"] as? [String])
    }

    @Test("The app is signed for the shared suite")
    func testAppEntitlement() throws {
        #expect(try appGroups(ofExecutableIn: .main).contains(SharedDataKeys.suiteName))
    }

    @Test("The widget is signed for the shared suite")
    func testWidgetEntitlement() throws {
        let plugIns = try #require(Bundle.main.builtInPlugInsURL)
        let widgets = try FileManager.default.contentsOfDirectory(at: plugIns, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "appex" }
        let widget = try #require(widgets.first.flatMap(Bundle.init(url:)))
        #expect(try appGroups(ofExecutableIn: widget).contains(SharedDataKeys.suiteName))
    }

    @Test("A saved snapshot can be read by a second store")
    func testSnapshotIsShared() throws {
        let suiteName = "com.richies3d.LumiFur.tests.\(#function)"
        let writer = try #require(UserDefaults(suiteName: suiteName))
        let reader = try #require(UserDefaults(suiteName: suiteName))
        writer.removePersistentDomain(forName: suiteName)
        defer { writer.removePersistentDomain(forName: suiteName) }

        var snapshot = WidgetSnapshot.placeholder
        snapshot.selectedView = 7
        snapshot.controllerName = "Test"
        WidgetSnapshotStore(defaults: writer).saveSnapshot(snapshot)

        #expect(WidgetSnapshotStore(defaults: reader).loadSnapshot() == snapshot)
    }
}

@Suite("Widget commands")
struct WidgetCommandTests {
    @MainActor
    private func makeViewModel(
        commandAge: TimeInterval,
        testName: String = #function
    ) throws -> (AccessoryViewModel, WidgetSnapshotStore) {
        let suiteName = "com.richies3d.LumiFur.tests.\(testName)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        let commands = WidgetSnapshotStore(defaults: defaults)
        commands.savePendingCommand(
            PendingWidgetCommand(id: UUID(), createdAt: .now - commandAge, kind: .setView, selectedView: 5)
        )
        let vm = AccessoryViewModel(
            client: BLEClient(),
            store: StoredPeripheralStore(defaults: defaults),
            defaults: defaults,
            widgetSnapshotStore: commands
        )
        return (vm, commands)
    }

    @Test("An old command is dropped, connected or not", arguments: [ConnectionState.disconnected, .connected])
    @MainActor
    func testOldCommand(state: ConnectionState) throws {
        let (vm, commands) = try makeViewModel(commandAge: 3600, testName: "old-\(state.rawValue)")
        vm.connectionState = state
        vm.processPendingWidgetCommandIfNeeded()

        #expect(commands.loadPendingCommand() == nil)
        #expect(vm.selectedView == 1)
        #expect(!vm.showError)
    }

    @Test("A new command waits quietly until the visor is ready", arguments: [ConnectionState.disconnected, .connected])
    @MainActor
    func testNewCommandWaits(state: ConnectionState) throws {
        // No visor is attached, so "connected" here is the moment before it can take a view.
        let (vm, commands) = try makeViewModel(commandAge: 0, testName: "new-\(state.rawValue)")
        vm.connectionState = state
        vm.processPendingWidgetCommandIfNeeded()

        #expect(commands.loadPendingCommand()?.selectedView == 5)
        #expect(vm.selectedView == 1)
        #expect(!vm.showError)
    }

    @Test("The app checks for a command as soon as one is saved")
    @MainActor
    func testSavedCommandIsNoticed() async throws {
        // An old command is used because it is cleared without a visor.
        let (vm, commands) = try makeViewModel(commandAge: 3600)
        NotificationCenter.default.post(name: .widgetCommandSaved, object: nil)
        for _ in 0..<100 where commands.loadPendingCommand() != nil {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(commands.loadPendingCommand() == nil)
        withExtendedLifetime(vm) {}
    }

    @Test("Next View runs in the app and saves a command")
    @MainActor
    func testNextViewIntent() async throws {
        let commands = WidgetSnapshotStore()
        commands.clearPendingCommand()
        defer { commands.clearPendingCommand() }

        let result = try await ChangeLumiFurViewIntent().perform()

        #expect(ChangeLumiFurViewIntent.openAppWhenRun)
        #expect(commands.loadPendingCommand()?.selectedView == result.value)
    }
}
