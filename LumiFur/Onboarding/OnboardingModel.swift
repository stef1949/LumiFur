import SwiftUI

struct Onboarding: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let headline: LocalizedStringResource
    let image: Image
    var isSymbol = false
}
