//
//  LumiFurApp.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 03/09/2024.
//

import SwiftUI

struct RepositoryConfig {
    let appRepoName: String
    let appRepoOwner: String = "stef1949"
    let controllerRepoName: String
    let controllerRepoOwner: String = "stef1949"
    // Default values are less critical here if always injected, but still good practice
    static let defaultValues = RepositoryConfig(
        appRepoName: "stef1949/LumiFur",
        controllerRepoName: "stef1949/LumiFur_Controller"
    )
}

// 2. EnvironmentKey (can be private if only used within this file scope)
private struct RepositoryConfigurationKey: EnvironmentKey {
    static let defaultValue: RepositoryConfig = RepositoryConfig.defaultValues
}

// 3. Extension on EnvironmentValues
extension EnvironmentValues {
    var repositoryConfig: RepositoryConfig {
        get { self[RepositoryConfigurationKey.self] }
        set { self[RepositoryConfigurationKey.self] = newValue }
    }
}

@main
struct LumiFurApp: App {
    @StateObject private var appContext = LumiFurAppContext()

    let repositoryConfiguration = RepositoryConfig(
        appRepoName: "stef1949/LumiFur",          // App Repo
        controllerRepoName: "stef1949/LumiFur_Controller"  // Controller Repo
    )
    var body: some Scene {
        WindowGroup {
            RootView(appContext: appContext)
                .environment(\.repositoryConfig, repositoryConfiguration) // <<< CHECK THIS LINE
        }
        #if targetEnvironment(macCatalyst)
        .defaultSize(width: 1100, height: 720)
        .windowResizability(.contentMinSize)
        #endif
        .commands { AppCommands() }
    }
}

@MainActor
final class LumiFurAppContext: ObservableObject {
    let accessoryViewModel: AccessoryViewModel
    let watchConnectivityManager: WatchConnectivityManager

    init(
        accessoryViewModel: AccessoryViewModel = LumiFurAppContext.makeAccessoryViewModel(),
        watchConnectivityManager: WatchConnectivityManager = .shared
    ) {
        self.accessoryViewModel = accessoryViewModel
        self.watchConnectivityManager = watchConnectivityManager
        #if DEBUG
        if DemoMode.isActive { return }
        #endif
        self.watchConnectivityManager.attach(accessoryViewModel: accessoryViewModel)
        self.watchConnectivityManager.notifyWatchOfPhoneAppLaunch(from: accessoryViewModel)
    }

    private static func makeAccessoryViewModel() -> AccessoryViewModel {
        #if DEBUG
        if let mode = DemoMode.current { return .demo(mode) }
        #endif
        return AccessoryViewModel()
    }
}

struct RootView: View {
    @ObservedObject var appContext: LumiFurAppContext
    @StateObject private var releaseViewModel = ReleaseViewModel(
        appReleaseService: GitHubService(owner: "stef1949", repo: "LumiFur"),
        controllerReleaseService: GitHubService(owner: "stef1949", repo: "LumiFur_Controller")
    )
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false
    @AppStorage("completedOnboardingVersion") private var completedOnboardingVersion: String = ""
    // Persist the last app version that has acknowledged the "What's New" sheet.
    @AppStorage("lastAppVersion") private var lastAppVersion: String = ""
    // Get the current version from the bundle
    private let currentVersion: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    private let currentOnboardingVersion: String = "2026.06"
    @State private var showOnboarding: Bool = false
    // Controls whether to show the "What's New" sheet.
    @State private var showWhatsNew: Bool = false
    
    //@State private var showSplash = true
    
    var body: some View {
        /*
         ZStack{
         if showSplash {
         SplashView(showSplash: $showSplash)
         }
         */
        // RootView2()
        ContentView(bleModel: appContext.accessoryViewModel)
            #if DEBUG
            .preferredColorScheme(DemoMode.prefersDark ? .dark : nil)
            #endif
            #if targetEnvironment(macCatalyst)
            .sheet(isPresented: $showOnboarding, onDismiss: completeOnboarding) {
                OnboardingView(onComplete: completeOnboarding)
                    .frame(minWidth: 680, minHeight: 520)
            }
            #else
            .fullScreenCover(isPresented: $showOnboarding, onDismiss: completeOnboarding) {
                OnboardingView(onComplete: completeOnboarding)
            }
            #endif
            .sheet(isPresented: $showWhatsNew, onDismiss: markCurrentVersionSeen) {
                WhatsNew(
                    appReleases: releaseViewModel.appReleases,
                    isLoadingReleases: releaseViewModel.isLoadingAppReleases,
                    releaseError: releaseViewModel.appReleaseError,
                    onRetry: {
                        Task {
                            await releaseViewModel.loadAppReleases()
                        }
                    }
                )
            }
            .onAppear(perform: updateLaunchPresentation)
            .onChange(of: completedOnboardingVersion) { _, version in
                guard version == currentOnboardingVersion else { return }
                updateWhatsNewPresentation()
            }
            .task(id: showWhatsNew) {
                await loadWhatsNewReleasesIfNeeded()
            }
        // }
    }

    private func updateLaunchPresentation() {
        updateOnboardingPresentation()
        updateWhatsNewPresentation()
    }

    private func updateOnboardingPresentation() {
        showOnboarding = !hasSeenCurrentOnboarding
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
        completedOnboardingVersion = currentOnboardingVersion
        showOnboarding = false
        updateWhatsNewPresentation()
    }

    private func updateWhatsNewPresentation() {
        guard hasSeenCurrentOnboarding else {
            showWhatsNew = false
            return
        }

        guard !lastAppVersion.isEmpty else {
            markCurrentVersionSeen()
            return
        }

        showWhatsNew = lastAppVersion != currentVersion
    }

    private func markCurrentVersionSeen() {
        lastAppVersion = currentVersion
        showWhatsNew = false
    }

    private var hasSeenCurrentOnboarding: Bool {
        completedOnboardingVersion == currentOnboardingVersion
    }

    private func loadWhatsNewReleasesIfNeeded() async {
        guard showWhatsNew,
              releaseViewModel.appReleases.isEmpty,
              !releaseViewModel.isLoadingAppReleases else {
            return
        }

        await releaseViewModel.loadAppReleases()
    }
}
