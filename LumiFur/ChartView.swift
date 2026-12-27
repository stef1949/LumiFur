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

    @State private var dataSubscription: AnyCancellable?
    @State private var samples: [TemperatureData] = []
    @State private var yAxisDomain: ClosedRange<Double> = 20...35
    @State private var domainEnd: Date = Date()

    // MARK: - Animation State

    @State private var chartPlotSize: CGSize = .zero
    @State private var animationEndFraction: CGFloat = 0.0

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
            .onAppear(perform: refreshActivityState)
            .onDisappear(perform: stopSubscription)
            .onChange(of: scenePhase) { _, _ in
                refreshActivityState()
            }
            .onChange(of: displayUnit) { _, _ in
                updateYAxisDomain(with: samples)
            }
    }

    private func refreshActivityState() {
        if scenePhase == .active {
            startSubscription()
        } else {
            stopSubscription()
        }
    }

    private func animateRevealTick() {
        guard !reduceMotion else {
            animationEndFraction = 1
            return
        }
        animationEndFraction = 0.98
        DispatchQueue.main.async {
            withAnimation(.linear(duration: 0.35)) {
                animationEndFraction = 1.0
            }
        }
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
            .chartXScale(domain: xDomain)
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
                AxisMarks(preset: .aligned, values: .stride(by: .minute)) {
                    AxisValueLabel(format: .dateTime.hour().minute(), collisionResolution: .greedy)
                        .font(.caption2)
                }
            }
            .chartPlotStyle { plotArea in
                plotArea.overlay {
                    GeometryReader { geometry in
                        Color.clear
                            .onAppear { chartPlotSize = geometry.size }
                            .onChange(of: geometry.size) { _, newSize in
                                chartPlotSize = newSize
                            }
                    }
                }
            }
            .mask {
                Rectangle()
                    .padding(.trailing, (1 - animationEndFraction) * chartPlotSize.width)
            }
    }

    // MARK: - Subscription

    private func startSubscription() {
        guard dataSubscription == nil else { return }

        animationEndFraction = 0

        let initial = processData(from: seedData)
        samples = initial
        domainEnd = initial.last?.timestamp ?? Date()
        updateYAxisDomain(with: initial)

        DispatchQueue.main.async {
            withAnimation(.linear(duration: 0.35)) {
                animationEndFraction = 1
            }
        }

        dataSubscription = temperaturePublisher
            .sink { newSamples in
                IdleCPUDiagnostics.shared.recordTaskFire("chart.subscription")

                let processed = processData(from: newSamples)
                let lastIncoming = processed.last
                let lastCurrent = samples.last

                guard lastIncoming?.timestamp != lastCurrent?.timestamp ||
                        lastIncoming?.temperature != lastCurrent?.temperature else {
                    return
                }

                withAnimation(.linear(duration: 0.25)) {
                    samples = processed
                    domainEnd = processed.last?.timestamp ?? Date()
                    updateYAxisDomain(with: processed)
                }
                animateRevealTick()
            }
    }

    private func stopSubscription() {
        dataSubscription?.cancel()
        dataSubscription = nil
        animationEndFraction = 0
        samples = []
        domainEnd = Date()
        updateYAxisDomain(with: [])
    }

    // MARK: - Data Processing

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
