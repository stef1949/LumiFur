import SwiftUI

struct OnboardingCardView: View {
    let onboarding: Onboarding

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DesignMetrics.groupSpacing) {
                    onboarding.image
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 240, maxHeight: min(220, proxy.size.height * 0.4))
                        .accessibilityHidden(true)
                    Text(onboarding.title)
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(onboarding.headline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: DesignMetrics.readableWidth)
                .padding(DesignMetrics.groupSpacing)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
