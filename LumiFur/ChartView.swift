import Combine
import SwiftUI
#if canImport(Charts)
import Charts
#endif

struct ChartView: View, Equatable {
    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let seedData: [TemperatureData]
    let temperaturePublisher: AnyPublisher<[TemperatureData], Never>
    let displayUnit: TempUnit

    private func toDisplayUnit(_ celsius: Double) -> Double {
        Measurement(value: celsius, unit: UnitTemperature.celsius)
            .converted(to: displayUnit.unit)
            .value
    }

    static func == (lhs: ChartView, rhs: ChartView) -> Bool {
        lhs.displayUnit == rhs.displayUnit &&
        lhs.seedData.count == rhs.seedData.count &&
        lhs.seedData.last == rhs.seedData.last
    }

    // MARK: - State

    @State private var samples: [TemperatureData] = []
    @State private var yAxisDomain: ClosedRange<Double> = 20...35
    @State private var domainEnd: Date = Date()

    // MARK: - Time window

    private let windowSeconds: TimeInterval = 3 * 60
    private let maxPoints: Int = 100

    private var xDomain: ClosedRange<Date> {
        domainEnd.addingTimeInterval(-windowSeconds)...domainEnd
    }

    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("ChartView")
        chart
            .accessibilityLabel("Temperature chart")
            // Runs while the chart is on screen and the app is active. A new unit restarts it, because
            // the running task would keep using the old one.
            .task(id: UpdateConditions(scenePhase: scenePhase, unit: displayUnit)) {
                guard scenePhase == .active else { return }
                show(seedData, animated: false)
                for await newSamples in temperaturePublisher.values {
                    IdleCPUDiagnostics.shared.recordTaskFire("chart.subscription")
                    show(newSamples, animated: true)
                }
            }
            .onChange(of: displayUnit) { _, _ in
                updateYAxisDomain(with: samples)
            }
    }

    private struct UpdateConditions: Equatable {
        let scenePhase: ScenePhase
        let unit: TempUnit
    }

    // MARK: - Chart Builder

    private var chart: some View {
        Chart {
            ForEach(samples, id: \.id) { point in
                LineMark(
                    x: .value("Time", point.timestamp),
                    y: .value("Temp", toDisplayUnit(point.temperature))
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
            }
        }
            .frame(height: 140)
            // Room for half a time label at each end.
            .chartXScale(domain: xDomain, range: .plotDimension(padding: 18))
            .chartYScale(domain: yAxisDomain)
            .chartYAxis {
                AxisMarks(preset: .automatic, position: .leading) { axisValue in
                    AxisValueLabel {
                        if let y = axisValue.as(Double.self) {
                            // `.asProvided` keeps the unit chosen in the app. Without it, the region decides.
                            Text(
                                Measurement(value: y, unit: displayUnit.unit),
                                format: .measurement(
                                    width: .abbreviated,
                                    usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(0...1))
                                )
                            )
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .minute)) {
                    AxisValueLabel(format: .dateTime.hour().minute(), collisionResolution: .greedy)
                        .font(.caption2)
                }
            }
    }

    // MARK: - Data Processing

    private func show(_ data: [TemperatureData], animated: Bool) {
        let processed = processData(from: data)
        guard processed.last?.timestamp != samples.last?.timestamp ||
                processed.last?.temperature != samples.last?.temperature else {
            return
        }

        withAnimation(animated && !reduceMotion ? .linear(duration: 0.25) : nil) {
            samples = processed
            domainEnd = processed.last?.timestamp ?? Date()
            updateYAxisDomain(with: processed)
        }
    }

    private func processData(from allData: [TemperatureData]) -> [TemperatureData] {
        let referenceDate = allData.last?.timestamp ?? Date()
        let cutoff = referenceDate.addingTimeInterval(-windowSeconds)
        let recent = allData.filter { $0.timestamp >= cutoff }
        guard !recent.isEmpty else { return [] }

        let strideBy = max(1, recent.count / maxPoints)
        var downsampled: [TemperatureData] = []
        downsampled.reserveCapacity(min(maxPoints, recent.count))

        for (index, element) in recent.enumerated() where index.isMultiple(of: strideBy) {
            downsampled.append(element)
        }

        if downsampled.last?.timestamp != recent.last?.timestamp, let last = recent.last {
            downsampled.append(last)
        }

        if downsampled.count > maxPoints {
            downsampled.removeFirst(downsampled.count - maxPoints)
        }

        return downsampled
    }

    private func updateYAxisDomain(with data: [TemperatureData]) {
        guard !data.isEmpty else {
            let midC = 25.0
            let mid = toDisplayUnit(midC)
            yAxisDomain = (mid - 6)...(mid + 6)
            return
        }

        let temps = data.map { toDisplayUnit($0.temperature) }
        guard let minT = temps.min(), let maxT = temps.max() else { return }

        let minRange = 8.0
        let baseRange = max(maxT - minT, minRange)
        let padding = baseRange * 0.25
        let mid = (maxT + minT) / 2
        let halfRange = (baseRange / 2) + padding

        yAxisDomain = (mid - halfRange)...(mid + halfRange)
    }
}
