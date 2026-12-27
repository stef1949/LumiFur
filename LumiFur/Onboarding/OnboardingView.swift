import SwiftUI

struct OnboardingView: View {
    let onboardingItems: [Onboarding]
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedIndex = 0

    init(onboardingItems: [Onboarding] = onboardingData, onComplete: @escaping () -> Void = {}) {
        self.onboardingItems = onboardingItems
        self.onComplete = onComplete
        // The system's white dot for the current page can't be seen in light mode.
        UIPageControl.appearance().currentPageIndicatorTintColor = .label
        UIPageControl.appearance().pageIndicatorTintColor = .tertiaryLabel
    }

    private var isLastPage: Bool { selectedIndex >= onboardingItems.count - 1 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if onboardingItems.isEmpty {
                    Text("LumiFur is ready.")
                        .frame(maxHeight: .infinity)
                } else {
                    TabView(selection: $selectedIndex) {
                        ForEach(Array(onboardingItems.enumerated()), id: \.element.id) { index, item in
                            OnboardingCardView(onboarding: item)
                                .padding(.bottom, 44)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page)
                    .indexViewStyle(.page(backgroundDisplayMode: .always))
                }

                Button {
                    if isLastPage {
                        onComplete()
                    } else {
                        move(to: selectedIndex + 1)
                    }
                } label: {
                    Text(isLastPage ? "Get Started" : "Continue")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                .mainActionStyle()
                .frame(maxWidth: DesignMetrics.readableWidth)
                .padding(DesignMetrics.groupSpacing)
                .accessibilityHint(isLastPage ? "Completes onboarding" : "Shows the next onboarding page")
            }
            .background(Color(uiColor: .systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selectedIndex > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back", systemImage: "chevron.backward") { move(to: selectedIndex - 1) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Skip", action: onComplete)
                }
            }
        }
    }

    private func move(to index: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
            selectedIndex = index
        }
    }
}

#Preview {
    OnboardingView()
}
