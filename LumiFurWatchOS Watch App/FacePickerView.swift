import SwiftUI

struct FacePickerView: View {
    @EnvironmentObject private var model: WatchConnectivityManager
    @AppStorage("wristFlickEnabled") private var wristFlickEnabled = false
    @StateObject private var wristMotion = WristMotionController()

    private let columns = [
        GridItem(.flexible(), spacing: DesignMetrics.spacing),
        GridItem(.flexible(), spacing: DesignMetrics.spacing)
    ]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if model.controllerState.isConnected {
                    LazyVGrid(columns: columns, spacing: DesignMetrics.spacing) {
                        ForEach(Array(SharedOptions.protoActionOptions.enumerated()), id: \.offset) { index, action in
                            let number = index + 1
                            FaceTile(action: action, number: number, isSelected: model.selectedView == number) {
                                model.selectView(number)
                            }
                            .equatable()
                            .disabled(!model.canControlController)
                        }
                    }
                    .padding(.horizontal, DesignMetrics.tightSpacing)
                    .onAppear {
                        // The controller numbers faces from 1, the grid from 0.
                        proxy.scrollTo(model.selectedView - 1, anchor: .center)
                    }
                } else {
                    VStack(spacing: DesignMetrics.spacing) {
                        ConnectionStatusSymbol(state: model.controllerState)
                            .font(.title)
                        Text(verbatim: model.controllerState.localizedLabel)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text("Connect from the LumiFur dashboard to change faces.")
                            .font(.footnote)
                    }
                    .multilineTextAlignment(.center)
                }
            }
        }
        .navigationTitle(WatchDestination.faces.title)
        .onAppear(perform: updateMotionState)
        .onChange(of: wristFlickEnabled) { _, _ in updateMotionState() }
        .onChange(of: model.canControlController) { _, _ in updateMotionState() }
        .onDisappear {
            wristMotion.stop()
        }
    }

    private func updateMotionState() {
        guard wristFlickEnabled, model.canControlController else {
            wristMotion.stop()
            return
        }

        wristMotion.start { direction in
            switch direction {
            case .left:
                model.moveSelectedView(by: 1)
            case .right:
                model.moveSelectedView(by: -1)
            }
        }
    }
}
