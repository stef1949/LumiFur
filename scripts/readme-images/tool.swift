//  Helper for make.sh. Uses only what comes with macOS and Xcode.
//
//  tool pick iphone|watch <SDK version>     prints "<device type> <runtime>" for a new simulator
//  tool check iphone|watch <shot>           fails unless the shot shows the connected dashboard
//  tool compose <iphone> <watch> <output>   draws both shots in plain frames on a clear background
//  tool compare <old> <new>                 prints "same" or "changed"

import AppKit
import ImageIO
import UniformTypeIdentifiers

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

// MARK: - Simulators

struct SimulatorList: Decodable {
    struct DeviceType: Decodable { let name, identifier: String }
    struct Runtime: Decodable {
        let identifier, version: String
        let isAvailable: Bool
        let supportedDeviceTypes: [DeviceType]?
    }
    let runtimes: [Runtime]
}

/// The newest model that matches the first pattern with a match. Each pattern captures the model number.
func newestModel(_ types: [SimulatorList.DeviceType], _ patterns: [String]) -> SimulatorList.DeviceType? {
    for pattern in patterns {
        let regex = try! NSRegularExpression(pattern: pattern)
        let matches = types.compactMap { type -> (Int, SimulatorList.DeviceType)? in
            let name = type.name as NSString
            guard let match = regex.firstMatch(in: type.name, range: NSRange(location: 0, length: name.length)),
                  let number = Int(name.substring(with: match.range(at: 1))) else { return nil }
            return (number, type)
        }
        if let best = matches.max(by: { $0.0 < $1.0 }) { return best.1 }
    }
    return nil
}

func pick(_ kind: String, sdk: String) {
    let isPhone = kind == "iphone"
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    process.arguments = ["simctl", "list", "runtimes", "--json"]
    process.standardOutput = pipe
    do { try process.run() } catch { fail("Couldn't run simctl: \(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard let list = try? JSONDecoder().decode(SimulatorList.self, from: data) else { fail("Couldn't read the simulator list.") }

    let prefix = "com.apple.CoreSimulator.SimRuntime.\(isPhone ? "iOS" : "watchOS")-"
    let patterns = isPhone
        ? [#"^iPhone (\d+) Pro$"#, #"^iPhone (\d+)$"#]
        : [#"^Apple Watch Series (\d+) \(4[56]mm\)$"#, #"^Apple Watch Series (\d+) "#]
    for runtime in list.runtimes where runtime.isAvailable && runtime.identifier.hasPrefix(prefix) {
        // 27.2.1 matches the 27.2 SDK.
        guard runtime.version == sdk || runtime.version.hasPrefix(sdk + ".") else { continue }
        if let type = newestModel(runtime.supportedDeviceTypes ?? [], patterns) {
            print(type.identifier, runtime.identifier)
            return
        }
    }
    fail("No \(kind) simulator for version \(sdk).")
}

// MARK: - Pictures

struct Pixels {
    let image: CGImage
    let width, height: Int
    let data: [UInt8]

    init(_ path: String) {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("Can't read \(path).") }
        self.image = image
        width = image.width
        height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let context = makeContext(width: width, height: height, data: &data)
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.data = data
    }

    /// The share of pixels that match, between two heights measured from the top (0) to the bottom (1).
    func share(from top: Double = 0, to bottom: Double = 1, where matches: (Int, Int, Int) -> Bool) -> Double {
        let rows = Int(Double(height) * top)..<Int(Double(height) * bottom)
        var count = 0
        for index in (rows.lowerBound * width)..<(rows.upperBound * width)
        where matches(Int(data[index * 4]), Int(data[index * 4 + 1]), Int(data[index * 4 + 2])) { count += 1 }
        return Double(count) / Double(rows.count * width)
    }
}

func makeContext(width: Int, height: Int, data: UnsafeMutableRawPointer? = nil) -> CGContext {
    CGContext(
        data: data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

/// Rejects black, blank and wrong-size shots, and other screens such as onboarding.
func check(_ kind: String, _ path: String) {
    let shot = Pixels(path)
    let ratio = Double(shot.height) / Double(shot.width)
    let isPhone = kind == "iphone"
    guard isPhone ? (shot.width >= 1000 && (2.0...2.3).contains(ratio)) : (shot.width >= 350 && (1.1...1.35).contains(ratio)) else {
        fail("Wrong size: \(shot.width) x \(shot.height).")
    }
    // The green symbol next to "Connected".
    let green = shot.share(to: 0.5) { r, g, b in r < 90 && g > 170 && b < 130 }
    guard green > 0.0005 else { fail("The controller doesn't show as connected.") }
    if isPhone {
        // The selected face, a blue tile in the middle. Onboarding has blue only at the bottom.
        let blue = shot.share(from: 0.35, to: 0.7) { r, g, b in r < 70 && (90...180).contains(g) && b > 220 }
        guard blue > 0.02 else { fail("The selected face isn't showing.") }
        let light = shot.share { r, g, b in min(r, g, b) > 200 }
        guard light > 0.5 else { fail("The dashboard isn't in light mode.") }
    } else {
        let text = shot.share { r, g, b in min(r, g, b) > 200 }
        guard text > 0.01 else { fail("The Watch dashboard has no text.") }
    }
}

func compare(_ old: String, _ new: String) {
    let a = Pixels(old), b = Pixels(new)
    guard a.width == b.width, a.height == b.height else { return print("changed") }
    var different = 0
    for index in 0..<(a.width * a.height)
    where (0..<4).contains(where: { abs(Int(a.data[index * 4 + $0]) - Int(b.data[index * 4 + $0])) > 32 }) { different += 1 }
    FileHandle.standardError.write(Data("\(different) pixels differ.\n".utf8))
    // Glass and antialiasing differ a little in every run. A changed word is larger than this.
    print(different > 250 ? "changed" : "same")
}

func compose(phone phonePath: String, watch watchPath: String, to output: String) {
    let phone = Pixels(phonePath).image, watch = Pixels(watchPath).image
    let width = 1200
    let phoneWidth: CGFloat = 640, watchWidth: CGFloat = 370, bezel: CGFloat = 20, rim: CGFloat = 6
    let phoneHeight = (phoneWidth * CGFloat(phone.height) / CGFloat(phone.width)).rounded()
    let watchHeight = (watchWidth * CGFloat(watch.height) / CGFloat(watch.width)).rounded()
    let margin = bezel + rim + 4
    let context = makeContext(width: width, height: Int(phoneHeight + margin * 2))
    context.interpolationQuality = .high

    func fill(_ rect: CGRect, radius: CGFloat, gray: CGFloat) {
        context.setFillColor(CGColor(srgbRed: gray, green: gray, blue: gray * 1.02, alpha: 1))
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }

    /// The grey rim keeps the black body visible on GitHub's dark theme.
    func device(_ screen: CGRect, radius: CGFloat, bezel: CGFloat, content: () -> Void) {
        fill(screen.insetBy(dx: -bezel - rim, dy: -bezel - rim), radius: radius + bezel + rim, gray: 0.56)
        fill(screen.insetBy(dx: -bezel, dy: -bezel), radius: radius + bezel, gray: 0.03)
        context.saveGState()
        context.addPath(CGPath(roundedRect: screen, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.clip()
        content()
        context.restoreGState()
    }

    let watchBezel: CGFloat = 24
    let total = phoneWidth + bezel + rim + watchWidth * 0.78 + watchBezel + rim + 16
    let phoneScreen = CGRect(x: ((CGFloat(width) - total) / 2).rounded(), y: margin, width: phoneWidth, height: phoneHeight)
    for (y, height) in [(0.72, 0.045), (0.61, 0.075), (0.52, 0.075)] {
        fill(CGRect(x: phoneScreen.minX - bezel - rim - 4, y: phoneScreen.minY + phoneHeight * y, width: 12, height: phoneHeight * height), radius: 4, gray: 0.45)
    }
    fill(CGRect(x: phoneScreen.maxX + bezel + rim - 8, y: phoneScreen.minY + phoneHeight * 0.58, width: 12, height: phoneHeight * 0.11), radius: 4, gray: 0.45)
    device(phoneScreen, radius: 84, bezel: bezel) {
        context.draw(phone, in: phoneScreen)
        // Simulator screenshots leave out the Dynamic Island.
        fill(CGRect(x: phoneScreen.midX - 98, y: phoneScreen.maxY - 76, width: 196, height: 57), radius: 28.5, gray: 0)
    }

    let watchScreen = CGRect(x: phoneScreen.maxX + bezel + rim - watchWidth * 0.22, y: 150, width: watchWidth, height: watchHeight)
    let strap = CGRect(x: watchScreen.minX + 50, y: watchScreen.minY - 146, width: watchWidth - 100, height: watchHeight + 292)
    fill(strap.insetBy(dx: -3, dy: -3), radius: 47, gray: 0.56)
    fill(strap, radius: 44, gray: 0.27)
    fill(CGRect(x: watchScreen.maxX + watchBezel + rim - 6, y: watchScreen.minY + watchHeight * 0.58, width: 20, height: 72), radius: 8, gray: 0.45)
    device(watchScreen, radius: 84, bezel: watchBezel) {
        context.draw(watch, in: watchScreen)
        // The Watch simulator's clock can't be set, so draw a fixed time over it.
        let clock = CGRect(x: watchScreen.minX + watchWidth * 0.7, y: watchScreen.maxY - watchHeight * 0.14, width: watchWidth * 0.3, height: watchHeight * 0.14)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(clock)
        let text = NSAttributedString(string: "10:09", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: watchWidth * 0.083, weight: .medium), .foregroundColor: NSColor.white,
        ])
        let line = CTLineCreateWithAttributedString(text)
        let textWidth = CTLineGetTypographicBounds(line, nil, nil, nil)
        context.textPosition = CGPoint(x: watchScreen.maxX - watchWidth * 0.075 - textWidth, y: watchScreen.maxY - watchHeight * 0.13)
        CTLineDraw(line, context)
    }

    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("Can't draw the picture.") }
    // All five PNG filters, for the smallest file.
    let options = [kCGImagePropertyPNGDictionary: [kCGImagePropertyPNGCompressionFilter: 0xF8]] as CFDictionary
    CGImageDestinationAddImage(destination, image, options)
    guard CGImageDestinationFinalize(destination) else { fail("Can't write \(output).") }
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch (arguments.first, arguments.count) {
case ("pick", 3): pick(arguments[1], sdk: arguments[2])
case ("check", 3): check(arguments[1], arguments[2])
case ("compose", 4): compose(phone: arguments[1], watch: arguments[2], to: arguments[3])
case ("compare", 3): compare(arguments[1], arguments[2])
default: fail("Unknown command. See the top of tool.swift.")
}
