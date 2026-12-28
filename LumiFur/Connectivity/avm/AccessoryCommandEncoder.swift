import Foundation

// MARK: - ScrollMessageLimit

/// The visor's size limit for the custom message. The encoder and the message popover both use it.
enum ScrollMessageLimit {
    /// The most UTF-8 bytes of text that fit in one message. "ü" uses 2 bytes and an emoji 4 or more.
    static let maxBytes = 63

    /// The start of `text` that fits. It only cuts between whole characters, so accents and emoji stay complete.
    static func fittingPrefix(of text: String) -> Substring {
        var bytes = 0
        var end = text.startIndex
        while end < text.endIndex {
            bytes += text[end].utf8.count
            guard bytes <= maxBytes else { break }
            end = text.index(after: end)
        }
        return text[..<end]
    }

    static func isTooLong(_ text: String) -> Bool {
        text.utf8.count > maxBytes
    }

    /// The share of the space that is still free, from 1 (empty) to 0 (full or too long), rounded down to whole percent.
    static func freeShare(for text: String) -> Double {
        let free = max(0, maxBytes - text.utf8.count)
        return Double(free * 100 / maxBytes) / 100
    }
}

// MARK: - AccessoryCommandEncoder

/// Encodes UI actions into the BLE wire format expected by the accessory.
enum AccessoryCommandEncoder {
    static let requestHistoryCommand = Data([0x01])

    /// Encodes the config characteristic payload.
    static func accessorySettingsPayload(
        autoBrightness: Bool,
        accelerometerEnabled: Bool,
        sleepModeEnabled: Bool,
        auroraModeEnabled: Bool,
        staticColorEnabled: Bool, //FIX: Incorrect data type
        //NEW: Implement static color to payload
        mouthBrightnessOverrideEnabled: Bool,
        disableBleIndicatorLight: Bool,   // byte 6, NeoPixel off
        disableBleStatusIcon: Bool,       // byte 7, on-panel rune off
        waveshareBrightnessBoost: Bool,   // byte 8
        matrixRainInsteadOfPlasma: Bool,  // byte 9
        boopMode: UInt8                    // byte 10
    ) -> Data {
        Data([
            autoBrightness ? 1 : 0,
            accelerometerEnabled ? 1 : 0,
            sleepModeEnabled ? 1 : 0,
            auroraModeEnabled ? 1 : 0,
            staticColorEnabled ? 1: 0,
            mouthBrightnessOverrideEnabled ? 1: 0,
            disableBleIndicatorLight ? 1 : 0,        // 6
            disableBleStatusIcon ? 1 : 0,            // 7
            waveshareBrightnessBoost ? 1 : 0,        // 8
            matrixRainInsteadOfPlasma ? 1 : 0,       // 9
            boopMode                                  // 10
        ])
    }

    /// Encodes the config characteristic payload from a value-type configuration.
    static func accessorySettingsPayload(_ configuration: AccessoryConfiguration) -> Data {
        accessorySettingsPayload(
            autoBrightness: configuration.autoBrightness,
            accelerometerEnabled: configuration.accelerometerEnabled,
            sleepModeEnabled: configuration.sleepModeEnabled,
            auroraModeEnabled: configuration.auroraModeEnabled,
            staticColorEnabled: configuration.staticColorEnabled,
            mouthBrightnessOverrideEnabled: configuration.mouthBrightnessOverrideEnabled,
            disableBleIndicatorLight: configuration.disableBleIndicatorLight,
            disableBleStatusIcon: configuration.disableBleStatusIcon,
            waveshareBrightnessBoost: configuration.waveshareBrightnessBoost,
            matrixRainInsteadOfPlasma: configuration.matrixRainInsteadOfPlasma,
            boopMode: configuration.boopMode
        )
    }

    /// Encodes the currently selected face index.
    static func view(_ view: Int) -> Data {
        Data([UInt8(clamping: view)])
    }

    /// Encodes the scrolling text command. Text over `ScrollMessageLimit.maxBytes` is cut between whole characters.
    static func scrollText(_ text: String) -> Data {
        var packet = Data([0x01])
        packet.append(contentsOf: ScrollMessageLimit.fittingPrefix(of: text).utf8)
        return packet
    }

    /// Encodes the scrolling speed command. The visor accepts 1 to 500, and this packet has one byte for it.
    /// In the firmware the value is a delay, so a higher number scrolls more slowly.
    static func scrollSpeed(_ speed: UInt8) -> Data {
        Data([0x02, max(1, speed)])
    }

    /// Encodes the OTA start packet.
    static func otaStart(size: Int) -> Data {
        var payload = Data([0x01])
        var littleEndianSize = UInt32(size).littleEndian
        payload.append(Data(bytes: &littleEndianSize, count: MemoryLayout<UInt32>.size))
        return payload
    }

    /// Encodes an OTA data chunk.
    static func otaChunk(_ chunk: Data) -> Data {
        var payload = Data([0x02])
        payload.append(chunk)
        return payload
    }

    /// Encodes an OTA data chunk directly from a firmware buffer range to avoid an intermediate `subdata` copy.
    static func otaChunk(from firmwareData: Data, range: Range<Int>) -> Data {
        var payload = Data()
        payload.reserveCapacity(range.count + 1)
        payload.append(0x02)

        firmwareData.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            payload.append(
                baseAddress.advanced(by: range.lowerBound).assumingMemoryBound(to: UInt8.self),
                count: range.count
            )
        }

        return payload
    }

    /// Encodes the OTA completion packet.
    static func otaFinish() -> Data {
        Data([0x03])
    }

    /// Encodes the OTA abort packet.
    static func otaAbort() -> Data {
        Data([0x04])
    }
}
