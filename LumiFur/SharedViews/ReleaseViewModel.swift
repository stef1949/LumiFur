import SwiftUI

// MARK: - Release View Model

@MainActor
final class ReleaseViewModel: ObservableObject {
    // MARK: - Published Properties
    
    // State properties remain the same, with private setters for safety.
    @Published private(set) var appReleases: [GitHubRelease] = []
    @Published private(set) var isLoadingAppReleases: Bool = false
    @Published private(set) var appReleaseError: NetworkError?

    @Published private(set) var controllerReleases: [GitHubRelease] = []
    @Published private(set) var isLoadingControllerReleases: Bool = false
    @Published private(set) var controllerReleaseError: NetworkError?

    // MARK: - Private Properties
    
    private let appReleaseService: GitHubService
    private let controllerReleaseService: GitHubService
    private var appLoad: Task<Void, Never>?
    private var controllerLoad: Task<Void, Never>?

    // MARK: - Initialization

    init(
        appReleaseService: GitHubService,
        controllerReleaseService: GitHubService
    ) {
        self.appReleaseService = appReleaseService
        self.controllerReleaseService = controllerReleaseService
    }
    
    // MARK: - Public Methods

    /// Each load runs in its own task: closing or switching a screen doesn't show up as a failed
    /// load, and a second caller waits for the load that is already running.
    func loadAppReleases() async {
        if let appLoad { return await appLoad.value }
        let load = Task {
            isLoadingAppReleases = true
            appReleaseError = nil
            switch await fetchReleases(from: appReleaseService) {
            case .success(let releases): appReleases = releases
            case .failure(let error): appReleaseError = error
            }
            isLoadingAppReleases = false
            appLoad = nil
        }
        appLoad = load
        await load.value
    }

    func loadControllerReleases() async {
        if let controllerLoad { return await controllerLoad.value }
        let load = Task {
            isLoadingControllerReleases = true
            controllerReleaseError = nil
            switch await fetchReleases(from: controllerReleaseService) {
            case .success(let releases): controllerReleases = releases
            case .failure(let error): controllerReleaseError = error
            }
            isLoadingControllerReleases = false
            controllerLoad = nil
        }
        controllerLoad = load
        await load.value
    }

    func loadControllerReleasesIfNeeded() async {
        guard controllerReleases.isEmpty else { return }
        await loadControllerReleases()
    }

    var latestControllerRelease: GitHubRelease? {
        controllerReleases.max { left, right in
            let leftVersion = left.semanticVersion
            let rightVersion = right.semanticVersion

            switch (leftVersion, rightVersion) {
            case let (left?, right?):
                return left < right
            default:
                return left.publishedAt < right.publishedAt
            }
        }
    }

    // MARK: - Private Helper

    /// A generic, reusable function that fetches releases and returns a Result.
    /// This removes all direct state mutation, fixing the compiler errors.
    private func fetchReleases(from service: GitHubService) async -> Result<[GitHubRelease], NetworkError> {
        do {
            let releases = try await service.fetchReleases()
            return .success(releases)
        } catch let networkError as NetworkError {
            // If it's already a NetworkError, pass it along.
            return .failure(networkError)
        } catch {
            // If it's some other unexpected error, wrap it in our custom type.
            return .failure(.other(error))
        }
    }
}
