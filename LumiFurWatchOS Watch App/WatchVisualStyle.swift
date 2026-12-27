import SwiftUI

extension WatchSessionStatus {
    /// The same meanings as a controller connection: orange needs attention, grey is ordinary.
    var tint: Color {
        switch self {
        case .reachable: .green
        case .activating: .secondary
        case .unreachable, .unsupported, .failed: .orange
        }
    }
}
