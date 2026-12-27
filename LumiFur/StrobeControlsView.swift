//
//  StrobeControlsView.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 02/03/2026.
//

import SwiftUI

// MARK: - StrobeControlsView

/// Popover content for editing strobe settings.
struct StrobeControlsView: View {
    @ObservedObject var bleModel: AccessoryViewModel
    let onDone: (() -> Void)?

    init(bleModel: AccessoryViewModel, onDone: (() -> Void)? = nil) {
        self.bleModel = bleModel
        self.onDone = onDone
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            controls.fixedSize(horizontal: false, vertical: true)
            ScrollView { controls }
        }
        .frame(maxWidth: DesignMetrics.readableWidth)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
            Text("Strobe")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            row(Text("Enabled")) {
                Toggle("Enabled", isOn: enabledBinding)
            }
            row(Text("Colour")) {
                ColorPicker("Colour", selection: colorBinding, supportsOpacity: false)
            }
            .disabled(!bleModel.strobeEnabled)

            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                let duration = Text("\(bleModel.strobeCycleMs) ms")
                HStack {
                    Text("Cycle", comment: "Length of a strobe flash cycle in milliseconds.")
                    Spacer()
                    duration.monospacedDigit().foregroundStyle(.secondary)
                }
                .accessibilityHidden(true)
                Slider(value: cycleBinding, in: 20...2000) { Text("Cycle") }
                    .labelsHidden()
                    .accessibilityValue(duration)
                    .frame(minHeight: DesignMetrics.targetSize)
                    .disabled(!bleModel.strobeEnabled)
                Text("Shorter cycles make the strobe flash faster.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let onDone {
                Button(action: onDone) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .mainActionStyle()
            }
        }
        .padding(DesignMetrics.groupSpacing)
    }

    /// Keeps the control at the trailing edge; outside a form, the Mac puts it right after its label.
    private func row(_ label: Text, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            label.accessibilityHidden(true)
            Spacer()
            control().labelsHidden()
        }
        .frame(minHeight: DesignMetrics.targetSize)
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { bleModel.strobeEnabled },
            set: { push(enabled: $0) }
        )
    }

    private var colorBinding: Binding<Color> {
        Binding(
            get: { bleModel.strobeColor },
            set: { push(color: $0) }
        )
    }

    private var cycleBinding: Binding<Double> {
        Binding(
            get: { Double(bleModel.strobeCycleMs) },
            set: { push(cycleMs: UInt16($0.rounded())) }
        )
    }

    private func push(enabled: Bool? = nil, color: Color? = nil, cycleMs: UInt16? = nil) {
        bleModel.setStrobeSettings(
            enabled: enabled ?? bleModel.strobeEnabled,
            color: color ?? bleModel.strobeColor,
            cycleMs: cycleMs ?? bleModel.strobeCycleMs
        )
    }
}
