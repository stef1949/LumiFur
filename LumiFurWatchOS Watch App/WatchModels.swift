import Foundation

enum WatchDestination: String, CaseIterable, Identifiable, Hashable {
    case faces
    case status
    case settings

    var id: Self { self }

    var title: String {
        switch self {
        case .faces: String(localized: "Faces", comment: "Watch row and screen title: the faces shown on the visor.")
        case .status: String(localized: "Status", comment: "Watch row and screen title.")
        case .settings: String(localized: "Settings", comment: "Watch row and screen title.")
        }
    }

    var subtitle: String {
        switch self {
        case .faces: String(localized: "Choose the active display", comment: "Watch row subtitle. Keep it short.")
        case .status: String(localized: "Temperature and connection", comment: "Watch row subtitle. Keep it short.")
        case .settings: String(localized: "Controller preferences", comment: "Watch row subtitle. Keep it short.")
        }
    }

    var systemImage: String {
        switch self {
        case .faces: "theatermasks.fill"
        case .status: "chart.xyaxis.line"
        case .settings: "gearshape.fill"
        }
    }
}

enum WatchSessionStatus: Equatable {
    case activating
    case reachable
    case unreachable
    case unsupported
    case failed(String)

    var title: String {
        switch self {
        case .activating: String(localized: "Connecting to iPhone", comment: "Watch headline. Keep it short.")
        case .reachable: String(localized: "iPhone Connected", comment: "Watch headline. Keep it short.")
        case .unreachable: String(localized: "iPhone Unavailable", comment: "Watch headline. Keep it short.")
        case .unsupported: String(localized: "Watch Connectivity Unavailable", comment: "Watch headline. Keep it short.")
        case .failed: String(localized: "Connection Error", comment: "Watch headline. Keep it short.")
        }
    }

    var systemImage: String {
        switch self {
        case .activating: "arrow.trianglehead.2.clockwise.rotate.90"
        case .reachable: "iphone.radiowaves.left.and.right"
        case .unreachable: "iphone.slash"
        case .unsupported: "exclamationmark.triangle"
        case .failed: "exclamationmark.circle"
        }
    }

    var isReachable: Bool {
        self == .reachable
    }
}

extension ConnectionState {
    var isInProgress: Bool {
        switch self {
        case .scanning, .connecting, .reconnecting:
            true
        default:
            false
        }
    }

    var isConnected: Bool {
        self == .connected
    }
}

struct TemperatureSample: Identifiable, Equatable {
    let timestamp: Date
    let temperatureC: Double

    var id: Date { timestamp }
}

enum FaceSelection {
    static func clamped(_ selection: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(selection, 1), count)
    }

    static func adjacent(to selection: Int, offset: Int, count: Int) -> Int? {
        guard count > 0, offset != 0 else { return nil }
        let current = clamped(selection, count: count)
        let next = clamped(current + offset, count: count)
        return next == current ? nil : next
    }
}

enum WristFlickDirection: Equatable {
    case left
    case right
}

struct WristFlickClassifier {
    let accelerationThreshold: Double
    let cooldown: TimeInterval
    private(set) var lastFlickAt: TimeInterval = -.infinity

    init(accelerationThreshold: Double = 1.2, cooldown: TimeInterval = 0.6) {
        self.accelerationThreshold = accelerationThreshold
        self.cooldown = cooldown
    }

    mutating func classify(accelerationX: Double, at timestamp: TimeInterval) -> WristFlickDirection? {
        guard timestamp - lastFlickAt >= cooldown else { return nil }

        if accelerationX <= -accelerationThreshold {
            lastFlickAt = timestamp
            return .left
        }

        if accelerationX >= accelerationThreshold {
            lastFlickAt = timestamp
            return .right
        }

        return nil
    }
}
