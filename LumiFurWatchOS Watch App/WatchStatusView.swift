import SwiftUI
import Charts

struct WatchStatusView: View {
    @EnvironmentObject private var model: WatchConnectivityManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                controllerStatus
                if model.controllerState.isConnected {
                    if let current = model.temperatureC {
                        temperature(current)
                        history
                        if let timestamp = model.temperatureTimestamp {
                            Text("Updated \(timestamp, style: .relative)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Waiting for temperature")
                            .font(.caption)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DesignMetrics.tightSpacing)
        }
        .navigationTitle(WatchDestination.status.title)
        .task { model.refresh() }
    }

    private var controllerStatus: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignMetrics.spacing) {
                statusSymbol
                identity
            }
            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                statusSymbol
                identity
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var statusSymbol: some View {
        ConnectionStatusSymbol(state: model.controllerState)
            .font(.title3)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
            Text(verbatim: model.controllerName ?? ControllerName.fallback)
                .font(.headline)
            Text(verbatim: model.controllerState.localizedLabel)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func temperature(_ current: Double) -> some View {
        let value = Reading.temperature(celsius: current, unit: model.temperatureUnit.unit)
        return HStack(spacing: DesignMetrics.tightSpacing) {
            Image(systemName: Reading.temperatureSymbol)
                .font(.title3)
            Text(verbatim: value)
                .font(.largeTitle.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Temperature")
        .accessibilityValue(Text(verbatim: value))
    }

    @ViewBuilder
    private var history: some View {
        let samples = model.temperatureHistory
        let values = samples.map(\.temperatureC)
        if samples.count >= 2, let low = values.min(), let high = values.max() {
            let minimum = Reading.temperature(celsius: low, unit: model.temperatureUnit.unit, fractionDigits: 0...1)
            let maximum = Reading.temperature(celsius: high, unit: model.temperatureUnit.unit, fractionDigits: 0...1)
            let padding = max(1, (high - low) * 0.25)

            VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                Chart(samples) { sample in
                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Temperature", sample.temperatureC)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                .chartYScale(domain: (low - padding)...(high + padding))
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 78)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: DesignMetrics.spacing) {
                        Text("Min \(minimum)")
                        Text("Max \(maximum)")
                    }
                    VStack(alignment: .leading, spacing: DesignMetrics.tightSpacing) {
                        Text("Min \(minimum)")
                        Text("Max \(maximum)")
                    }
                }
                .font(.caption2)
                .monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Controller temperature history")
            .accessibilityValue("Minimum \(minimum), maximum \(maximum)")
        }
    }
}
