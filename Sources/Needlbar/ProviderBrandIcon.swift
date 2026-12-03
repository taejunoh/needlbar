import AppKit
import OSLog
import SwiftUI
import NeedlbarCore

/// The single provider-to-brand mapping used by provider-facing SwiftUI views.
@MainActor
struct ProviderBrandIcon: View {
    enum Rendering: Equatable {
        case systemMonochrome
    }

    enum ContentMode: Equatable {
        case fit
    }

    enum Accessibility: Equatable {
        case decorative
        case labelled
    }

    enum AssetFailure: String, CaseIterable, Equatable, Error {
        case missing
        case malformed
        case incompatible
    }

    struct CatalogueEntry: Equatable {
        /// `nil` for a provider shown only as `fallbackSymbol`, with no bundled image.
        let resourceID: String?
        let visibleProviderName: String
        let rendering: Rendering
        let fallbackSymbol: String
        /// How much to enlarge the bundled image inside the icon frame, for an official
        /// file with built-in clear space. The file itself stays unmodified.
        let imageScale: CGFloat

        init(
            resourceID: String?,
            visibleProviderName: String,
            rendering: Rendering,
            fallbackSymbol: String,
            imageScale: CGFloat = 1
        ) {
            self.resourceID = resourceID
            self.visibleProviderName = visibleProviderName
            self.rendering = rendering
            self.fallbackSymbol = fallbackSymbol
            self.imageScale = imageScale
        }
    }

    struct Plan {
        let image: NSImage?
        let frame: CGSize
        let contentMode: ContentMode
        let sourceAspectRatio: CGFloat?
        let rendering: Rendering
        let fallbackSymbol: String?
        let accessibilityLabel: String
        let accessibility: Accessibility
        let failure: AssetFailure?
        /// Applies to `image` only; a symbol always fills the frame.
        let imageScale: CGFloat

        init(
            image: NSImage?,
            imageScale: CGFloat = 1,
            sourceAspectRatio: CGFloat?,
            rendering: Rendering,
            fallbackSymbol: String?,
            accessibilityLabel: String,
            accessibility: Accessibility,
            failure: AssetFailure?
        ) {
            self.image = image
            self.imageScale = imageScale
            self.frame = CGSize(width: 18, height: 18)
            self.contentMode = .fit
            self.sourceAspectRatio = sourceAspectRatio
            self.rendering = rendering
            self.fallbackSymbol = fallbackSymbol
            self.accessibilityLabel = accessibilityLabel
            self.accessibility = accessibility
            self.failure = failure
        }
    }

    struct AssetLoader {
        let load: (CatalogueEntry) -> Result<NSImage, AssetFailure>

        init(load: @escaping (CatalogueEntry) -> Result<NSImage, AssetFailure>) {
            self.load = load
        }

        static func resourceBundle(
            appResourceURL: URL?,
            swiftPMBundle: @autoclosure () -> Bundle
        ) -> Bundle {
            if let appResourceURL,
               let packagedBundle = Bundle(
                url: appResourceURL.appendingPathComponent(
                    "Needlbar_NeedlbarApp.bundle",
                    isDirectory: true
                )
               ) {
                return packagedBundle
            }

            return swiftPMBundle()
        }

        @MainActor
        static let bundle = AssetLoader { entry in
            let resourceBundle = ProviderBrandIcon.AssetLoader.resourceBundle(
                appResourceURL: Bundle.main.resourceURL,
                swiftPMBundle: Bundle.module
            )

            guard let resourceID = entry.resourceID, let url = resourceBundle.url(
                forResource: resourceID,
                withExtension: "png",
                subdirectory: "ProviderBrands"
            ) else {
                return .failure(.missing)
            }

            guard let image = NSImage(contentsOf: url) else {
                return .failure(.malformed)
            }

            guard ProviderBrandIcon.isCompatible(image) else {
                return .failure(.incompatible)
            }

            return .success(image)
        }
    }

    static let catalogue: [ProviderID: CatalogueEntry] = [
        // A generic symbol: Needlbar does not ship Anthropic's mark.
        .claude: CatalogueEntry(
            resourceID: nil,
            visibleProviderName: "Claude",
            rendering: .systemMonochrome,
            fallbackSymbol: "text.bubble.fill"
        ),
        .codex: CatalogueEntry(
            resourceID: "provider-brand-openai-blossom",
            visibleProviderName: "Codex",
            rendering: .systemMonochrome,
            fallbackSymbol: "chevron.left.forwardslash.chevron.right",
            // OpenAI's Blossom file is 716 px square with the mark in the middle 356 px.
            imageScale: 2
        ),
        .cursor: CatalogueEntry(
            resourceID: "provider-brand-cursor-2d",
            visibleProviderName: "Grok",
            rendering: .systemMonochrome,
            fallbackSymbol: "cursorarrow"
        ),
        // A generic symbol: Needlbar does not ship Google's mark.
        .gemini: CatalogueEntry(
            resourceID: nil,
            visibleProviderName: "Gemini",
            rendering: .systemMonochrome,
            fallbackSymbol: "square.stack.3d.up.fill"
        ),
    ]

    static let iconFrame = CGSize(width: 18, height: 18)

    private static let logger = Logger(subsystem: "com.taejunoh.needlbar", category: "ProviderBrandIcon")
    private static let diagnosticsLock = NSLock()
    private static var recordedFailures = Set<String>()

    private let planValue: Plan
    private let providerValue: ProviderID
    private let catalogueEntryValue: CatalogueEntry

    init(
        provider: ProviderID,
        loader: AssetLoader = .bundle,
        accessibility: Accessibility = .decorative
    ) {
        providerValue = provider
        catalogueEntryValue = Self.catalogueEntry(for: provider)
        planValue = Self.plan(for: provider, loader: loader, accessibility: accessibility)
    }

    var plan: Plan { planValue }

    static func catalogueEntry(for provider: ProviderID) -> CatalogueEntry {
        // The switch makes an omitted provider fail at compile time when ProviderID grows.
        switch provider {
        case .claude: return catalogue[.claude]!
        case .codex: return catalogue[.codex]!
        case .cursor: return catalogue[.cursor]!
        case .gemini: return catalogue[.gemini]!
        }
    }

    static func plan(
        for provider: ProviderID,
        loader: AssetLoader = .bundle,
        accessibility: Accessibility = .decorative
    ) -> Plan {
        let entry = catalogueEntry(for: provider)
        guard entry.resourceID != nil else {
            return symbolPlan(entry: entry, accessibility: accessibility)
        }
        let loaded: Result<NSImage, AssetFailure> = loader.load(entry)

        switch loaded {
        case let .success(image) where isCompatible(image):
            let size = image.size
            return Plan(
                image: image,
                imageScale: entry.imageScale,
                sourceAspectRatio: size.width / size.height,
                rendering: entry.rendering,
                fallbackSymbol: nil,
                accessibilityLabel: entry.visibleProviderName,
                accessibility: accessibility,
                failure: nil
            )
        case .success:
            return fallbackPlan(entry: entry, accessibility: accessibility, failure: .incompatible)
        case let .failure(failure):
            return fallbackPlan(entry: entry, accessibility: accessibility, failure: failure)
        }
    }

    @ViewBuilder
    var body: some View {
        iconView
            .frame(width: planValue.frame.width, height: planValue.frame.height)
            .applyAccessibility(planValue.accessibility, label: planValue.accessibilityLabel)
            .onAppear {
                guard let failure = planValue.failure else { return }
                Self.recordFailure(failure, provider: providerValue, entry: catalogueEntryValue)
            }
    }

    @ViewBuilder
    private var iconView: some View {
        if let image = planValue.image {
            Image(nsImage: image)
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .scaleEffect(planValue.imageScale)
                .foregroundStyle(Color.primary)
        } else {
            Image(systemName: planValue.fallbackSymbol ?? "questionmark")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .foregroundStyle(Color.primary)
        }
    }

    /// A provider with no bundled image: the symbol is the icon, not a fallback, so no failure.
    private static func symbolPlan(entry: CatalogueEntry, accessibility: Accessibility) -> Plan {
        Plan(
            image: nil,
            sourceAspectRatio: nil,
            rendering: entry.rendering,
            fallbackSymbol: entry.fallbackSymbol,
            accessibilityLabel: entry.visibleProviderName,
            accessibility: accessibility,
            failure: nil
        )
    }

    private static func fallbackPlan(
        entry: CatalogueEntry,
        accessibility: Accessibility,
        failure: AssetFailure
    ) -> Plan {
        Plan(
            image: nil,
            sourceAspectRatio: nil,
            rendering: entry.rendering,
            fallbackSymbol: entry.fallbackSymbol,
            accessibilityLabel: entry.visibleProviderName,
            accessibility: accessibility,
            failure: failure
        )
    }

    private static func isCompatible(_ image: NSImage) -> Bool {
        let size = image.size
        return size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0
    }

    private static func recordFailure(
        _ failure: AssetFailure,
        provider: ProviderID,
        entry: CatalogueEntry
    ) {
        let resource = entry.resourceID ?? "symbol"
        let key = "\(provider.rawValue)|\(resource)|\(failure.rawValue)"
        diagnosticsLock.lock()
        defer { diagnosticsLock.unlock() }
        guard recordedFailures.insert(key).inserted else { return }
        logger.warning("Provider brand asset fallback: provider=\(provider.rawValue, privacy: .public) resource=\(resource, privacy: .public) failure=\(failure.rawValue, privacy: .public)")
    }
}

private extension View {
    @ViewBuilder
    func applyAccessibility(
        _ accessibility: ProviderBrandIcon.Accessibility,
        label: String
    ) -> some View {
        switch accessibility {
        case .decorative:
            accessibilityHidden(true)
        case .labelled:
            accessibilityLabel(label)
        }
    }
}
