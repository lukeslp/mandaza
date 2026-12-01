package com.lukesteuber.mandaza

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Tangles, the bonus puzzle, reads only its bundled folder and never the network. */
class TanglesAssetsTest {
    private val base = "https://appassets.androidplatform.net"

    @Test fun payloadFilesResolveAndQueriesAreIgnored() {
        assertEquals("tangles/index.html", TanglesAssets.assetPath("$base/tangles/index.html"))
        assertEquals("tangles/loop.js", TanglesAssets.assetPath("$base/tangles/loop.js?v=cb500310"))
        assertEquals("tangles/fonts/OFL.txt", TanglesAssets.assetPath("$base/tangles/fonts/OFL.txt"))
        assertEquals("tangles/experiments.html", TanglesAssets.assetPath("$base/tangles/experiments.html?set=squares"))
        assertEquals("tangles/index.html", TanglesAssets.assetPath("$base/tangles/"))
    }

    @Test fun nothingElseIsServed() {
        assertNull(TanglesAssets.assetPath("$base/tangles/../licenses/Mandaza-MIT.txt"))
        assertNull(TanglesAssets.assetPath("$base/tangles/%2E%2E/licenses/Mandaza-MIT.txt"))
        assertNull(TanglesAssets.assetPath("$base/licenses/Mandaza-MIT.txt"))
        assertNull(TanglesAssets.assetPath("$base/tangles"))
        assertNull(TanglesAssets.assetPath("http://appassets.androidplatform.net/tangles/index.html"))
        assertNull(TanglesAssets.assetPath("https://appassets.androidplatform.net:8443/tangles/index.html"))
        assertNull(TanglesAssets.assetPath("https://lukesteuber.com/tangles/index.html"))
        assertNull(TanglesAssets.assetPath("https://stats.dr.eamer.dev/count.js"))
        assertNull(TanglesAssets.assetPath("ws://127.0.0.1:47913/gaze"))
        assertNull(TanglesAssets.assetPath("file:///android_asset/tangles/index.html"))
        assertNull(TanglesAssets.assetPath("not a url"))
    }

    @Test fun routesStayInsideThePayload() {
        assertEquals(TanglesAssets.Route.ALLOW, TanglesAssets.route("$base/tangles/experiments.html?plus"))
        assertEquals(TanglesAssets.Route.CLOSE, TanglesAssets.route("mandaza://tangles/close"))
        assertEquals(TanglesAssets.Route.REFUSE, TanglesAssets.route("mandaza://seed/abc"))
        assertEquals(TanglesAssets.Route.REFUSE, TanglesAssets.route("https://lukesteuber.com/minimal/"))
        assertEquals(TanglesAssets.Route.REFUSE, TanglesAssets.route(null))
    }

    @Test fun localSchemesAreLeftToTheWebView() {
        assertTrue(TanglesAssets.isLocalScheme("data:image/svg+xml,<svg/>"))
        assertTrue(TanglesAssets.isLocalScheme("blob:https://appassets.androidplatform.net/1234"))
        assertFalse(TanglesAssets.isLocalScheme("https://appassets.androidplatform.net/tangles/index.html"))
    }

    @Test fun types() {
        assertEquals("text/html" to "utf-8", TanglesAssets.mimeType("tangles/index.html"))
        assertEquals("text/javascript" to "utf-8", TanglesAssets.mimeType("tangles/loop.js"))
        assertEquals("font/woff2" to null, TanglesAssets.mimeType("tangles/fonts/IBMPlexSans-400.woff2"))
    }

    @Test fun pictureNamesAreSafe() {
        assertEquals("loop-L12.png", TanglesAssets.pictureName("loop-L12.png"))
        assertEquals("tangles.png", TanglesAssets.pictureName("../../etc/passwd"))
        assertEquals("loop-squares-3.png", TanglesAssets.pictureName("loop squares 3"))
        assertEquals("tangles.png", TanglesAssets.pictureName(null))
        assertTrue(TanglesAssets.isPng(byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0)))
        assertFalse(TanglesAssets.isPng("<html>".toByteArray()))
    }

    /** The shared assets carry the exported game: its pages link the shell and keep every load on the device. */
    @Test fun sharedAssetsCarryTheAppBuildOfTangles() {
        val folder = sequenceOf("src/main/assets/tangles", "app/src/main/assets/tangles").map(::File).first { it.isDirectory }
        for (page in listOf("index.html", "experiments.html")) {
            val html = File(folder, page).readText()
            assertTrue(page, html.contains("<script src=\"./mandaza-shell.js\"></script>"))
            assertTrue(page, html.contains("default-src 'self'; script-src 'self';"))
            assertFalse(page, html.contains("wasm-unsafe-eval"))
            assertFalse(page, html.contains("lukesteuber.com"))
        }
        assertFalse(File(folder, "bridge-client.js").exists())
        assertFalse(File(folder, "og.png").exists())
        assertTrue(File(folder, "licenses.html").isFile)
        assertTrue(File(folder, "controls.js").readText().contains("const gamesIndex = 'mandaza://tangles/close';"))
    }
}
