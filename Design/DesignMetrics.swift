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
    static let tileRadius: CGFloat = 20
    static let cardRadius: CGFloat = 26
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
    /// The one main action on a screen, such as Scan for Controllers. Use it once per screen.
    /// Large, so it's easy to hit one-handed or in the suit.
    func mainActionStyle() -> some View {
        modifier(MainActionStyle())
    }

    #if !os(watchOS)
    /// An opaque card on the grouped background, like a group in Settings. Glass is kept for controls.
    func cardBackground() -> some View {
        background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: DesignMetrics.cardRadius, style: .continuous)
        )
    }
    #endif
}

private struct MainActionStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if os(watchOS)
        content.buttonStyle(.borderedProminent)
        #else
        if #available(iOS 26, *) {
            content.buttonStyle(.glassProminent).controlSize(.extraLarge)
        } else {
            content.buttonStyle(.borderedProminent).controlSize(.large).buttonBorderShape(.capsule)
        }
        #endif
    }
}
