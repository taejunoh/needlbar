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

    /// The share of sampled pixels in `rect` (pixels, from the top left) that differ from the pixel
    /// at the rectangle's bottom right corner, which is the surface behind the content. A blank
    /// page, or a rectangle that holds only the surface, gives 0.
    static func inkShare(_ bitmap: NSBitmapImageRep, in rect: NSRect) -> Double {
        let x0 = max(0, Int(rect.minX)), x1 = min(bitmap.pixelsWide, Int(rect.maxX))
        let y0 = max(0, Int(rect.minY)), y1 = min(bitmap.pixelsHigh, Int(rect.maxY))
        guard x1 > x0 + 1, y1 > y0 + 1,
              let base = bitmap.colorAt(x: x1 - 1, y: y1 - 1)?.usingColorSpace(.deviceRGB) else { return 0 }
        var ink = 0, total = 0
        for y in stride(from: y0, to: y1, by: 2) {
            for x in stride(from: x0, to: x1, by: 2) {
                guard let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                total += 1
                let difference = max(
                    abs(colour.redComponent - base.redComponent), abs(colour.greenComponent - base.greenComponent),
                    abs(colour.blueComponent - base.blueComponent))
                if difference > 0.02 { ink += 1 }
            }
        }
        return total == 0 ? 0 : Double(ink) / Double(total)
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
