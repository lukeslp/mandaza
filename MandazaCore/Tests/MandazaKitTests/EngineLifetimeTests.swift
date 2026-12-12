import XCTest
#if SWIFT_PACKAGE
@testable import MandazaKit
#endif

final class EngineLifetimeTests: XCTestCase {
    func testRegenerationReleasesOldCellsAndDots() {
        let engine = MandazaEngine()
        XCTAssertTrue(engine.regenerate(width: 414, height: 896, seed: "fixed-seed"))
        weak var dot: Dot?
        weak var cell: Cell?
        dot = engine.loops.first?.start
        cell = dot?.cell
        XCTAssertNotNil(cell)
        XCTAssertNotNil(dot?.other)

        XCTAssertTrue(engine.regenerate(width: 414, height: 896, seed: "next-seed"))
        XCTAssertNil(cell)
        XCTAssertNil(dot)
    }
}
