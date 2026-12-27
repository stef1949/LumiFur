//
//  FaceGrid.swift
//  LumiFur
//

import SwiftUI

/// All faces of the controller. Redraws only when another face is chosen.
struct FaceGrid: View, Equatable {
    let bleModel: AccessoryViewModel
    let selectedView: Int
    /// Returns whether the controller accepted the face.
    let onSelect: (Int) -> Bool

    @State private var showsStrobeSettings = false
    @State private var acceptedTaps = 0

    static func == (lhs: FaceGrid, rhs: FaceGrid) -> Bool {
        lhs.selectedView == rhs.selectedView
    }

    var body: some View {
        let _ = IdleCPUDiagnostics.shared.recordViewBody("FaceGrid")

        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 100, maximum: 180), spacing: DesignMetrics.spacing)],
            spacing: DesignMetrics.spacing
        ) {
            ForEach(Array(SharedOptions.protoActionOptions.enumerated()), id: \.offset) { index, action in
                tile(for: action, number: index + 1)
            }
        }
        // Only a tap that changed the face is felt, not a change made on the Watch.
        .sensoryFeedback(.selection, trigger: acceptedTaps)
    }

    @ViewBuilder
    private func tile(for action: SharedOptions.ProtoAction, number: Int) -> some View {
        let isSelected = selectedView == number

        FaceTile(action: action, number: number, isSelected: isSelected) {
            if onSelect(number) { acceptedTaps += 1 }
        }
        .equatable()
        .overlay(alignment: .topTrailing) {
            if isSelected && action.isStrobeAction {
                strobeSettingsButton
            }
        }
    }

    private var strobeSettingsButton: some View {
        Button {
            showsStrobeSettings = true
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Strobe settings")
        .accessibilityHint("Shows controls for the selected strobe face")
        .popover(isPresented: $showsStrobeSettings) {
            StrobeControlsView(bleModel: bleModel, onDone: { showsStrobeSettings = false })
                .compatiblePopoverPresentation()
        }
    }
}
