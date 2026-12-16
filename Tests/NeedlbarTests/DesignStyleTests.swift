import AppKit
import Foundation
import NeedlbarWidgetSupport
import SwiftUI
import Testing

@testable import NeedlbarApp

/// The colour rule of spec 2026-12-15 section 1: data has one fixed colour, a second series is a grey
/// that also differs in form, and no hue other than status colours remains in the panel.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct DesignStyleTests {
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

    // MARK: The greys follow the environment

    private static func environment(dark: Bool, increased: Bool) -> EnvironmentValues {
        var environment = EnvironmentValues()
        environment.colorScheme = dark ? .dark : .light
        environment.designContrastOverride = increased ? .increased : .standard
        return environment
    }

    @Test func theGreysResolveFromTheEnvironmentsSchemeAndContrast() {
        let roles: [(DesignStyle.Grey, (Bool, Bool) -> Double)] = [
            (.dataSecondary, { DesignTokens.dataSecondaryOpacity(dark: $0, increasedContrast: $1) }),
            (.track, { DesignTokens.trackOpacity(dark: $0, increasedContrast: $1) }),
            (.plot, { DesignTokens.plotOpacity(increasedContrast: $1) }),
        ]
        for (role, expected) in roles {
            for dark in [false, true] {
                for increased in [false, true] {
                    let environment = Self.environment(dark: dark, increased: increased)
                    let resolved = role.color(in: environment).resolve(in: environment)
                    let base: Float = dark ? 1 : 0
                    let label = "\(role) dark \(dark) increased \(increased)"
                    #expect(abs(resolved.red - base) < 0.01 && abs(resolved.green - base) < 0.01 && abs(resolved.blue - base) < 0.01, "\(label)")
                    #expect(abs(Double(resolved.opacity) - expected(dark, increased)) < 0.005, "\(label)")
                }
            }
        }
    }

    @Test func theSeriesColoursComeFromTheSameTokens() {
        for dark in [false, true] {
            let environment = Self.environment(dark: dark, increased: false)
            let rgb = DesignTokens.data(dark: dark)
            let data = DesignStyle.Series.data.color(in: environment).resolve(in: environment)
            #expect(abs(Double(data.red) - Double(rgb.red) / 255) < 0.01, "red, dark \(dark)")
            #expect(abs(Double(data.green) - Double(rgb.green) / 255) < 0.01, "green, dark \(dark)")
            #expect(abs(Double(data.blue) - Double(rgb.blue) / 255) < 0.01, "blue, dark \(dark)")
            #expect(Double(data.opacity) == 1)
            #expect(
                DesignStyle.Series.dataSecondary.color(in: environment).resolve(in: environment).opacity
                    == DesignStyle.Grey.dataSecondary.color(in: environment).resolve(in: environment).opacity)
        }
    }

    @Test func lastKnownOpacityFollowsTheEnvironmentsContrast() {
        #expect(DesignStyle.lastKnownOpacity(in: Self.environment(dark: false, increased: false)) == 0.55)
        #expect(DesignStyle.lastKnownOpacity(in: Self.environment(dark: true, increased: false)) == 0.55)
        #expect(DesignStyle.lastKnownOpacity(in: Self.environment(dark: false, increased: true)) == 0.70)
        #expect(DesignStyle.lastKnownOpacity(in: Self.environment(dark: true, increased: true)) == 0.70)
    }

    // MARK: Drawn pixels change with the contrast environment

    /// A bitmap of `content` in an offscreen window, at 1x.
    private static func render<Content: View>(_ content: Content, width: Int, height: Int) throws -> NSBitmapImageRep {
        let hosting = NSHostingView(rootView: content.frame(width: CGFloat(width), height: CGFloat(height)))
        let frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        for _ in 0..<6 {
            window.display()
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        return bitmap
    }

    private static func pixel(_ bitmap: NSBitmapImageRep, _ x: Int, _ y: Int) throws -> (r: Int, g: Int, b: Int) {
        let colour = try #require(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB))
        return (Int((colour.redComponent * 255).rounded()), Int((colour.greenComponent * 255).rounded()),
                Int((colour.blueComponent * 255).rounded()))
    }

    private static func track(dark: Bool, increased: Bool) throws -> Int {
        let backdrop: Color = dark ? .black : .white
        let view = ZStack {
            backdrop
            Rectangle().fill(DesignStyle.track)
        }
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.designContrastOverride, increased ? .increased : .standard)
        return try pixel(render(view, width: 40, height: 40), 20, 20).r
    }

    @Test func aShapeFilledWithTheTrackChangesWithTheContrastEnvironment() throws {
        // Black at 10% over white is 230; at 20% it is 204.
        let lightStandard = try Self.track(dark: false, increased: false)
        let lightIncreased = try Self.track(dark: false, increased: true)
        #expect(abs(lightStandard - 230) <= 3, "light standard \(lightStandard)")
        #expect(abs(lightIncreased - 204) <= 3, "light increased \(lightIncreased)")
        // White at 10% over black is 26 in both: dark keeps 10% so the cobalt bar stays above 3:1.
        let darkStandard = try Self.track(dark: true, increased: false)
        let darkIncreased = try Self.track(dark: true, increased: true)
        #expect(abs(darkStandard - 26) <= 3, "dark standard \(darkStandard)")
        #expect(abs(darkIncreased - 26) <= 3, "dark increased \(darkIncreased)")
    }

    private static let chartWidth = 100
    private static let chartHeight = 40

    private static func chart(
        _ samples: [(Double?, Double?)], dark: Bool = false, increased: Bool = false
    ) throws -> NSBitmapImageRep {
        let backdrop: Color = dark ? .black : .white
        let view = ZStack {
            backdrop
            RecentTrendChart(samples: samples)
        }
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.designContrastOverride, increased ? .increased : .standard)
        return try render(view, width: chartWidth, height: chartHeight)
    }

    /// The darkest red channel in a column over some rows: the centre of a thin line.
    private static func darkest(_ bitmap: NSBitmapImageRep, x: Int, rows: ClosedRange<Int>) throws -> Int {
        try rows.map { try pixel(bitmap, x, $0).r }.min() ?? 255
    }

    @Test func theChartsPlotAndSecondSeriesLineChangeWithTheContrastEnvironment() throws {
        // Series 1 runs along the top edge and sets the scale; series 2 is a 1 pt line mid-plot.
        let samples: [(Double?, Double?)] = Array(repeating: (10, 5), count: 5)
        let standard = try Self.chart(samples)
        let increased = try Self.chart(samples, increased: true)
        let line = Self.chartHeight / 2
        let standardLine = try Self.darkest(standard, x: 50, rows: (line - 3)...(line + 2))
        let increasedLine = try Self.darkest(increased, x: 50, rows: (line - 3)...(line + 2))
        #expect(increasedLine < standardLine - 8, "series 2 line: standard \(standardLine), increased \(increasedLine)")

        // The plot background alone, from a chart whose only series is the unfilled second one.
        let plotOnly: [(Double?, Double?)] = Array(repeating: (nil, 10), count: 5)
        let plotStandard = try Self.pixel(Self.chart(plotOnly), 50, Self.chartHeight - 3).r
        let plotIncreased = try Self.pixel(Self.chart(plotOnly, increased: true), 50, Self.chartHeight - 3).r
        // Black at 4.5% over white is 243; at 8% it is 235.
        #expect(abs(plotStandard - 243) <= 3, "plot standard \(plotStandard)")
        #expect(abs(plotIncreased - 235) <= 3, "plot increased \(plotIncreased)")
    }

    @Test func onlyTheFirstSeriesFillsTheAreaUnderItsLine() throws {
        let first = try Self.chart(Array(repeating: (10, nil), count: 5))
        let second = try Self.chart(Array(repeating: (nil, 10), count: 5))
        let bottom = Self.chartHeight - 3
        let withFill = try Self.pixel(first, 50, bottom)
        let withoutFill = try Self.pixel(second, 50, bottom)
        // 12% of the cobalt over the plot makes the pixel blue-ish; the second series leaves the
        // plot grey.
        #expect(withFill.b - withFill.r >= 10, "series 1 fill pixel \(withFill)")
        #expect(abs(withoutFill.b - withoutFill.r) <= 2, "series 2 pixel \(withoutFill)")
    }

    @Test func aPeakAtTheTopEdgeIsDrawnWholeInsideThePlot() throws {
        // A 40 pt plot keeps its lines 3 pt in from the top and bottom, so the 1.5 pt line of a
        // sample at the maximum is not cut in half by the edge.
        #expect(RecentTrendChart.verticalInset(height: 40) == 3)
        #expect(RecentTrendChart.verticalInset(height: 28) == 3)
        #expect(RecentTrendChart.verticalInset(height: 14) == 2)
        let bitmap = try Self.chart(Array(repeating: (10, nil), count: 5))
        let aboveTheLine = try Self.darkest(bitmap, x: 50, rows: 0...1)
        let atTheLine = try Self.darkest(bitmap, x: 50, rows: 2...4)
        // The plot is nearly white (243); the cobalt line has a low red channel.
        #expect(aboveTheLine > 230, "rows 0 to 1 are \(aboveTheLine)")
        #expect(atTheLine < 150, "rows 2 to 4 are \(atTheLine)")
    }

    @Test func allZeroDataDrawsABaselineAndNoDataStaysBlank() throws {
        // A plot 40 high with 3 pt of inset: the baseline is at row 37.
        let zeros = try Self.chart(Array(repeating: (0, 0), count: 5))
        let baseline = try Self.darkest(zeros, x: 50, rows: 35...38)
        #expect(baseline < 150, "the baseline's darkest pixel is \(baseline)")
        // Nothing but the plot elsewhere in the column.
        #expect(try Self.darkest(zeros, x: 50, rows: 4...30) > 230)
        // No sample at all: the plot, and no line.
        let blank = try Self.chart(Array(repeating: (nil, nil), count: 5))
        #expect(try Self.darkest(blank, x: 50, rows: 0...39) > 230, "an empty plot is blank")
        #expect(try Self.darkest(try Self.chart([]), x: 50, rows: 0...39) > 230)
    }

    @Test func aSingleSampleBetweenGapsDrawsADot() throws {
        // Index 2 of 5 is at x = 50; its neighbours are gaps, so no line joins it to anything.
        let samples: [(Double?, Double?)] = [(nil, nil), (nil, nil), (10, nil), (nil, nil), (nil, nil)]
        let bitmap = try Self.chart(samples)
        // At the top of the scale: the dot is centred 3 pt in, 3 pt across.
        let dot = try Self.darkest(bitmap, x: 50, rows: 2...4)
        #expect(dot < 150, "the dot's darkest pixel is \(dot)")
        // Not a line: two columns away the plot is untouched.
        #expect(try Self.darkest(bitmap, x: 58, rows: 0...39) > 230)
        // A second series' dot is drawn too, in its grey.
        let second = try Self.chart([(nil, nil), (nil, nil), (nil, 10), (nil, nil), (nil, nil)])
        #expect(try Self.darkest(second, x: 50, rows: 2...4) < 200)
    }

    @Test func theTwoSeriesDifferInFormAsWellAsColour() {
        let first = TrendSeriesStyle.first
        let second = TrendSeriesStyle.second
        #expect(first.series == .data && second.series == .dataSecondary)
        #expect(first.lineWidth == 1.5 && second.lineWidth == 1)
        #expect(first.areaOpacity == 0.12)
        #expect(second.areaOpacity == nil)
    }

    // MARK: Contrast

    /// The worst backdrops PR #100 measured behind the panel's text.
    private static let lightBackdrop = StatusPalette.RGB(0xF2, 0xF2, 0xF2)
    private static let darkBackdrop = StatusPalette.RGB(0x39, 0x39, 0x39)

    @Test func buttonTextReachesFourPointFiveToOneOnTheWorstBackdrops() {
        let light = DesignTokens.action(dark: false), dark = DesignTokens.action(dark: true)
        let onLight = StatusStyleTests.contrast(.init(light.red, light.green, light.blue), Self.lightBackdrop)
        let onDark = StatusStyleTests.contrast(.init(dark.red, dark.green, dark.blue), Self.darkBackdrop)
        #expect(onLight >= 4.5, "\(onLight)")
        #expect(onDark >= 4.5, "\(onDark)")
    }

    /// The panel's buttons keep their colour in a window that is not active, where a borderless
    /// button turns grey.
    @Test func panelButtonsAreBlueInAnInactiveWindow() throws {
        func bluest(_ enabled: Bool) throws -> CGFloat {
            let view = Button("Check now") {}.buttonStyle(DashboardActionButtonStyle()).font(.caption)
                .disabled(!enabled).padding(8).background(Color.white)
            let host = NSHostingView(rootView: view)
            host.appearance = NSAppearance(named: .aqua)
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            defer { window.close() }
            host.layoutSubtreeIfNeeded()
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            var most: CGFloat = 0
            for y in 0..<bitmap.pixelsHigh {
                for x in 0..<bitmap.pixelsWide {
                    guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    most = max(most, c.blueComponent - c.redComponent)
                }
            }
            return most
        }
        let enabled = try bluest(true), disabled = try bluest(false)
        #expect(enabled > 0.4, "\(enabled)")
        #expect(disabled < 0.1, "\(disabled)")
    }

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
            #expect(StatusStyleTests.contrast(light, Self.lightBackdrop) >= 3.2, "light, increased \(increased)")
            #expect(StatusStyleTests.contrast(dark, Self.darkBackdrop) >= 3.2, "dark, increased \(increased)")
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

    /// Hues that would make a bar read as a status or follow the system accent.
    private static let huePattern =
        #"\bColor\.(blue|purple|cyan|green|orange|red|yellow|teal|indigo|mint|pink|brown|accentColor)\b"#
        + #"|(?<![A-Za-z0-9_\)\]])\.(blue|purple|cyan|green|orange|red|yellow|teal|indigo|mint|pink|brown|tint|accentColor)\b"#
        + #"|\bsystem(Blue|Purple|Cyan|Green|Orange|Red|Yellow|Teal|Indigo|Mint|Pink|Brown)\b|\bcontrolAccentColor\b"#

    /// The only places outside `Analytics` allowed to use one. Each must still match a line, so the
    /// list cannot go stale. Genuine status colours are not here: they come from `StatusPalette`.
    private static let allowedHueUses: [(file: String, line: String, why: String)] = [
        ("Settings/SettingsStudioComponents.swift", "Color.accentColor",
         "the Settings sidebar selection, where AppKit puts the accent"),
        ("Modules/Overview/SevenDayUsageChart.swift", ".stroke(.tint",
         "an unused chart in OverviewPopoverView, which nothing in the app shows"),
    ]

    private static func hueHits(in files: [(path: String, text: String)]) throws -> [(path: String, line: String, number: Int)] {
        let hue = try NSRegularExpression(pattern: huePattern)
        var hits: [(String, String, Int)] = []
        for (path, text) in files {
            for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                // Comments may name a colour; only code counts.
                let code = line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? String(line)
                if hue.firstMatch(in: code, range: NSRange(code.startIndex..., in: code)) != nil {
                    hits.append((path, code.trimmingCharacters(in: .whitespaces), index + 1))
                }
            }
        }
        return hits
    }

    @Test func noHueOrAccentRemainsOutsideAnalyticsExceptTheAllowedUses() throws {
        let files = try Self.appSourceFiles()
        #expect(files.count > 50, "the source walk found only \(files.count) files")
        let hits = try Self.hueHits(in: files)
        let unexpected = hits.filter { hit in
            !Self.allowedHueUses.contains { $0.file == hit.path && hit.line.contains($0.line) }
        }
        #expect(unexpected.isEmpty, "\(unexpected.map { "\($0.path):\($0.number): \($0.line)" }.joined(separator: "\n"))")
        for allowed in Self.allowedHueUses {
            #expect(
                hits.contains { $0.path == allowed.file && $0.line.contains(allowed.line) },
                "allowlist entry no longer matches: \(allowed.file) \(allowed.line) (\(allowed.why))")
        }
    }

    @Test func theHueCheckWouldCatchTheOldSitesAndTheAccent() throws {
        let hue = try NSRegularExpression(pattern: Self.huePattern)
        func matches(_ line: String) -> Bool {
            hue.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
        }
        for line in [
            "tint: .blue)", ".fill(Color.blue)", "return .green }", "NSColor.systemOrange",
            ".foregroundStyle(.tint)", ".fill(.tint)", "Color.accentColor", ".tint(Color.red)",
            ".foregroundStyle(.red)", "Color.yellow", "x: .teal", "Color.indigo", ".mint", "Color.pink",
            "NSColor.controlAccentColor",
        ] {
            #expect(matches(line), "should flag: \(line)")
        }
        for line in [
            "blue: CGFloat(rgb.blue) / 255,", "green: CGFloat(rgb.green) / 255,", "srgb.greenComponent",
            "rgb.red", "let red = 1", "Color.statusText(.warning)", ".foregroundStyle(.secondary)",
        ] {
            #expect(!matches(line), "should not flag: \(line)")
        }
    }
}
