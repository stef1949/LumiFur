import SwiftUI
import WatchKit

struct FacePickerView: View {
    @EnvironmentObject private var model: WatchConnectivityManager
    @AppStorage("wristFlickEnabled") private var wristFlickEnabled = false
    @StateObject private var wristMotion = WristMotionController()

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(SharedOptions.protoActionOptions.enumerated()), id: \.offset) { index, action in
                    let view = index + 1
                    FaceTile(
                        action: action,
                        number: view,
                        isSelected: model.selectedView == view
                    ) {
                        model.selectView(view)
                    }
                    .disabled(!model.canControlController)
                }
            }
            .padding(.horizontal, 4)

            if !model.controllerState.isConnected {
                ContentUnavailableView(
                    "Controller Disconnected",
                    systemImage: ConnectionState.disconnected.symbolName,
                    description: Text("Connect from the LumiFur dashboard to change faces.")
                )
                .padding(.top, 12)
            }
        }
        .navigationTitle("Faces")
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
