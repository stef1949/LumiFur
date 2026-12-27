import ActivityKit
import SwiftUI
import WidgetKit

private extension ActivityViewContext where Attributes == LumiFur_WidgetAttributes {
    var summary: VisorSummary {
        VisorSummary(
            name: attributes.name, connected: state.isConnected,
            rawStatus: state.connectionStatus, selectedView: state.selectedView,
            celsius: state.temperatureChartData.last,
            unit: state.temperatureUnit, fallback: state.temperature
        )
    }
}

struct LumiFur_WidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LumiFur_WidgetAttributes.self) { context in
            let summary = context.summary
            VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                HStack {
                    summary.statusLabel
                    Spacer(minLength: DesignMetrics.tightSpacing)
                    Text(verbatim: summary.name).foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.semibold))
                if context.state.isConnected {
                    HStack {
                        summary.currentFace(size: 32)
                        Spacer(minLength: DesignMetrics.tightSpacing)
                        summary.temperatureLabel.fixedSize()
                    }
                    .font(.headline)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding()
        } dynamicIsland: { context in
            let summary = context.summary
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Group {
                        if context.state.isConnected {
                            IslandSymbol(summary: summary, size: 24)
                        } else {
                            ConnectionStatusSymbol(state: summary.status).font(.title2)
                        }
                    }
                    .padding(.leading, DesignMetrics.spacing)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.isConnected {
                        Text(verbatim: summary.temperature)
                            .font(.headline)
                            .padding(.trailing, DesignMetrics.spacing) // Clear of the round corner.
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: DesignMetrics.tightSpacing) {
                        HStack {
                            if context.state.isConnected {
                                summary.statusLabel
                            } else {
                                Text(verbatim: summary.status.localizedLabel)
                            }
                            Spacer(minLength: DesignMetrics.tightSpacing)
                            Text(verbatim: summary.name)
                        }
                        if let face = summary.face {
                            Text(verbatim: face.accessibilityName).font(.headline)
                        }
                    }
                    .font(.subheadline.weight(.medium))
                }
            } compactLeading: {
                CompactIsland(summary: summary)
            } compactTrailing: {
                if context.state.isConnected {
                    CompactIsland(summary: summary, showsTemperature: true)
                }
            } minimal: {
                CompactIsland(summary: summary)
            }
        }
    }
}

private struct IslandSymbol: View {
    let summary: VisorSummary
    let size: CGFloat

    var body: some View {
        if let face = summary.face {
            FaceArtwork(action: face, size: size)
                .accessibilityLabel(Text(verbatim: face.accessibilityName))
        } else {
            Image(systemName: summary.status.symbolName)
                .foregroundStyle(summary.status.color)
                .font(.system(size: size, weight: .medium))
                .accessibilityLabel(Text(verbatim: summary.status.localizedLabel))
        }
    }
}

private struct CompactIsland: View {
    let summary: VisorSummary
    var showsTemperature = false

    var body: some View {
        if #available(iOS 27, *) {
            IslandWidthReader { limited in
                content(limited: limited)
            }
        } else {
            content(limited: false)
        }
    }

    @ViewBuilder
    private func content(limited: Bool) -> some View {
        if showsTemperature {
            if limited {
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: summary.compactTemperature)
                    Text(verbatim: String(summary.compactTemperature.prefix { $0 != "°" }))
                    Image(systemName: Reading.temperatureSymbol)
                }
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .frame(width: 24, height: 24)
                .accessibilityLabel(Text(verbatim: summary.temperature))
            } else {
                Text(verbatim: summary.temperature).font(.caption.weight(.semibold))
            }
        } else {
            IslandSymbol(summary: summary, size: limited ? 16 : 20)
                .frame(maxWidth: limited ? 24 : nil)
        }
    }
}

@available(iOS 27, *)
private struct IslandWidthReader<Content: View>: View {
    @Environment(\.isDynamicIslandLimitedInWidth) private var limited
    @ViewBuilder let content: (Bool) -> Content

    var body: some View { content(limited) }
}

#if DEBUG
private extension LumiFur_WidgetAttributes.ContentState {
    static func sample(_ status: ConnectionState) -> Self {
        Self(
            connectionStatus: status.rawValue, signalStrength: -81, temperature: "34°C",
            selectedView: 5, isConnected: status == .connected, isScanning: status == .scanning,
            temperatureChartData: [34], sleepModeEnabled: false, auroraModeEnabled: false,
            customMessage: "", temperatureUnit: .fahrenheit
        )
    }
}

#Preview("content", as: .content, using: LumiFur_WidgetAttributes(name: DemoMode.controllerName)) {
    LumiFur_WidgetLiveActivity()
} contentStates: {
    LumiFur_WidgetAttributes.ContentState.sample(.connected)
    LumiFur_WidgetAttributes.ContentState.sample(.disconnected)
    LumiFur_WidgetAttributes.ContentState.sample(.reconnecting)
}

#Preview("expanded", as: .dynamicIsland(.expanded), using: LumiFur_WidgetAttributes(name: DemoMode.controllerName)) {
    LumiFur_WidgetLiveActivity()
} contentStates: {
    LumiFur_WidgetAttributes.ContentState.sample(.connected)
    LumiFur_WidgetAttributes.ContentState.sample(.disconnected)
    LumiFur_WidgetAttributes.ContentState.sample(.reconnecting)
}

#Preview("compact", as: .dynamicIsland(.compact), using: LumiFur_WidgetAttributes(name: DemoMode.controllerName)) {
    LumiFur_WidgetLiveActivity()
} contentStates: {
    LumiFur_WidgetAttributes.ContentState.sample(.connected)
    LumiFur_WidgetAttributes.ContentState.sample(.disconnected)
    LumiFur_WidgetAttributes.ContentState.sample(.reconnecting)
}

#Preview("minimal", as: .dynamicIsland(.minimal), using: LumiFur_WidgetAttributes(name: DemoMode.controllerName)) {
    LumiFur_WidgetLiveActivity()
} contentStates: {
    LumiFur_WidgetAttributes.ContentState.sample(.connected)
    LumiFur_WidgetAttributes.ContentState.sample(.disconnected)
    LumiFur_WidgetAttributes.ContentState.sample(.reconnecting)
}
#endif
