//
//  DashboardView.swift
//  LumiFur
//
//  The main screen: the controller's status and its faces, or how to connect one.
//

import SwiftUI

struct DashboardView: View {
    @ObservedObject var bleModel: AccessoryViewModel
    let receivedFaceFromWatch: String?
    let onHandleWatchFaceSelection: (String?) -> Void

    /// The saved name is older than this screen. It's whether the status card shows its details.
    @AppStorage("charts") private var showsDetails = false
    @AppStorage("tempUnit") private var temperatureUnit: TempUnit = .celsius

    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("DashboardView")

        Group {
            if bleModel.dashboardState.allowsControllerActions {
                connectedContent
            } else {
                ControllerSearchView(bleModel: bleModel)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .safeAreaInset(edge: .top, spacing: 0) {
            if showsFeedback {
                ConnectionFeedbackView(
                    message: bleModel.errorMessage,
                    onDismiss: bleModel.clearFeedback
                )
                .padding(16)
                .cardBackground()
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
        }
        .onChange(of: receivedFaceFromWatch) { _, newFace in
            onHandleWatchFaceSelection(newFace)
        }
    }

    private var connectedContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignMetrics.groupSpacing) {
                statusCard

                VStack(alignment: .leading, spacing: DesignMetrics.spacing) {
                    FacesHeader(selectedView: bleModel.selectedView)
                    FaceGrid(
                        bleModel: bleModel,
                        selectedView: bleModel.selectedView,
                        onSelect: bleModel.setView
                    )
                    .equatable()
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private var statusCard: some View {
        ControllerStatusCard(
            summary: ControllerSummary(
                name: bleModel.connectedDeviceName ?? ControllerName.fallback,
                state: bleModel.connectionState,
                rssi: bleModel.signalStrength,
                lux: Int(bleModel.luxValue),
                temperature: bleModel.currentTempC.map {
                    Reading.temperature(celsius: $0, unit: temperatureUnit.unit)
                }
            ),
            showsDetails: $showsDetails
        ) {
            ChartView(
                seedData: bleModel.temperatureData,
                temperaturePublisher: bleModel.temperatureChartPublisher,
                displayUnit: temperatureUnit
            )
            .equatable()
        }
    }

    /// A failed connection already explains itself on the connect screen.
    private var showsFeedback: Bool {
        if case .failed = bleModel.dashboardState { return false }
        return bleModel.hasInlineFeedback
    }
}

/// Names the face that is showing, so it can be read without finding its tile.
private struct FacesHeader: View {
    let selectedView: Int

    private var selectedName: String? {
        let faces = SharedOptions.protoActionOptions
        guard faces.indices.contains(selectedView - 1) else { return nil }
        return faces[selectedView - 1].accessibilityName
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                title
                Spacer(minLength: 16)
                name
            }
            VStack(alignment: .leading, spacing: 2) {
                title
                name
            }
        }
        .padding(.horizontal, 4)
    }

    private var title: some View {
        Text("Faces", comment: "Heading above the grid of faces for the visor.")
            .font(.title3.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var name: some View {
        if let selectedName {
            Text(verbatim: selectedName)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true) // The selected tile says this.
        }
    }
}
