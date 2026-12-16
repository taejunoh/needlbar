import AppKit
import Foundation
import NeedlbarCore
import Testing
@testable import NeedlbarApp

// Whole-window pictures of the Menu Bar & Dashboard and System Info pages for a human to look at,
// drawn offscreen at 2x into the folder named by NEEDLBAR_REVIEW_PICTURES. Off unless that is set.
private func reviewPicturesFolder() -> URL? {
    ProcessInfo.processInfo.environment["NEEDLBAR_REVIEW_PICTURES"].map { URL(fileURLWithPath: $0, isDirectory: true) }
}

@Suite("SettingsReviewPictures", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsReviewPicturesTests {
    private func write(_ picture: NSBitmapImageRep?, _ name: String, _ appearance: NSAppearance.Name) throws {
        let folder = try #require(reviewPicturesFolder())
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let suffix = appearance == .darkAqua ? "dark" : "light"
        let bitmap = try #require(picture)
        let data = try #require(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: folder.appendingPathComponent("\(name)-\(suffix)-small.png"))
    }

    private func configure(_ host: SettingsOffscreenHost, _ change: (inout SystemMonitorConfiguration) -> Void) {
        var value = host.saved
        change(&value)
        host.configuration.setSystemMonitor(value)
        host.update()
        host.settle(0.4)
    }

    @Test(.enabled(if: reviewPicturesFolder() != nil))
    func theLayoutPage() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for (name, height) in [("layout-default", 560.0), ("layout-min", 440.0), ("layout-full", 1150.0)] {
                try SettingsOffscreenHost.with(height: CGFloat(height), appearance: appearance) { host in
                    try write(host.picture(scale: 2), name, appearance)
                }
            }
            try SettingsOffscreenHost.with(height: 1150, appearance: appearance) { host in
                configure(host) { value in
                    value.menuBarVisibleModules = Set(MonitorModuleID.allCases)
                    value.dashboardVisibleModules = Set(MonitorModuleID.allCases)
                    for provider in ProviderID.allCases { value.ai[provider]?.menuBarVisible = true; value.ai[provider]?.dashboardVisible = true }
                    value.localIPEnabled = true
                    value.publicIPEnabled = true
                }
                try write(host.picture(scale: 2), "layout-allon-full", appearance)
            }
            try SettingsOffscreenHost.with(height: 1150, appearance: appearance) { host in
                configure(host) { value in
                    for provider in ProviderID.allCases { value.ai[provider]?.menuBarVisible = false; value.ai[provider]?.dashboardVisible = false }
                }
                try write(host.picture(scale: 2), "layout-hidden-full", appearance)
            }
            try SettingsOffscreenHost.with(height: 1150, appearance: appearance) { host in
                host.drawFocused(row: "Disk")
                try write(host.picture(scale: 2), "layout-focused-row-full", appearance)
            }
            try SettingsOffscreenHost.with(height: 1150, appearance: appearance) { host in
                let frame = try #require(host.rowFrame("Disk"))
                let board = host.dragging(.modules, "cpu")
                try write(
                    host.pictureWhileHolding(board, at: NSPoint(x: frame.minX + 250, y: frame.midY), scale: 2),
                    "layout-drop-over-disk-full", appearance)
                SettingsDragState.shared.end()
            }
        }
    }

    @Test(.enabled(if: reviewPicturesFolder() != nil))
    func systemInfo() throws {
        let at = SettingsSystemInfoTests.sampledAt
        let cases: [(String, CombinedUsageSnapshot)] = [
            ("sysinfo-real", SettingsSystemInfoTests.sample()),
            ("sysinfo-stale", SettingsSystemInfoTests.sample(availability: .stale(lastSuccessfulAt: at), pressure: "warning")),
            ("sysinfo-empty", CombinedUsageSnapshot(system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:])),
        ]
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for (name, snapshot) in cases {
                try SettingsOffscreenHost.with(height: 1000, page: .systemInfo, appearance: appearance) { host in
                    host.update(snapshot: snapshot)
                    host.settle(0.4)
                    try write(host.picture(scale: 2), name, appearance)
                }
            }
        }
    }
}
