//
//  QuickControlsView.swift
//  LumiFur
//
//  The settings people change while wearing the suit. A sheet on iPhone, a side panel on
//  iPad and Mac.
//

import SwiftUI

struct QuickControlsView: View {
    @ObservedObject var bleModel: AccessoryViewModel
    /// Text that hasn't been sent. Nil while the field just shows the controller's message.
    @Binding var messageDraft: String?
    /// Set when it's shown as a sheet, which needs a way to close it.
    var onClose: (() -> Void)?

    var body: some View {
        let form = QuickControlsForm(
            bleModel: bleModel,
            values: .init(
                autoBrightness: bleModel.autoBrightness,
                auroraMode: bleModel.auroraModeEnabled,
                accelerometer: bleModel.accelerometerEnabled,
                sleepMode: bleModel.sleepModeEnabled,
                message: bleModel.customMessage,
                messageDraft: messageDraft
            ),
            messageDraft: $messageDraft,
            showsHeading: onClose == nil
        )
        .equatable()

        if let onClose {
            NavigationStack {
                form
                    .navigationTitle("Quick Controls")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done", action: onClose)
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            // Opaque, so the switches stay easy to read in bright light with face tiles behind them.
            .presentationBackground(Color(uiColor: .systemGroupedBackground))
        } else {
            form
        }
    }
}

/// Redraws only when one of its own values changes, not with every sensor reading.
private struct QuickControlsForm: View, Equatable {
    struct Values: Equatable {
        let autoBrightness: Bool
        let auroraMode: Bool
        let accelerometer: Bool
        let sleepMode: Bool
        let message: String
        let messageDraft: String?
    }

    let bleModel: AccessoryViewModel
    let values: Values
    @Binding var messageDraft: String?
    let showsHeading: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.values == rhs.values && lhs.showsHeading == rhs.showsHeading
    }

    var body: some View {
        Form {
            Section {
                toggle(.autoBrightness, isOn: values.autoBrightness, \.autoBrightness)
                toggle(.auroraMode, isOn: values.auroraMode, \.auroraModeEnabled)
                toggle(.accelerometer, isOn: values.accelerometer, \.accelerometerEnabled)
                toggle(.sleepMode, isOn: values.sleepMode, \.sleepModeEnabled)
            } header: {
                if showsHeading { Text("Quick Controls") }
            }
            .listRowBackground(rowBackground)

            CustomMessageSection(bleModel: bleModel, message: values.message, draft: $messageDraft)
                .listRowBackground(rowBackground)
        }
        // The side panel's own see-through grey made the cards darker than the panel and hard to read.
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var rowBackground: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    private func toggle(
        _ setting: ControllerSetting,
        isOn: Bool,
        _ keyPath: ReferenceWritableKeyPath<AccessoryViewModel, Bool>
    ) -> some View {
        Toggle(isOn: Binding(
            get: { isOn },
            set: { newValue in
                bleModel[keyPath: keyPath] = newValue
                bleModel.writeConfigToCharacteristic()
            }
        )) {
            SettingsLabel(setting)
        }
    }
}

/// Text that scrolls across the visor. Nothing is sent until Send or Clear is used.
struct CustomMessageSection: View {
    let bleModel: AccessoryViewModel
    /// The message on the controller now.
    let message: String

    @Binding var draft: String?

    private var text: String { draft ?? message }

    /// The value each speed button sends, from button 1 (slowest) to button 4 (fastest).
    /// The visor uses the value as a delay, so a lower value scrolls faster.
    /// Each button is about twice as fast as the one before: about 127, 63, 31 and 16 ms per pixel step.
    /// Button 4 is the visor's factory default.
    static let speeds: [UInt8] = [240, 105, 37, 4]

    private var isBlank: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Section {
            // The line is above the field because the system only scrolls the field itself clear of the
            // keyboard. Below it, the keyboard hides the line on small iPhones.
            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                spaceLeft
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextField("Message", text: Binding(get: { text }, set: { draft = $0 }), prompt: Text("Type…"))
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit(send)
            }

            HStack {
                Button(role: .destructive, action: clear) {
                    Text("Clear")
                        .frame(minWidth: DesignMetrics.targetSize, minHeight: DesignMetrics.targetSize, alignment: .leading)
                        .contentShape(Rectangle())
                }
                    .disabled(text.isEmpty && message.isEmpty)
                Spacer()
                Button(action: send) {
                    Text("Send")
                        .fontWeight(.semibold)
                        .frame(minWidth: DesignMetrics.targetSize, minHeight: DesignMetrics.targetSize, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                    .disabled(isBlank)
            }
            .buttonStyle(.borderless)
            #if !targetEnvironment(macCatalyst)
            .padding(.vertical, -10) // The buttons fill the height of the row.
            #endif

            VStack(alignment: .leading, spacing: 8) {
                Text("Speed")
                    .accessibilityHidden(true)
                speedButtons
            }
            .padding(.vertical, DesignMetrics.tallRowPadding)
        } header: {
            Text("Custom Message")
        }
        .onChange(of: message) { old, new in
            // Follow a change made elsewhere, but keep text someone is still typing.
            if draft == old || draft == new { draft = nil }
        }
    }

    private func send() {
        guard !isBlank else { return }
        bleModel.sendScrollText(text)
    }

    private func clear() {
        draft = ""
        bleModel.sendScrollText("")
    }

    private var speedButtons: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                ForEach(1...Self.speeds.count, id: \.self) { position in
                    Button {
                        bleModel.sendScrollSpeed(Self.speeds[position - 1])
                    } label: {
                        Text(position, format: .number)
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.bordered)
                    .tint(.appAccent) // The untinted fill disappears on a card in the side panel.
                    .accessibilityLabel(speedLabel(position: position))
                }
            }
            HStack {
                Text("Slow", comment: "Under the first message speed button. One short word.")
                Spacer()
                Text("Fast", comment: "Under the last message speed button. One short word.")
            }
            .font(.caption)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Speed"))
    }

    private func speedLabel(position: Int) -> Text {
        switch position {
        case 1:
            Text("Speed 1 of 4, slowest", comment: "VoiceOver label of the first message speed button.")
        case Self.speeds.count:
            Text("Speed 4 of 4, fastest", comment: "VoiceOver label of the last message speed button.")
        default:
            Text("Speed \(position) of 4", comment: "VoiceOver label of the middle message speed buttons. The argument is 2 or 3.")
        }
    }

    private static let tooLongText = LocalizedStringResource(
        "Too long. The end won't be sent.",
        comment: "Warning above the custom message field, also read out once by VoiceOver. The visor gets only the start of the message. One line."
    )

    /// How much space is left in the custom message. Shown as a percentage because the limit
    /// is in bytes, so it does not match a number of letters.
    private var spaceLeft: some View {
        let isTooLong = ScrollMessageLimit.isTooLong(text)
        return Group {
            if isTooLong {
                Label {
                    Text(Self.tooLongText)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } else {
                Text(
                    "Space left: \(ScrollMessageLimit.freeShare(for: text), format: .percent)",
                    comment: "Above the custom message field: how much more text fits. The argument is a percentage, such as 40%. One line."
                )
            }
        }
        .onChange(of: isTooLong) { _, isTooLong in
            // Announce the limit once when it is passed, not on every keystroke.
            guard isTooLong else { return }
            var announcement = AttributedString(localized: Self.tooLongText)
            announcement.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(announcement).post()
        }
    }
}
