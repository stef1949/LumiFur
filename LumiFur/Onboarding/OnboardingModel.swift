//
//  OnboardingModel.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 08/05/2026.
//

import Foundation
import SwiftUI

struct Onboarding: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let headline: LocalizedStringResource
    //let image: String
    let systemImage: String
    let previewImage: String
    let highlights: [String]
    let gradientColors: [Color]
    let accentColor: Color
    var zoomScale: CGFloat = 1.2
    var zoomAnchor: UnitPoint = .bottom
}
