import XCTest
import CoreGraphics
#if SWIFT_PACKAGE
@testable import MandazaKit
#endif

/// Save > Export Size: every choice is a real screen in portrait, both iPhone
/// Duo screens are offered, and "Try Smaller" keeps the shape it was given.
final class ExportSizesTests: XCTestCase {

    private var presets: [MandazaExportSize] { MandazaExportSizes.presets }

    func testLabelsAreUnique() {
        XCTAssertEqual(Set(presets.map(\.label)).count, presets.count)
    }

    func testEveryPresetIsPortraitOrSquare() {
        for preset in presets {
            XCTAssertLessThanOrEqual(preset.width, preset.height, preset.label)
            XCTAssertEqual(preset.size, CGSize(width: preset.width, height: preset.height))
        }
    }

    func testBothDuoScreensAreOffered() {
        let sizes = presets.map { [$0.width, $0.height] }
        XCTAssertTrue(sizes.contains([1398, 2034]), "folded outer screen")
        XCTAssertTrue(sizes.contains([2007, 2853]), "open inner screen")
    }

    func testSmallerKeepsShapeAndHalvesPixels() {
        let inner = CGSize(width: 2007, height: 2853)
        let smaller = MandazaExportSizes.smaller(than: inner)
        XCTAssertEqual(smaller.width / smaller.height, inner.width / inner.height, accuracy: 0.002)
        let ratio = (smaller.width * smaller.height) / (inner.width * inner.height)
        XCTAssertEqual(ratio, 0.5, accuracy: 0.01)
    }

    func testSmallerStopsAtShortSideFloor() {
        let small = MandazaExportSizes.smaller(than: CGSize(width: 800, height: 1600))
        XCTAssertEqual(small.width, 640)
        XCTAssertEqual(small.height, 1280)
        let tiny = CGSize(width: 500, height: 900)
        XCTAssertEqual(MandazaExportSizes.smaller(than: tiny), tiny)
    }

    func testSmallerOfNothingFallsBackToAPhoneSize() {
        XCTAssertEqual(MandazaExportSizes.smaller(than: .zero), CGSize(width: 1170, height: 2532))
    }
}
