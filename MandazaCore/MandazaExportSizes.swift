import CoreGraphics

/// One choice under Save > Export Size: a screen's native resolution in
/// pixels, portrait, so a saved image fills that screen as a wallpaper
/// without being cropped to another shape.
public struct MandazaExportSize: Equatable, Sendable {
    public let label: String
    public let width: Int
    public let height: Int

    public init(label: String, width: Int, height: Int) {
        self.label = label
        self.width = width
        self.height = height
    }

    public var size: CGSize { CGSize(width: width, height: height) }
}

public enum MandazaExportSizes {
    /// "Save Screen Size" already covers the screen the app is on; these are
    /// for other screens. Shapes matter more than exact models: iOS scales a
    /// wallpaper to fill, so any modern iPhone takes either iPhone size, but
    /// the iPhone Duo's two screens and the iPad are far squarer and need
    /// their own.
    public static let presets: [MandazaExportSize] = [
        // iPhone 16 Pro Max, 17 Pro Max (6.9-inch).
        MandazaExportSize(label: "iPhone (Pro Max)", width: 1320, height: 2868),
        // iPhone 12 to 14, 16e (6.1-inch).
        MandazaExportSize(label: "iPhone (Standard)", width: 1170, height: 2532),
        // iPhone Duo inner screen, open, held upright.
        MandazaExportSize(label: "iPhone Duo (Open)", width: 2007, height: 2853),
        // iPhone Duo outer screen, folded.
        MandazaExportSize(label: "iPhone Duo (Folded)", width: 1398, height: 2034),
        // iPad Pro 13-inch (M4 and later).
        MandazaExportSize(label: "iPad", width: 2064, height: 2752),
        MandazaExportSize(label: "Square 4K", width: 3840, height: 3840),
    ]

    /// Size for "Try Smaller" after a render failed: the same shape with
    /// about half the pixels, never below 640 px on the short side. A fixed
    /// fallback would save a different shape than the one asked for.
    public static func smaller(than size: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else {
            return CGSize(width: 1170, height: 2532)
        }
        // 1/√2 on each side halves the pixel count.
        let factor = min(1, max(0.5.squareRoot(), 640 / min(size.width, size.height)))
        return CGSize(width: (size.width * factor).rounded(),
                      height: (size.height * factor).rounded())
    }
}
