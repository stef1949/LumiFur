//
//  ControllerSetting.swift
//  LumiFur
//
//  The name, symbol and colour of each controller setting that appears in more than one place.
//

import SwiftUI

enum ControllerSetting: CaseIterable {
    case autoBrightness
    case mawBrightnessOverride
    case auroraMode
    case accelerometer
    case sleepMode

    var title: LocalizedStringResource {
        switch self {
        case .autoBrightness: "Auto-Brightness"
        case .mawBrightnessOverride: "Maw Brightness Override"
        case .auroraMode: "Aurora Mode"
        case .accelerometer: "Accelerometer"
        case .sleepMode: "Sleep Mode"
        }
    }

    var systemImage: String {
        switch self {
        case .autoBrightness: "sun.max.fill"
        case .mawBrightnessOverride: "mouth.fill"
        case .auroraMode: "sparkles"
        case .accelerometer: "gyroscope"
        case .sleepMode: "moon.fill"
        }
    }

    /// The colour of the icon tile. It helps to find a row; it doesn't show the setting's state.
    var tileColor: Color {
        switch self {
        case .autoBrightness, .mawBrightnessOverride: .orange
        case .auroraMode: .purple
        case .accelerometer: .teal
        case .sleepMode: .indigo
        }
    }
}

/// A white SF Symbol on a tinted rounded tile, matching the iOS Settings app.
struct SettingsIcon: View {
    let systemImage: String
    let color: Color

    #if targetEnvironment(macCatalyst)
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20
    #else
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 29
    #endif

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.58, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A list row label with a `SettingsIcon` tile, for toggles, pickers and navigation rows.
struct SettingsLabel: View {
    let title: LocalizedStringResource
    let icon: SettingsIcon

    init(_ title: LocalizedStringResource, systemImage: String, color: Color) {
        self.title = title
        self.icon = SettingsIcon(systemImage: systemImage, color: color)
    }

    init(_ setting: ControllerSetting) {
        self.init(setting.title, systemImage: setting.systemImage, color: setting.tileColor)
    }

    var body: some View {
        #if targetEnvironment(macCatalyst)
        // A Label's icon column in a Mac list is narrower than the tile.
        HStack(spacing: 8) {
            icon
            Text(title)
        }
        #else
        Label {
            Text(title)
        } icon: {
            icon
        }
        #endif
    }
}
