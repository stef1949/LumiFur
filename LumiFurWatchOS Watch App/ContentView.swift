import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: WatchConnectivityManager
    @State private var path = Self.initialPath

    private static var initialPath: [WatchDestination] {
        #if DEBUG
        if let screen = DemoMode.initialTab.flatMap(WatchDestination.init) { return [screen] }
        #endif
        return []
    }

    var body: some View {
        NavigationStack(path: $path) {
            WatchDashboardView()
                .navigationDestination(for: WatchDestination.self) { destination in
                    switch destination {
                    case .faces:
                        FacePickerView()
                    case .status:
                        WatchStatusView()
                    case .settings:
                        WatchSettingsView()
                    }
                }
        }
        .tint(.appAccent)
        .alert(
            "Unable to Complete Action",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { isPresented in
                    if !isPresented { model.clearError() }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                model.clearError()
            }
        } message: {
            Text(verbatim: model.errorMessage ?? String(localized: "Please try again."))
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(WatchConnectivityManager.shared)
}
