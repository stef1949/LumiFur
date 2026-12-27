//
//  Measurements.swift
//  LumiFur
//
//  How the controller's readings are described: signal, temperature and light.
//

import SwiftUI

/// Bluetooth signal strength in four steps. The exact dBm value belongs in Advanced only.
enum SignalLevel: Int, CaseIterable, Sendable {
    case weak, fair, good, strong

    static let symbolName = "cellularbars"

    /// –100 dBm and below is weak. –77.5 dBm and above is strong.
    init(rssi: Int) {
        switch Double(rssi + 100) / 30 {
        case ..<0.25: self = .weak
        case ..<0.5: self = .fair
        case ..<0.75: self = .good
        default: self = .strong
        }
    }

    /// Fills one more bar per step, for `Image(systemName:variableValue:)`.
    var fraction: Double { Double(rawValue + 1) / Double(Self.allCases.count) }

    var label: String {
        switch self {
        case .weak: String(localized: "Weak", comment: "Bluetooth signal strength. One short word.")
        case .fair: String(localized: "Fair", comment: "Bluetooth signal strength. One short word.")
        case .good: String(localized: "Good", comment: "Bluetooth signal strength. One short word.")
        case .strong: String(localized: "Strong", comment: "Bluetooth signal strength. One short word.")
        }
    }

    /// Whole phrases for VoiceOver, because adjectives change form in other languages.
    var spokenLabel: String {
        switch self {
        case .weak: String(localized: "Weak signal", comment: "Bluetooth signal strength, read by VoiceOver.")
        case .fair: String(localized: "Fair signal", comment: "Bluetooth signal strength, read by VoiceOver.")
        case .good: String(localized: "Good signal", comment: "Bluetooth signal strength, read by VoiceOver.")
        case .strong: String(localized: "Strong signal", comment: "Bluetooth signal strength, read by VoiceOver.")
        }
    }
}

/// The temperature unit chosen in Settings.
enum TempUnit: String, CaseIterable, Identifiable, Codable, Sendable {
    case celsius, fahrenheit

    /// Where the app saves the choice.
    static let storageKey = "tempUnit"

    var id: String { rawValue }

    var unit: UnitTemperature {
        switch self {
        case .celsius: return .celsius
        case .fahrenheit: return .fahrenheit
        }
    }

    var shortLabel: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }
}

enum Reading {
    static let temperatureSymbol = "thermometer.medium"
    static let lightSymbol = "sun.max"

    /// Whole degrees, for reading at a glance, such as "34 °C". Charts can ask for more digits.
    static func temperature(
        celsius: Double,
        unit: UnitTemperature = .celsius,
        fractionDigits: ClosedRange<Int> = 0...0
    ) -> String {
        // `.asProvided` keeps the unit chosen in the app. Without it, the region decides.
        Measurement(value: celsius, unit: UnitTemperature.celsius)
            .converted(to: unit)
            .formatted(.measurement(
                width: .abbreviated,
                usage: .asProvided,
                numberFormatStyle: .number.precision(.fractionLength(fractionDigits))
            ))
    }

    /// Ambient light, such as "120 lx".
    static func light(lux: Int) -> String {
        Measurement(value: Double(lux), unit: UnitIlluminance.lux)
            .formatted(.measurement(
                width: .abbreviated,
                usage: .asProvided,
                numberFormatStyle: .number.precision(.fractionLength(0))
            ))
    }
}

/// Signal bars on their own, for rows without room for the word.
struct SignalSymbol: View {
    let rssi: Int

    var body: some View {
        let level = SignalLevel(rssi: rssi)
        Image(systemName: SignalLevel.symbolName, variableValue: level.fraction)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text(verbatim: level.spokenLabel))
    }
}
