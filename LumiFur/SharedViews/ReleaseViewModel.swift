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

    // MARK: - Initialization

    init(
        appReleaseService: GitHubService,
        controllerReleaseService: GitHubService
    ) {
        self.appReleaseService = appReleaseService
        self.controllerReleaseService = controllerReleaseService
    }
    
    // MARK: - Public Methods

    /// Asynchronously loads releases for the app repository.
    func loadAppReleases() async {
        guard !isLoadingAppReleases else { return }
        isLoadingAppReleases = true
        appReleaseError = nil
        // defer ensures the loading flag is reset when the function exits.
        defer { isLoadingAppReleases = false }

        let result = await fetchReleases(from: appReleaseService)
        
        switch result {
        case .success(let releases):
            self.appReleases = releases
        case .failure(let error):
            self.appReleaseError = error
        }
    }

    /// Asynchronously loads releases for the controller repository.
    func loadControllerReleases() async {
        guard !isLoadingControllerReleases else { return }
        isLoadingControllerReleases = true
        controllerReleaseError = nil
        defer { isLoadingControllerReleases = false }
        
        let result = await fetchReleases(from: controllerReleaseService)

        switch result {
        case .success(let releases):
            self.controllerReleases = releases
        case .failure(let error):
            self.controllerReleaseError = error
        }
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
            // Its own task, so closing or switching a screen doesn't show up as a failed load.
            let releases = try await Task { try await service.fetchReleases() }.value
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
