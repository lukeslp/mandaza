import XCTest
@testable import Mandaza

/// Tangles, the bonus puzzle, reads only its bundled folder.
final class TanglesPayloadTests: XCTestCase {
    private let root = URL(fileURLWithPath: "/bundle/tangles", isDirectory: true)
    private let present: Set<String> = ["/bundle/tangles/index.html", "/bundle/tangles/loop.js",
                                        "/bundle/tangles/fonts/OFL.txt", "/bundle/tangles/experiments.html"]
    private func file(_ string: String) -> String? {
        TanglesPayload.file(for: URL(string: string)!, root: root, exists: { self.present.contains($0.path) })?.path
    }

    func testBundledFilesResolveAndQueriesAreIgnored() {
        XCTAssertEqual(file("mandaza-tangles://app/index.html"), "/bundle/tangles/index.html")
        XCTAssertEqual(file("mandaza-tangles://app/loop.js?v=cb500310"), "/bundle/tangles/loop.js")
        XCTAssertEqual(file("mandaza-tangles://app/fonts/OFL.txt"), "/bundle/tangles/fonts/OFL.txt")
        XCTAssertEqual(file("mandaza-tangles://app/experiments.html?set=squares"), "/bundle/tangles/experiments.html")
    }

    func testFolderPathsReadTheirIndex() {
        XCTAssertEqual(file("mandaza-tangles://app/"), "/bundle/tangles/index.html")
        XCTAssertEqual(file("mandaza-tangles://app"), "/bundle/tangles/index.html")
    }

    func testNothingOutsideTheFolderIsServed() {
        XCTAssertNil(file("mandaza-tangles://app/../Info.plist"))
        XCTAssertNil(file("mandaza-tangles://app/%2E%2E/Info.plist"))
        XCTAssertNil(file("mandaza-tangles://app/bridge-client.js"))
        XCTAssertNil(file("mandaza-tangles://elsewhere/index.html"))
        XCTAssertNil(file("https://app/index.html"))
        XCTAssertNil(file("file:///bundle/tangles/index.html"))
    }

    func testRoutesStayInsideThePayload() {
        XCTAssertEqual(TanglesPayload.route(URL(string: "mandaza-tangles://app/experiments.html?plus")), .allow)
        XCTAssertEqual(TanglesPayload.route(URL(string: "mandaza://tangles/close")), .close)
        XCTAssertEqual(TanglesPayload.route(URL(string: "mandaza://seed/abc")), .refuse)
        XCTAssertEqual(TanglesPayload.route(URL(string: "https://lukesteuber.com/minimal/")), .refuse)
        XCTAssertEqual(TanglesPayload.route(URL(string: "blob:mandaza-tangles://app/1234")), .refuse)
        XCTAssertEqual(TanglesPayload.route(nil), .refuse)
    }

    func testTypes() {
        XCTAssertEqual(TanglesPayload.mimeType(for: URL(fileURLWithPath: "/a/index.html")), "text/html; charset=utf-8")
        XCTAssertEqual(TanglesPayload.mimeType(for: URL(fileURLWithPath: "/a/loop.js")), "text/javascript; charset=utf-8")
        XCTAssertEqual(TanglesPayload.mimeType(for: URL(fileURLWithPath: "/a/f.woff2")), "font/woff2")
        XCTAssertEqual(TanglesPayload.mimeType(for: URL(fileURLWithPath: "/a/favicon.svg")), "image/svg+xml")
    }

    func testPictureNamesAreSafe() {
        XCTAssertEqual(TanglesPayload.pictureName("loop-L12.png"), "loop-L12.png")
        // Slashes become dashes, and a name that would start with a dot is replaced.
        XCTAssertEqual(TanglesPayload.pictureName("../../etc/passwd"), "tangles.png")
        XCTAssertEqual(TanglesPayload.pictureName("a/../b"), "a-..-b.png")
        XCTAssertEqual(TanglesPayload.pictureName(".hidden"), "tangles.png")
        XCTAssertEqual(TanglesPayload.pictureName(nil), "tangles.png")
        XCTAssertEqual(TanglesPayload.pictureName("loop squares 3"), "loop-squares-3.png")
    }

    /// The bundled payload is the one the exporter writes: its pages link the
    /// shell, carry the app policy and name no web address.
    func testBundledPayloadIsTheAppBuild() throws {
        let bundled = try XCTUnwrap(TanglesPayload.bundledRoot, "the tangles folder is missing from the app bundle")
        for page in ["index.html", "experiments.html"] {
            let html = try String(contentsOf: bundled.appendingPathComponent(page), encoding: .utf8)
            XCTAssertTrue(html.contains("<script src=\"./mandaza-shell.js\"></script>"), page)
            XCTAssertTrue(html.contains("default-src 'self'; script-src 'self';"), page)
            XCTAssertFalse(html.contains("wasm-unsafe-eval"), page)
            XCTAssertFalse(html.contains("lukesteuber.com"), page)
            XCTAssertFalse(html.contains("goatcounter"), page)
        }
        let files = try FileManager.default.contentsOfDirectory(atPath: bundled.path)
        XCTAssertFalse(files.contains("bridge-client.js"))
        XCTAssertFalse(files.contains("og.png"))
        XCTAssertTrue(files.contains("LICENSE.txt"))
        XCTAssertTrue(files.contains("licenses.html"))
        let controls = try String(contentsOf: bundled.appendingPathComponent("controls.js"), encoding: .utf8)
        XCTAssertTrue(controls.contains("const gamesIndex = 'mandaza://tangles/close';"))
    }
}
