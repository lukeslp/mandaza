package com.lukesteuber.mandaza

import java.net.URI

/**
 * Where Tangles' bundled files are and which addresses its web view may use.
 * Tangles, Mandaza's bonus puzzle, is Luke Steuber's web game from game-riffs
 * (MIT), written into assets/tangles/ by scripts/export-tangles.py. Pure
 * functions, so the unit tests can check them without a device.
 */
internal object TanglesAssets {
    /** Android's reserved host for app content served through a WebViewClient. */
    const val HOST = "appassets.androidplatform.net"
    const val FOLDER = "tangles"
    const val START_URL = "https://$HOST/$FOLDER/index.html"
    /** The game's Home button leads here (export-tangles.py sets it). */
    const val CLOSE_URL = "mandaza://tangles/close"
    const val BRIDGE = "MandazaTangles"

    enum class Route { ALLOW, CLOSE, REFUSE }

    private fun parse(url: String): URI? = runCatching { URI(url) }.getOrNull()

    /**
     * The asset a request names, as a path under assets/, or null for anything
     * that is not the payload: another host or scheme, a path outside
     * tangles/, or a ".." step. A path ending in "/" reads that folder's
     * index.html; the query (cache-busting `?v=`) is ignored.
     */
    fun assetPath(url: String): String? {
        val uri = parse(url) ?: return null
        if (uri.scheme != "https" || uri.host != HOST || uri.port != -1) return null
        var path = uri.path ?: return null
        if (!path.startsWith("/$FOLDER/")) return null
        if (path.endsWith("/")) path += "index.html"
        val segments = path.removePrefix("/").split('/')
        if (segments.any { it.isEmpty() || it == "." || it == ".." }) return null
        return segments.joinToString("/")
    }

    fun route(url: String?): Route {
        if (url == null) return Route.REFUSE
        val uri = parse(url) ?: return Route.REFUSE
        if (uri.scheme == "mandaza" && uri.host == "tangles" && uri.path == "/close") return Route.CLOSE
        return if (assetPath(url) != null) Route.ALLOW else Route.REFUSE
    }

    /** Requests the web view settles itself, with no network: inline data and blob URLs. */
    fun isLocalScheme(url: String): Boolean = url.startsWith("data:") || url.startsWith("blob:")

    fun mimeType(path: String): Pair<String, String?> = when (path.substringAfterLast('.', "").lowercase()) {
        "html" -> "text/html" to "utf-8"
        "js" -> "text/javascript" to "utf-8"
        "css" -> "text/css" to "utf-8"
        "txt" -> "text/plain" to "utf-8"
        "json" -> "application/json" to "utf-8"
        "svg" -> "image/svg+xml" to "utf-8"
        "png" -> "image/png" to null
        "woff2" -> "font/woff2" to null
        else -> "application/octet-stream" to null
    }

    /** A picture's file name from the page, made safe for a file: never hidden, always .png. */
    fun pictureName(raw: String?): String {
        val cleaned = (raw ?: "").map { if (it.isLetterOrDigit() && it.code < 128 || it in "._-") it else '-' }
            .joinToString("").take(80)
        val name = if (cleaned.isEmpty() || cleaned.startsWith(".")) "tangles.png" else cleaned
        return if (name.lowercase().endsWith(".png")) name else "$name.png"
    }

    private val pngSignature = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)
    fun isPng(bytes: ByteArray): Boolean = bytes.size > pngSignature.size &&
        pngSignature.indices.all { bytes[it] == pngSignature[it] }
}
