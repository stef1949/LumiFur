//
//  DesignMetrics.swift
//  LumiFur
//
//  The few sizes that system components don't decide, and the one large action button.
//

import SwiftUI

enum DesignMetrics {
    /// Between a symbol and its text, or between lines that belong together.
    static let tightSpacing: CGFloat = 4
    /// Between items in a group, such as face tiles.
    static let spacing: CGFloat = 12
    /// Between groups, and around content inside a card.
    static let groupSpacing: CGFloat = 20

    #if os(watchOS)
    static let tileRadius: CGFloat = 14
    #else
    #if targetEnvironment(macCatalyst)
    // The corners of a list on the Mac, so cards and tiles match the groups next to them.
    static let tileRadius: CGFloat = 12
    static let cardRadius: CGFloat = 12
    #else
    static let tileRadius: CGFloat = 20
    static let cardRadius: CGFloat = 26
    #endif
    /// The smallest height of something to tap, or to click on the Mac.
    #if targetEnvironment(macCatalyst)
    static let targetSize: CGFloat = 28
    /// Above and below a row with more than one line. The Mac adds less by itself.
    static let tallRowPadding: CGFloat = 4
    #else
    static let targetSize: CGFloat = 44
    static let tallRowPadding: CGFloat = 0
    #endif
    /// Text and recovery screens stop growing here in wide windows.
    static let readableWidth: CGFloat = 520
    #endif
}

extension Color {
    /// Marks what can be tapped and what is chosen, and nothing else. The iPhone, iPad and Mac
    /// app gets the same blue from the system; watchOS would use grey.
    static let appAccent = Color.blue
}

extension View {
    #if !os(watchOS)
    /// The one main action on a screen, such as Scan for Controllers. Use it once per screen.
    /// Large, so it's easy to hit one-handed or in the suit.
    func mainActionStyle() -> some View {
        modifier(MainActionStyle())
    }

    /// A sheet that shows a whole screen. On the Mac the standard size cuts its content short.
    @ViewBuilder
    func screenSheetSize() -> some View {
        #if targetEnvironment(macCatalyst)
        if #available(iOS 18, *) {
            // As tall as the smallest window.
            frame(width: 560, height: 520).presentationSizing(.fitted)
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Keeps a list or document readable in wide windows. The whole window still scrolls.
    func readableContentWidth() -> some View {
        modifier(ReadableContentWidth())
    }

    /// An opaque card on the grouped background, like a group in Settings. Glass is kept for controls.
    func cardBackground() -> some View {
        background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: DesignMetrics.cardRadius, style: .continuous)
        )
    }
    #endif
}

#if !os(watchOS)
private struct ReadableContentWidth: ViewModifier {
    @State private var margins = EdgeInsets()

    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, margins.leading > 0 ? margins.leading : nil, for: .scrollContent)
            .contentMargins(.trailing, margins.trailing > 0 ? margins.trailing : nil, for: .scrollContent)
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                // The Mac sidebar covers part of the width.
                let covered = proxy.safeAreaInsets
                let width = proxy.size.width - covered.leading - covered.trailing
                let spare = (width - DesignMetrics.readableWidth) / 2
                guard spare > DesignMetrics.groupSpacing else { return EdgeInsets() }
                return EdgeInsets(top: 0, leading: covered.leading + spare, bottom: 0, trailing: covered.trailing + spare)
            } action: { margins = $0 }
    }
}

private struct MainActionStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glassProminent).controlSize(.extraLarge)
        } else {
            content.buttonStyle(.borderedProminent).controlSize(.large).buttonBorderShape(.capsule)
        }
    }
}
#endif
