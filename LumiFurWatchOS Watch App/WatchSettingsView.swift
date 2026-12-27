import SwiftUI

struct WatchSettingsView: View {
    @EnvironmentObject private var model: WatchConnectivityManager
    @AppStorage("wristFlickEnabled") private var wristFlickEnabled = false

    var body: some View {
        List {
            if !model.sessionStatus.isReachable {
                Text("Open LumiFur on the paired iPhone and try again.")
                    .font(.footnote)
            } else if !model.controllerState.isConnected {
                Text("Connect the controller to edit controller settings.")
                    .font(.footnote)
            }

            Section {
                setting(.autoBrightness, \.autoBrightness, model.setAutoBrightness)
                setting(.mawBrightnessOverride, \.mouthBrightnessOverrideEnabled, model.setmouthBrightnessOverride)
                    .disabled(!model.configuration.autoBrightness)
                setting(.accelerometer, \.accelerometerEnabled, model.setAccelerometerEnabled)
                setting(.sleepMode, \.sleepModeEnabled, model.setSleepModeEnabled)
                setting(.auroraMode, \.auroraModeEnabled, model.setAuroraModeEnabled)
            } header: {
                Text("Controller")
            } footer: {
                if model.controllerState.isConnected && !model.configuration.autoBrightness {
                    Text("Turn on Auto-Brightness to override maw brightness.")
                }
            }
            .disabled(!model.canControlController)

            Section {
                toggle("Wrist Flick", symbol: "applewatch", isOn: $wristFlickEnabled)
            } header: {
                Text("Watch")
            } footer: {
                Text("On the Faces screen, flick your wrist left or right to change faces.")
            }
        }
        .navigationTitle(WatchDestination.settings.title)
        .task { model.refresh() }
    }

    private func setting(
        _ setting: ControllerSetting,
        _ key: KeyPath<AccessoryConfiguration, Bool>,
        _ update: @escaping (Bool) -> Void
    ) -> some View {
        toggle(setting.title, symbol: setting.systemImage, isOn: Binding(
            get: { model.configuration[keyPath: key] },
            set: { update($0) }
        ))
    }

    private func toggle(_ title: LocalizedStringResource, symbol: String, isOn: Binding<Bool>) -> some View {
        ViewThatFits(in: .horizontal) {
            Toggle(isOn: isOn) {
                Label { Text(title) } icon: { Image(systemName: symbol) }
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                Toggle(isOn: isOn) {
                    Image(systemName: symbol)
                }
                .accessibilityLabel(Text(title))
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
        .tint(.green) // Switches are green on every platform.
        .padding(.vertical, DesignMetrics.tightSpacing)
        .frame(minHeight: 44)
    }
}
