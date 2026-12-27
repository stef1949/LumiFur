//
//  ControllerStatusCard.swift
//  LumiFur
//
//  The connected controller at a glance. Opening it shows the temperature chart.
//

import SwiftUI

struct ControllerSummary: Equatable {
    let name: String
    let state: ConnectionState
    let rssi: Int
    let lux: Int
    /// Already formatted in the chosen unit. Nil until the controller sends a reading.
    let temperature: String?
}

struct ControllerStatusCard<Chart: View>: View {
    let summary: ControllerSummary
    @Binding var showsDetails: Bool
    @ViewBuilder let chart: () -> Chart

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("rssiMonitoringEnabled") private var showsExactSignal = false

    var body: some View {
        VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy) { showsDetails.toggle() }
            } label: {
                StatusCardHeader(summary: summary, showsDetails: showsDetails)
                    .equatable()
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(showsDetails ? Text("Expanded") : Text("Collapsed"))
            .accessibilityHint(showsDetails ? Text("Collapses the chart") : Text("Expands the chart"))

            if showsDetails {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Temperature")
                        .font(.subheadline.weight(.semibold))
                    chart()
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cardBackground()
    }

    private var accessibilityLabel: Text {
        var parts = [summary.name, summary.state.localizedLabel]
        if let temperature = summary.temperature {
            parts.append(String(localized: "Temperature \(temperature)", comment: "Read by VoiceOver. The argument is a formatted temperature, such as 24 °C."))
        }
        parts.append(String(localized: "Light \(Reading.light(lux: summary.lux))", comment: "Ambient light, read by VoiceOver. The argument is a formatted value, such as 120 lx."))
        parts.append(SignalLevel(rssi: summary.rssi).spokenLabel)
        if showsExactSignal { parts.append("\(summary.rssi.formatted()) dBm") }
        return Text(verbatim: parts.joined(separator: ", "))
    }
}

private struct StatusCardHeader: View, Equatable {
    let summary: ControllerSummary
    let showsDetails: Bool

    @AppStorage("rssiMonitoringEnabled") private var showsExactSignal = false
    /// The symbols differ in width. One column keeps the values in line when they're stacked.
    @ScaledMetric(relativeTo: .subheadline) private var symbolWidth: CGFloat = 20

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.summary == rhs.summary && lhs.showsDetails == rhs.showsDetails
    }

    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("StatusCardHeader")

        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                identity
                Spacer(minLength: 8)
                HStack(spacing: 16) { readings }
                chevron
            }
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                HStack(spacing: 16) {
                    identity
                    Spacer(minLength: 8)
                    chevron
                }
                HStack(spacing: 20) { readings }
            }
            // The largest text sizes.
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                statusSymbol
                names
                readings
                chevron
            }
        }
    }

    private var identity: some View {
        HStack(spacing: 12) {
            statusSymbol
            names
        }
    }

    private var statusSymbol: some View {
        ConnectionStatusSymbol(state: summary.state)
            .font(.title)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: summary.name)
                .font(.headline)
            Text(verbatim: summary.state.localizedLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var readings: some View {
        if let temperature = summary.temperature {
            reading(temperature, systemImage: Reading.temperatureSymbol)
        }
        reading(Reading.light(lux: summary.lux), systemImage: Reading.lightSymbol)
        reading(
            // The exact value appears only for people who turned on signal monitoring in Advanced.
            showsExactSignal ? "\(summary.rssi.formatted()) dBm" : SignalLevel(rssi: summary.rssi).label,
            systemImage: SignalLevel.symbolName,
            variableValue: SignalLevel(rssi: summary.rssi).fraction
        )
    }

    private func reading(_ text: String, systemImage: String, variableValue: Double? = nil) -> some View {
        HStack(spacing: DesignMetrics.tightSpacing) {
            Image(systemName: systemImage, variableValue: variableValue)
                .foregroundStyle(.secondary)
                .frame(width: symbolWidth)
            Text(verbatim: text)
                .monospacedDigit()
        }
        .font(.subheadline)
        .fixedSize()
    }

    private var chevron: some View {
        Image(systemName: "chevron.down")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(showsDetails ? 180 : 0))
            .frame(minHeight: 28)
    }
}
