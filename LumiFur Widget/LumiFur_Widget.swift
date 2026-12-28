//
//  LumiFur_Widget.swift
//  LumiFur Widget
//
//  Created by Stephan Ritchie on 2/12/25.
//  Copyright © (Richies3D Ltd). All rights reserved.
//
//

import WidgetKit
import SwiftUI
import Charts

// MARK: - Timeline Provider
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> LumiFurEntry {
        LumiFurEntry(snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (LumiFurEntry) -> Void) {
        completion(context.isPreview ? .example : makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LumiFurEntry>) -> Void) {
        let entry = makeEntry()
        let nextDate = Calendar.current.date(byAdding: .minute, value: 15, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextDate))
        completion(timeline)
    }

    private func makeEntry() -> LumiFurEntry {
        LumiFurEntry(snapshot: WidgetSnapshotStore().loadSnapshot() ?? .placeholder)
    }
}

struct LumiFurEntry: TimelineEntry {
    let date = Date()
    let snapshot: WidgetSnapshot
}

extension LumiFurEntry {
    /// What the widget gallery shows, whether or not a controller is connected.
    static var example: LumiFurEntry {
        var snapshot = WidgetSnapshot.placeholder
        snapshot.isConnected = true
        snapshot.connectionStatus = ConnectionState.connected.rawValue
        snapshot.selectedView = 5
        snapshot.signalStrength = -60
        snapshot.temperatureUnit = WidgetSnapshotStore().loadSnapshot()?.temperatureUnit
        snapshot.temperatureHistory = (0...60).map { index in
            let position = Double(index)
            return TemperatureData(
                timestamp: Date.now.addingTimeInterval((position - 60) * 5),
                temperature: 33.5 + sin(position / 9) * 1.6 + position * 0.03
            )
        }
        return LumiFurEntry(snapshot: snapshot)
    }
}

/// Both the timeline and the Live Activity use one-based face numbers.
struct VisorSummary {
    let name: String
    let status: ConnectionState
    let face: SharedOptions.ProtoAction?
    let temperature: String
    let compactTemperature: String

    init(name: String?, connected: Bool, rawStatus: String, selectedView: Int,
         celsius: Double?, unit: TempUnit?, fallback: String) {
        self.name = name ?? ControllerName.fallback
        let state = ConnectionState(rawValue: rawStatus) ?? .unknown
        status = connected ? .connected : (state == .connected ? .disconnected : state)
        let faces = SharedOptions.protoActionOptions
        face = connected && (1...faces.count).contains(selectedView) ? faces[selectedView - 1] : nil
        temperature = celsius.map {
            Reading.temperature(celsius: $0, unit: (unit ?? .celsius).unit)
        } ?? fallback
        // The narrow Island has room for whole degrees without a unit letter.
        let degrees = temperature.prefix { $0 != "°" }.trimmingCharacters(in: .whitespaces)
        compactTemperature = temperature.contains("°") ? degrees + "°" : temperature
    }

    var statusLabel: some View {
        HStack(spacing: DesignMetrics.tightSpacing) {
            ConnectionStatusSymbol(state: status)
            Text(verbatim: status.localizedLabel)
        }
        .accessibilityAddTraits(.isHeader)
    }

    @MainActor @ViewBuilder
    func currentFace(size: CGFloat) -> some View {
        if let face {
            HStack(spacing: DesignMetrics.tightSpacing) {
                FaceArtwork(action: face, size: size)
                    .accessibilityHidden(true)
                Text(verbatim: face.accessibilityName)
            }
            .widgetAccentable()
        }
    }

    @MainActor var temperatureLabel: some View {
        Label {
            Text(verbatim: temperature).monospacedDigit()
        } icon: {
            Image(systemName: Reading.temperatureSymbol).foregroundStyle(.secondary)
        }
        .widgetAccentable()
        .accessibilityLabel(Text("Temperature \(temperature)", comment: "VoiceOver reading in the chosen unit."))
    }
}

private struct StatusWidgetView: View {
    let snapshot: WidgetSnapshot
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let summary = VisorSummary(
            name: snapshot.controllerName, connected: snapshot.isConnected,
            rawStatus: snapshot.connectionStatus, selectedView: snapshot.selectedView,
            celsius: snapshot.temperatureHistory.last?.temperature,
            unit: snapshot.temperatureUnit, fallback: snapshot.temperatureText
        )
        Group {
            if !snapshot.isConnected {
                VStack(spacing: DesignMetrics.spacing) {
                    ConnectionStatusSymbol(state: summary.status).font(.largeTitle)
                    Text(verbatim: summary.status.localizedLabel).font(.headline)
                    Text(verbatim: summary.name).font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens LumiFur")
            } else if family == .systemSmall {
                VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                    summary.statusLabel.font(.subheadline.bold())
                    Text(verbatim: summary.name).font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    summary.currentFace(size: 24).font(.footnote.bold())
                    Spacer(minLength: 0)
                    summary.temperatureLabel.font(.headline)
                }
                .minimumScaleFactor(0.92)
            } else {
                details(summary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: snapshot.isConnected ? .leading : .center)
        .dynamicTypeSize(...(family == .systemLarge ? .xxLarge : .xLarge))
        .containerBackground(.background, for: .widget)
    }

    private func details(_ summary: VisorSummary) -> some View {
        let large = family == .systemLarge
        let level = SignalLevel(rssi: snapshot.signalStrength)
        return VStack(alignment: .leading, spacing: large ? DesignMetrics.spacing : 0) {
            HStack {
                summary.statusLabel.font(large ? .headline : .subheadline.bold())
                Spacer(minLength: DesignMetrics.tightSpacing)
                Text(verbatim: summary.name).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            HStack(spacing: DesignMetrics.spacing) {
                summary.currentFace(size: large ? 40 : 28).font(.subheadline.bold())
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: large ? DesignMetrics.tightSpacing : 0) {
                    summary.temperatureLabel.font(.subheadline.weight(.medium))
                    HStack(spacing: DesignMetrics.tightSpacing) {
                        SignalSymbol(rssi: snapshot.signalStrength)
                        Text(verbatim: level.label).widgetAccentable()
                    }
                    .font(.caption)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: level.spokenLabel))
                }
                .fixedSize()
            }
            if large && snapshot.temperatureHistory.count > 1 {
                chart
            }
            Spacer(minLength: 0)
            Button(intent: ChangeLumiFurViewIntent()) {
                Text("Next Face").frame(maxWidth: .infinity)
            }
            .mainActionStyle()
        }
    }

    private var chart: some View {
        let unit = snapshot.temperatureUnit ?? .celsius
        return Chart(snapshot.temperatureHistory) { sample in
            let value = Measurement(value: sample.temperature, unit: UnitTemperature.celsius)
                .converted(to: unit.unit).value
            LineMark(x: .value("Time", sample.timestamp), y: .value("Temperature", value))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(renderingMode == .fullColor ? Color.blue : Color.primary)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { tick in
                if let value = tick.as(Double.self) {
                    AxisValueLabel {
                        Text(verbatim: value.formatted(.number.precision(.fractionLength(0...1))) + unit.shortLabel)
                            .font(.caption2)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisValueLabel(format: .dateTime.hour().minute(), collisionResolution: .greedy)
                    .font(.caption2)
            }
        }
        .widgetAccentable()
    }
}

struct LumiFur_Widget: Widget {
    static let kind = SharedDataKeys.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: Provider()) { entry in
            StatusWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("LumiFur Status")
        .description("Check the connection, current face and temperature.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#if DEBUG
#Preview(as: .systemSmall) {
    LumiFur_Widget()
} timeline: {
    LumiFurEntry.example
    LumiFurEntry(snapshot: .placeholder)
}

#Preview(as: .systemMedium) {
    LumiFur_Widget()
} timeline: {
    LumiFurEntry.example
    LumiFurEntry(snapshot: .placeholder)
}

#Preview(as: .systemLarge) {
    LumiFur_Widget()
} timeline: {
    LumiFurEntry.example
    LumiFurEntry(snapshot: .placeholder)
}
#endif
