import AppKit
import Foundation
import NeedlbarWidgetSupport
import SwiftUI
import Testing

@testable import NeedlbarApp

/// The colour rule of spec 2026-12-15 section 1: data has one fixed colour, a second series is a grey
/// that also differs in form, and no hue other than status colours remains in the panel.
@Suite struct DesignStyleTests {
    private struct Resolved: Equatable {
        let red: Int, green: Int, blue: Int
        let alpha: Double
    }

    private static func resolve(_ colour: NSColor, _ name: NSAppearance.Name) -> Resolved? {
        guard let appearance = NSAppearance(named: name) else { return nil }
        var result: Resolved?
        appearance.performAsCurrentDrawingAppearance {
            guard let srgb = colour.usingColorSpace(.sRGB) else { return }
            func byte(_ value: CGFloat) -> Int { Int((value * 255).rounded()) }
            result = Resolved(
                red: byte(srgb.redComponent), green: byte(srgb.greenComponent), blue: byte(srgb.blueComponent),
                alpha: Double(srgb.alphaComponent))
        }
        return result
    }

    private static let appearances: [(name: NSAppearance.Name, dark: Bool)] = [(.aqua, false), (.darkAqua, true)]

    @Test func dataIsTheSameCobaltInEveryAppearance() throws {
        for entry in Self.appearances {
            let rgb = DesignTokens.data(dark: entry.dark)
            let value = try #require(Self.resolve(DesignStyle.dataNSColor(), entry.name))
            #expect(value == Resolved(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1), "\(entry.name.rawValue)")
        }
    }

    @Test func theGreyColoursTakeTheirOpacityFromTheTokensInEveryAppearanceAndContrast() throws {
        for entry in Self.appearances {
            for increased in [false, true] {
                let base = entry.dark ? 255 : 0
                let secondary = try #require(Self.resolve(DesignStyle.dataSecondaryNSColor { increased }, entry.name))
                let track = try #require(Self.resolve(DesignStyle.trackNSColor { increased }, entry.name))
                let plot = try #require(Self.resolve(DesignStyle.plotNSColor { increased }, entry.name))
                let label = "\(entry.name.rawValue), increased \(increased)"
                for value in [secondary, track, plot] {
                    #expect(value.red == base && value.green == base && value.blue == base, "\(label)")
                }
                #expect(abs(secondary.alpha - DesignTokens.dataSecondaryOpacity(dark: entry.dark, increasedContrast: increased)) < 0.005, "\(label)")
                #expect(abs(track.alpha - DesignTokens.trackOpacity(increasedContrast: increased)) < 0.005, "\(label)")
                #expect(abs(plot.alpha - DesignTokens.plotOpacity(increasedContrast: increased)) < 0.005, "\(label)")
            }
        }
    }

    @Test func theColoursOfTheDefaultsReadTheSystemSettingWithoutTrapping() throws {
        for entry in Self.appearances {
            #expect(Self.resolve(DesignStyle.trackNSColor(), entry.name) != nil)
        }
    }

    @Test func lastKnownOpacityFollowsTheEnvironmentsContrast() {
        #expect(DesignStyle.lastKnownOpacity(.standard) == 0.55)
        #expect(DesignStyle.lastKnownOpacity(.increased) == 0.70)
    }

    // MARK: Contrast

    /// The worst backdrops PR #100 measured behind the panel's text.
    private static let lightBackdrop = StatusPalette.RGB(0xF2, 0xF2, 0xF2)
    private static let darkBackdrop = StatusPalette.RGB(0x39, 0x39, 0x39)

    @Test func dataReachesThreeToOneOnTheWorstBackdrops() {
        let light = StatusStyleTests.contrast(DesignTokens.data(dark: false), Self.lightBackdrop)
        let dark = StatusStyleTests.contrast(DesignTokens.data(dark: true), Self.darkBackdrop)
        #expect(light >= 3, "data light on #F2F2F2 is \(light)")
        #expect(dark >= 3, "data dark on #393939 is \(dark)")
    }

    @Test func theSecondSeriesGreyReachesThreeToOneOnTheWorstBackdrops() {
        func over(_ backdrop: StatusPalette.RGB, base: Int, opacity: Double) -> StatusPalette.RGB {
            func channel(_ value: Int) -> Int { Int((opacity * Double(base) + (1 - opacity) * Double(value)).rounded()) }
            return .init(channel(backdrop.red), channel(backdrop.green), channel(backdrop.blue))
        }
        for increased in [false, true] {
            let light = over(Self.lightBackdrop, base: 0, opacity: DesignTokens.dataSecondaryOpacity(dark: false, increasedContrast: increased))
            let dark = over(Self.darkBackdrop, base: 255, opacity: DesignTokens.dataSecondaryOpacity(dark: true, increasedContrast: increased))
            #expect(StatusStyleTests.contrast(light, Self.lightBackdrop) >= 3 - 0.05, "light, increased \(increased)")
            #expect(StatusStyleTests.contrast(dark, Self.darkBackdrop) >= 3 - 0.05, "dark, increased \(increased)")
        }
    }

    // MARK: The colour rule in source

    /// Every Swift file under `Sources/Needlbar` outside `Analytics`, which keeps its own hues.
    private static func appSourceFiles() throws -> [(path: String, text: String)] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let sources = root.appendingPathComponent("Sources/Needlbar", isDirectory: true)
        let keys: [URLResourceKey] = [.isRegularFileKey]
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: keys))
        var files: [(String, String)] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let relative = String(url.path.dropFirst(sources.path.count + 1))
            guard !relative.hasPrefix("Analytics/") else { continue }
            files.append((relative, try String(contentsOf: url, encoding: .utf8)))
        }
        return files
    }

    @Test func noDataHueOtherThanTheDataColourRemainsOutsideAnalytics() throws {
        let files = try Self.appSourceFiles()
        #expect(files.count > 50, "the source walk found only \(files.count) files")
        // `Color.blue`, an implicit `.blue`, and the AppKit system hues. An identifier before the dot
        // (`rgb.green`, `srgb.blueComponent`) is a channel, not a colour.
        let hue = try NSRegularExpression(
            pattern: #"\bColor\.(blue|purple|cyan|green|orange)\b|(?<![A-Za-z0-9_\)\]])\.(blue|purple|cyan|green|orange)\b|\bsystem(Blue|Purple|Cyan|Green|Orange)\b"#)
        var found: [String] = []
        for (path, text) in files {
            for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                // Comments may name a colour; only code counts.
                let code = line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? String(line)
                if hue.firstMatch(in: code, range: NSRange(code.startIndex..., in: code)) != nil {
                    found.append("\(path):\(number + 1): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    @Test func theHueCheckWouldCatchTheOldSites() throws {
        let hue = try NSRegularExpression(
            pattern: #"\bColor\.(blue|purple|cyan|green|orange)\b|(?<![A-Za-z0-9_\)\]])\.(blue|purple|cyan|green|orange)\b|\bsystem(Blue|Purple|Cyan|Green|Orange)\b"#)
        func matches(_ line: String) -> Bool {
            hue.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
        }
        #expect(matches("tint: .blue)"))
        #expect(matches(".fill(Color.blue)"))
        #expect(matches("firstColor: .blue,"))
        #expect(matches("return .green }"))
        #expect(matches("NSColor.systemOrange"))
        #expect(!matches("blue: CGFloat(rgb.blue) / 255,"))
        #expect(!matches("green: CGFloat(rgb.green) / 255,"))
        #expect(!matches("srgb.greenComponent"))
    }
}
