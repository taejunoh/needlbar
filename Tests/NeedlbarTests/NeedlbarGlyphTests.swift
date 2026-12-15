import AppKit
import Foundation
import Testing
@testable import NeedlbarApp

@Suite("NeedlbarGlyphTests", .serialized)
@MainActor
struct NeedlbarGlyphTests {
    /// Probe points in the 18 pt design box, y down. The image is rasterised at 36 px, so each
    /// point is read at twice its coordinate.
    private static let filled: [(String, CGPoint)] = [
        ("remaining arc", CGPoint(x: 6.48, y: 4.58)),
        ("used arc", CGPoint(x: 14.87, y: 6.21)),
        ("needle body", CGPoint(x: 10.5, y: 10.29)),
        ("hub centre", CGPoint(x: 9, y: 14)),
    ]
    private static let empty: [(String, CGPoint)] = [
        ("slot", CGPoint(x: 12.65, y: 4.96)),
        ("gap above the needle tip", CGPoint(x: 11.81, y: 7.05)),
        ("inside the arc, left", CGPoint(x: 1.53, y: 7.73)),
        ("below the arc, left", CGPoint(x: 4, y: 12)),
        ("top-left corner", CGPoint(x: 1, y: 1)),
    ]

    private func alpha(at point: CGPoint, in rep: NSBitmapImageRep) -> CGFloat {
        rep.colorAt(x: Int(point.x * 2), y: Int(point.y * 2))?.alphaComponent ?? -1
    }

    private func rasterise(_ image: NSImage) throws -> NSBitmapImageRep {
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        rep.size = NSSize(width: 18, height: 18)
        let context = try #require(NSGraphicsContext(bitmapImageRep: rep))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        image.draw(in: NSRect(x: 0, y: 0, width: 18, height: 18))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    @Test func templateImageIsEighteenPointsAndDescribed() {
        let image = NeedlbarGlyph.templateImage()
        #expect(image.isTemplate)
        #expect(image.size == NSSize(width: 18, height: 18))
        #expect(image.accessibilityDescription == "Needlbar")
    }

    @Test func filledAndEmptyProbePointsMatchTheDesign() throws {
        let image = NeedlbarGlyph.templateImage()
        let rep = try rasterise(image)
        for (name, point) in Self.filled {
            let value = alpha(at: point, in: rep)
            #expect(value > 0.9, "\(name) at \(point) should be filled, alpha \(value)")
        }
        for (name, point) in Self.empty {
            let value = alpha(at: point, in: rep)
            #expect(value < 0.1, "\(name) at \(point) should be empty, alpha \(value)")
        }
    }

    /// AppKit can call the drawing handler off the main thread; it must not trap on main-actor isolation.
    @Test func templateImageRasterisesFromABackgroundQueue() async throws {
        final class ImageBox: @unchecked Sendable {
            let image: NSImage
            init(_ image: NSImage) { self.image = image }
        }
        let box = ImageBox(NeedlbarGlyph.templateImage())
        let alpha: UInt8 = await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                var rect = NSRect(x: 0, y: 0, width: 36, height: 36)
                guard let cgImage = box.image.cgImage(forProposedRect: &rect, context: nil, hints: nil),
                      let context = CGContext(
                        data: nil, width: 36, height: 36, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                      ),
                      let data = context.data
                else {
                    continuation.resume(returning: 0)
                    return
                }
                context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 36, height: 36))
                // The hub centre (9, 14) in design points, at 2x; CGContext rows run bottom-up.
                let row = 36 - 1 - 28
                let offset = row * context.bytesPerRow + 18 * 4 + 3
                continuation.resume(returning: data.load(fromByteOffset: offset, as: UInt8.self))
            }
        }
        #expect(alpha > 230, "hub centre should be filled when drawn off the main thread, alpha \(alpha)")
    }

    @Test func pathFitsTheDesignBoxAndScales() {
        let box = NeedlbarGlyph.path().boundingBoxOfPath
        #expect(box.minX >= 0.9 && box.maxX <= 17.1)
        #expect(box.minY >= 2.9 && box.maxY <= 16.1)
        let doubled = NeedlbarGlyph.path(side: 36).boundingBoxOfPath
        #expect(abs(doubled.width - box.width * 2) < 0.01)
    }
}
