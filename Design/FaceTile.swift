//
//  FaceTile.swift
//  LumiFur
//
//  How a face looks when you choose it, on every platform.
//

import SwiftUI

/// The picture for a face. The stored value of a face is an identifier shared with the Watch
/// and never changes, so faces that are stored as words are drawn here instead.
struct FaceArtwork: View {
    let action: SharedOptions.ProtoAction
    let size: CGFloat

    var body: some View {
        switch action.rawValue {
        case "rainbow fluid":
            Circle()
                .fill(AngularGradient(colors: Self.rainbow + [Self.rainbow[0]], center: .center))
                .frame(width: size, height: size)
        case "rainbow linear band":
            RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                .fill(LinearGradient(colors: Self.rainbow, startPoint: .leading, endPoint: .trailing))
                .frame(width: size * 1.25, height: size * 0.7)
        case "Alt Face":
            symbol("theatermasks.fill")
        default:
            if action.isEmoji {
                Text(verbatim: action.rawValue)
                    .font(.system(size: isPlainText ? size * 0.7 : size, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            } else {
                symbol(action.rawValue)
            }
        }
    }

    /// "UwU" is wider than an emoji of the same size.
    private var isPlainText: Bool { action.rawValue.count > 1 && action.rawValue.allSatisfy(\.isASCII) }

    private static let rainbow: [Color] = [.red, .orange, .yellow, .green, .blue, .purple]

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.85, weight: .medium))
    }
}

/// A button for one face. The chosen face is filled with the accent colour and has a checkmark.
struct FaceTile: View, Equatable {
    let action: SharedOptions.ProtoAction
    /// The face's number on the controller, starting at 1.
    let number: Int
    let isSelected: Bool
    let select: () -> Void

    #if os(watchOS)
    private let height: CGFloat = 60
    private let artworkSize: CGFloat = 28
    private let checkmarkFont = Font.caption2 // Clear of the face on small watches.
    #else
    private let height: CGFloat = 108
    private let artworkSize: CGFloat = 44
    private let checkmarkFont = Font.body
    #endif

    static func == (lhs: FaceTile, rhs: FaceTile) -> Bool {
        lhs.action == rhs.action && lhs.number == rhs.number && lhs.isSelected == rhs.isSelected
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DesignMetrics.tileRadius, style: .continuous)
    }

    var body: some View {
        Button(action: select) {
            FaceArtwork(action: action, size: artworkSize)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .overlay(alignment: .topLeading) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(checkmarkFont.weight(.semibold))
                            .padding(8)
                    }
                }
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .background(isSelected ? AnyShapeStyle(.tint) : unselectedFill, in: shape)
                .contentShape(shape)
                #if !os(watchOS)
                .contentShape(.hoverEffect, shape)
                .hoverEffect()
                #endif
        }
        .buttonStyle(FaceTileButtonStyle())
        #if !os(watchOS)
        .help(Text(verbatim: action.accessibilityName))
        #endif
        .accessibilityLabel("Face \(number), \(action.accessibilityName)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var unselectedFill: AnyShapeStyle {
        #if os(watchOS)
        AnyShapeStyle(.quaternary)
        #else
        AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground))
        #endif
    }
}

private struct FaceTileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
