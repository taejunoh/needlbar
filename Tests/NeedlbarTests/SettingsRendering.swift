import AppKit
import SwiftUI
import Testing

/// Draws a Settings view offscreen at a size and appearance, for layout checks and for the
/// review images. The window is never ordered onto the screen.
@MainActor
enum SettingsRendering {
    static func bitmap<Content: View>(
        _ content: Content, size: NSSize, appearance: NSAppearance.Name
    ) throws -> NSBitmapImageRep {
        _ = NSApplication.shared
        let nativeAppearance = try #require(NSAppearance(named: appearance))
        let frame = NSRect(origin: .zero, size: size)
        let host = NSHostingView(rootView: content.frame(width: size.width, height: size.height))
        host.frame = frame
        host.appearance = nativeAppearance
        let window = NSWindow(
            contentRect: frame, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.appearance = nativeAppearance
        window.contentView = host
        defer { window.close() }
        for _ in 0..<6 {
            window.display()
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    /// True when the picture is more than one flat colour.
    static func hasInk(_ bitmap: NSBitmapImageRep) -> Bool {
        guard let first = bitmap.colorAt(x: 0, y: 0) else { return false }
        for y in stride(from: 0, to: bitmap.pixelsHigh, by: 3) {
            for x in stride(from: 0, to: bitmap.pixelsWide, by: 3) {
                if let colour = bitmap.colorAt(x: x, y: y), colour != first { return true }
            }
        }
        return false
    }
}
