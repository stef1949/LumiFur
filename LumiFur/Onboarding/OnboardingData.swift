import SwiftUI

let onboardingData: [Onboarding] = [
    Onboarding(
        id: "welcome",
        title: "Welcome to LumiFur",
        headline: "Choose a face for your visor, adjust the lighting and check your controller’s status.",
        image: Image("TextLogo")
    ),
    Onboarding(
        id: "connect",
        title: "Connect your controller",
        headline: "On the Dashboard, scan for nearby controllers using Bluetooth or reconnect to a saved controller.",
        image: Image("LumiFur_Controller_AK")
    ),
    Onboarding(
        id: "customize",
        title: "Tune the experience",
        headline: "Use Quick Controls to adjust brightness, change sleep settings or send a message to your visor.",
        image: Image(systemName: "slider.horizontal.3"),
        isSymbol: true
    ),
    Onboarding(
        id: "updates",
        title: "Stay current",
        headline: "Check release notes and update your controller’s firmware in Settings.",
        image: Image("ESP32-S3")
    )
]
