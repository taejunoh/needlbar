import AppKit
import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

@Suite("ProviderBrandIconTests", .serialized)
@MainActor
struct ProviderBrandIconTests {
    @Test("packaged app resources select the signed resource bundle without evaluating SwiftPM fallback")
    func packagedProviderBrandResourcesSelectSignedBundle() throws {
        let fileManager = FileManager.default
        let fixtureRoot = fileManager.temporaryDirectory
            .appendingPathComponent("NeedlbarProviderBrandFixture-\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: fixtureRoot) }

        let appResourceURL = fixtureRoot
            .appendingPathComponent("Fixture.app", isDirectory: true)
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Resources", isDirectory: true)
        let providerBrandsURL = appResourceURL
            .appendingPathComponent("Needlbar_NeedlbarApp.bundle", isDirectory: true)
            .appendingPathComponent("ProviderBrands", isDirectory: true)
        try fileManager.createDirectory(at: providerBrandsURL, withIntermediateDirectories: true)

        let committedAssetURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Needlbar/Resources/ProviderBrands/provider-brand-cursor-2d.png")
        let fixtureAssetURL = providerBrandsURL.appendingPathComponent("provider-brand-cursor-2d.png")
        try fileManager.copyItem(at: committedAssetURL, to: fixtureAssetURL)

        let fallbackBundle = Bundle.main
        var fallbackEvaluations = 0
        func fallbackBundleWithEvaluation() -> Bundle {
            fallbackEvaluations += 1
            return fallbackBundle
        }
        let selectedBundle = ProviderBrandIcon.AssetLoader.resourceBundle(
            appResourceURL: appResourceURL,
            swiftPMBundle: fallbackBundleWithEvaluation()
        )

        #expect(selectedBundle.bundleURL.standardizedFileURL == providerBrandsURL.deletingLastPathComponent().standardizedFileURL)
        #expect(fallbackEvaluations == 0)

        let resourceURL = selectedBundle.url(
            forResource: "provider-brand-cursor-2d",
            withExtension: "png",
            subdirectory: "ProviderBrands"
        )
        #expect(resourceURL?.standardizedFileURL == fixtureAssetURL.standardizedFileURL)
        #expect(resourceURL.flatMap(NSImage.init(contentsOf:)) != nil)
    }

    @Test("missing packaged app resources lazily evaluate the SwiftPM fallback exactly once")
    func missingPackagedProviderBrandResourcesEvaluateFallbackOnce() {
        let missingAppResourceURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeedlbarProviderBrandMissing-\(UUID().uuidString)", isDirectory: true)
        let fallbackBundle = Bundle.main
        var fallbackEvaluations = 0
        func fallbackBundleWithEvaluation() -> Bundle {
            fallbackEvaluations += 1
            return fallbackBundle
        }

        let selectedBundle = ProviderBrandIcon.AssetLoader.resourceBundle(
            appResourceURL: missingAppResourceURL,
            swiftPMBundle: fallbackBundleWithEvaluation()
        )

        #expect(selectedBundle === fallbackBundle)
        #expect(fallbackEvaluations == 1)
    }

    @Test("catalogue maps every provider to its approved brand entry")
    func providerBrandCatalogueMapsEveryProviderToItsApprovedBrandEntry() {
        let claude = ProviderBrandIcon.catalogueEntry(for: .claude)
        #expect(claude.resourceID == nil, "Claude has no bundled image")
        #expect(claude.visibleProviderName == "Claude")
        #expect(claude.rendering == .systemMonochrome)
        #expect(claude.fallbackSymbol == "text.bubble.fill")

        let codex = ProviderBrandIcon.catalogueEntry(for: .codex)
        #expect(codex.resourceID == "provider-brand-openai-blossom")
        #expect(codex.visibleProviderName == "Codex")
        #expect(codex.rendering == .systemMonochrome)
        #expect(codex.fallbackSymbol == "chevron.left.forwardslash.chevron.right")

        let cursor = ProviderBrandIcon.catalogueEntry(for: .cursor)
        #expect(cursor.resourceID == "provider-brand-cursor-2d")
        #expect(cursor.visibleProviderName == "Grok")
        #expect(ProviderID.cursor.displayName == "Grok")
        #expect(MenuBarModule.cursor.title == "Grok")
        // Saved settings, the widget projection and the bridge still use this value.
        #expect(ProviderID.cursor.rawValue == "cursor")
        #expect(cursor.rendering == .systemMonochrome)
        #expect(cursor.fallbackSymbol == "cursorarrow")

        // Only Codex's official file carries built-in clear space to scale past.
        #expect(claude.imageScale == 1)
        #expect(codex.imageScale == 2)
        #expect(cursor.imageScale == 1)

        let gemini = ProviderBrandIcon.catalogueEntry(for: .gemini)
        #expect(gemini.resourceID == nil, "Gemini has no bundled image")
        #expect(gemini.visibleProviderName == "Gemini")
        #expect(ProviderID.gemini.displayName == "Gemini")
        #expect(ProviderID.gemini.rawValue == "gemini")
        let symbol = NSImage(systemSymbolName: gemini.fallbackSymbol, accessibilityDescription: nil)
        #expect(symbol != nil, "an unknown symbol name would draw nothing")
        #expect(!gemini.fallbackSymbol.contains("spark"), "the mark Google uses is a sparkle")
    }

    @Test("Codex image is enlarged, its fallback symbol is not")
    func codexImageScaleAppliesToTheImageOnly() {
        let image = NSImage(size: NSSize(width: 16, height: 16))
        let loaded = ProviderBrandIcon.plan(for: .codex, loader: .init { _ in .success(image) })
        #expect(loaded.image != nil)
        #expect(loaded.imageScale == 2)

        let missing = ProviderBrandIcon.plan(for: .codex, loader: .init { _ in .failure(.missing) })
        #expect(missing.image == nil)
        #expect(missing.imageScale == 1)
    }

    @Test("Codex plan uses the provider-specific visible label")
    func providerBrandCodexPlanUsesTheProviderSpecificVisibleLabel() {
        let plan = ProviderBrandIcon.plan(for: .codex, loader: .init { _ in
            .failure(.missing)
        }, accessibility: .labelled)

        #expect(plan.accessibilityLabel == "Codex")
        #expect(plan.accessibility == .labelled)
    }

    @Test("all providers use the fixed fitting frame and preserve source aspect ratio")
    func providerBrandPlansUseTheFixedFittingFrameAndPreserveSourceAspectRatio() throws {
        let sizes: [ProviderID: CGSize] = [
            .claude: CGSize(width: 937, height: 937),
            .codex: CGSize(width: 716, height: 716),
            .cursor: CGSize(width: 1401, height: 1597),
        ]

        for provider in [ProviderID.codex, .cursor] {
            let plan = ProviderBrandIcon.plan(for: provider, loader: .init { entry in
                let expected = ProviderBrandIcon.catalogueEntry(for: provider)
                #expect(entry == expected)
                return .success(NSImage(size: sizes[provider]!))
            })

            #expect(plan.frame == CGSize(width: 18, height: 18))
            #expect(plan.contentMode == .fit)
            let expectedRatio = sizes[provider]!.width / sizes[provider]!.height
            #expect(plan.sourceAspectRatio == expectedRatio)
            #expect(plan.image != nil)
            #expect(plan.fallbackSymbol == nil)
            #expect(plan.failure == nil)
        }
    }

    @Test("Claude is always the text.bubble.fill symbol and never loads an image")
    func providerBrandClaudeIsAlwaysTheSparklesSymbol() {
        var loads = 0
        for loaderResult in [Result<NSImage, ProviderBrandIcon.AssetFailure>.success(NSImage(size: CGSize(width: 10, height: 10))),
                             .failure(.missing)] {
            let plan = ProviderBrandIcon.plan(for: .claude, loader: .init { _ in
                loads += 1
                return loaderResult
            })
            #expect(plan.image == nil)
            #expect(plan.fallbackSymbol == "text.bubble.fill")
            #expect(plan.rendering == .systemMonochrome)
            #expect(plan.frame == CGSize(width: 18, height: 18))
            #expect(plan.accessibilityLabel == "Claude")
            #expect(plan.failure == nil)
            #expect(plan.sourceAspectRatio == nil)
        }
        #expect(loads == 0, "the catalogue entry has no resource to load")
    }

    @Test("missing malformed and incompatible assets retain fallback identity and frame")
    func providerBrandFailuresRetainFallbackIdentityAndFrame() {
        let failures: [ProviderBrandIcon.AssetFailure] = [.missing, .malformed, .incompatible]

        for failure in failures {
            let plan = ProviderBrandIcon.plan(for: .cursor, loader: .init { _ in
                .failure(failure)
            })

            #expect(plan.image == nil)
            #expect(plan.fallbackSymbol == "cursorarrow")
            #expect(plan.frame == CGSize(width: 18, height: 18))
            #expect(plan.contentMode == .fit)
            #expect(plan.failure == failure)
            #expect(plan.sourceAspectRatio == nil)
        }
    }

    @Test("zero and nonfinite image sizes become incompatible")
    func providerBrandInvalidImageSizesBecomeIncompatible() {
        let invalidSizes = [
            CGSize(width: 0, height: 10),
            CGSize(width: 10, height: 0),
            CGSize(width: CGFloat.infinity, height: 10),
            CGSize(width: 10, height: CGFloat.nan),
        ]

        for size in invalidSizes {
            let plan = ProviderBrandIcon.plan(for: .codex, loader: .init { _ in
                .success(NSImage(size: size))
            })
            #expect(plan.image == nil)
            #expect(plan.failure == .incompatible)
            #expect(plan.fallbackSymbol == "chevron.left.forwardslash.chevron.right")
        }
    }

    @Test("the bundled provider brand resources resolve")
    func bundledProviderBrandResourcesResolve() {
        for provider in [ProviderID.codex, .cursor] {
            let plan = ProviderBrandIcon.plan(for: provider)
            #expect(plan.image != nil)
            #expect(plan.failure == nil)
            #expect((plan.sourceAspectRatio ?? 0) > 0)
        }
        // Claude is a symbol, with no bundled image.
        let claude = ProviderBrandIcon.plan(for: .claude)
        #expect(claude.image == nil)
        #expect(claude.fallbackSymbol == "text.bubble.fill")
        #expect(claude.failure == nil)
    }

    @Test("decorative icons are hidden and labelled icons expose the provider label")
    func providerBrandAccessibilityPolicyDistinguishesDecorativeAndLabelled() {
        let decorative = ProviderBrandIcon.plan(for: .claude, loader: .init { _ in .failure(.missing) })
        #expect(decorative.accessibility == .decorative)
        #expect(decorative.accessibilityLabel == "Claude")

        let labelled = ProviderBrandIcon.plan(for: .claude, loader: .init { _ in .failure(.missing) }, accessibility: .labelled)
        #expect(labelled.accessibility == .labelled)
        #expect(labelled.accessibilityLabel == "Claude")
    }

    @Test("brand treatment is invariant across aqua and dark aqua")
    func providerBrandTreatmentIsInvariantAcrossAquaAndDarkAqua() {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = NSAppearance(named: name)!
            appearance.performAsCurrentDrawingAppearance {
                let claude = ProviderBrandIcon.plan(for: .claude)
                let codex = ProviderBrandIcon.plan(for: .codex)
                let cursor = ProviderBrandIcon.plan(for: .cursor)

                #expect(claude.rendering == .systemMonochrome)
                #expect(codex.rendering == .systemMonochrome)
                #expect(cursor.rendering == .systemMonochrome)
            }
        }
    }
}
