import SwiftUI

struct SplashView: View {
    @Binding var showSplash: Bool

    var body: some View {
        Color(uiColor: .systemBackground)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .onAppear { showSplash = false }
    }
}
