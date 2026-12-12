import SwiftUI

#if canImport(UIKit) && !os(watchOS)
/// Renders a `MandazaSnapshot` to a still `Image` at the given size. Used by
/// the widget extension (no animation budget) and by the app for thumbnail
/// previews in the Favorites grid.
///
/// UIKit-only: the still renderer is backed by `UIGraphicsImageRenderer`, so
/// this view is unavailable on watchOS (which uses the live `MandazaCanvas`).
public struct MandazaImageView: View {
    let snapshot: MandazaSnapshot
    let size: CGSize
    let scale: CGFloat

    public init(snapshot: MandazaSnapshot,
                size: CGSize,
                scale: CGFloat = 3) {
        self.snapshot = snapshot
        self.size = size
        self.scale = scale
    }

    // Consecutive minute entries share artwork. Keep only the latest widget render.
    private static let isWidget: Bool = {
        let extensionInfo = Bundle.main.object(forInfoDictionaryKey: "NSExtension") as? [String: Any]
        return extensionInfo?["NSExtensionPointIdentifier"] as? String == "com.apple.widgetkit-extension"
    }()
    @MainActor private static var lastWidgetRender: (snapshot: MandazaSnapshot, pixels: CGSize, image: UIImage)?

    @MainActor
    private func renderedImage() -> UIImage? {
        let pixels = CGSize(width: max(1, size.width * scale),
                            height: max(1, size.height * scale))
        if let last = Self.lastWidgetRender, last.pixels == pixels,
           last.snapshot.seed == snapshot.seed,
           last.snapshot.paletteId == snapshot.paletteId,
           last.snapshot.config == snapshot.config {
            return last.image
        }
        let image = MandazaEngine.renderImage(seed: snapshot.seed, paletteId: snapshot.paletteId,
                                              config: snapshot.config, size: pixels)
        if Self.isWidget, let image {
            Self.lastWidgetRender = (snapshot, pixels, image)
        }
        return image
    }

    public var body: some View {
        if let image = renderedImage() {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size.width, height: size.height)
                .clipped()
        } else {
            Color.black.frame(width: size.width, height: size.height)
        }
    }
}
#endif
