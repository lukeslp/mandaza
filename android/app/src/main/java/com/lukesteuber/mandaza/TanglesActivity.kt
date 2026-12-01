package com.lukesteuber.mandaza

import android.annotation.SuppressLint
import android.content.ClipData
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.util.Base64
import android.webkit.GeolocationPermissions
import android.webkit.JavascriptInterface
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import androidx.activity.ComponentActivity
import androidx.activity.addCallback
import androidx.core.content.FileProvider
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException

/**
 * Tangles, Mandaza's bonus puzzle, full screen in a web view that reads only
 * assets/tangles/. Every request is answered here: the payload's own files
 * from the APK, anything else refused with an empty response, and network
 * loads are blocked as well, so the game never reaches the network (the Play,
 * Amazon and F-Droid builds have no Internet permission at all). WebView's
 * metrics and Safe Browsing are off in the manifest for the same reason.
 *
 * The game's Home button ("Back to Mandaza") returns to Mandaza. Back closes
 * an open Tangles sheet, then goes back a page (from a set or the licenses
 * page to the board), and on the first page returns to Mandaza too.
 */
class TanglesActivity : ComponentActivity() {
    private lateinit var webView: WebView

    @SuppressLint("SetJavaScriptEnabled", "AddJavascriptInterface")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.decorView.setBackgroundColor(Color.BLACK)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.statusBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) WebView.setWebContentsDebuggingEnabled(true)

        webView = WebView(this).apply {
            setBackgroundColor(Color.BLACK)
            with(settings) {
                javaScriptEnabled = true
                domStorageEnabled = true
                allowFileAccess = false
                allowContentAccess = false
                blockNetworkLoads = true
                javaScriptCanOpenWindowsAutomatically = false
                mediaPlaybackRequiresUserGesture = true
                setSupportMultipleWindows(false)
                setGeolocationEnabled(false)
                setSupportZoom(false)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) safeBrowsingEnabled = false
            }
            webViewClient = Client()
            webChromeClient = Chrome()
            addJavascriptInterface(Bridge(), TanglesAssets.BRIDGE)
        }
        // WebView reports the camera cutout to the page as
        // env(safe-area-inset-*) on some launches and not others, and never
        // reports the navigation bar, so the frame keeps the game clear of
        // both itself, on a black ground that matches Tangles' default theme
        // here. The status bar stays hidden while the puzzle is up.
        val frame = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
            addView(webView, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        }
        ViewCompat.setOnApplyWindowInsetsListener(frame) { view, insets ->
            val clear = insets.getInsets(WindowInsetsCompat.Type.navigationBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(clear.left, clear.top, clear.right, clear.bottom)
            WindowInsetsCompat.CONSUMED
        }
        setContentView(frame)

        // Back closes an open Tangles sheet first, then goes back a page (from
        // a set or the licenses page), and on the first page returns to Mandaza.
        onBackPressedDispatcher.addCallback(this) {
            webView.evaluateJavascript(CLOSE_SHEET) { closed ->
                if (closed == "true") return@evaluateJavascript
                if (webView.canGoBack()) webView.goBack() else finish()
            }
        }
        if (savedInstanceState == null || webView.restoreState(savedInstanceState) == null) {
            webView.loadUrl(TanglesAssets.START_URL)
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        webView.saveState(outState)
    }

    override fun onResume() {
        super.onResume()
        webView.onResume()
    }

    override fun onPause() {
        webView.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        webView.removeJavascriptInterface(TanglesAssets.BRIDGE)
        webView.destroy()
        super.onDestroy()
    }

    private inner class Client : WebViewClient() {
        override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
            val url = request.url.toString()
            if (TanglesAssets.isLocalScheme(url)) return null
            val path = TanglesAssets.assetPath(url) ?: return empty(403, "Refused")
            return try {
                val (mime, encoding) = TanglesAssets.mimeType(path)
                WebResourceResponse(mime, encoding, 200, "OK", mapOf("Cache-Control" to "no-cache"), assets.open(path))
            } catch (_: IOException) {
                empty(404, "Not Found")
            }
        }

        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
            when (TanglesAssets.route(request.url.toString())) {
                TanglesAssets.Route.ALLOW -> false
                TanglesAssets.Route.CLOSE -> { finish(); true }
                TanglesAssets.Route.REFUSE -> true
            }

        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            finish()
            return true
        }

        private fun empty(status: Int, reason: String) =
            WebResourceResponse("text/plain", "utf-8", status, reason, emptyMap(), ByteArrayInputStream(ByteArray(0)))
    }

    private class Chrome : WebChromeClient() {
        override fun onPermissionRequest(request: PermissionRequest) = request.deny()
        override fun onGeolocationPermissionsShowPrompt(origin: String, callback: GeolocationPermissions.Callback) =
            callback.invoke(origin, false, false)
    }

    /**
     * mandaza-shell.js hands a finished board's picture here; it goes to the
     * system share sheet, where the player can keep it in their photos. The
     * page is told once the sheet has opened (Android does not say whether
     * anything was chosen).
     */
    private inner class Bridge {
        @JavascriptInterface
        fun share(id: Int, name: String?, data: String?) {
            val bytes = runCatching { Base64.decode(data ?: "", Base64.DEFAULT) }.getOrNull()
            if (bytes == null || !TanglesAssets.isPng(bytes)) { done(id, "DataError"); return }
            val file = try {
                val folder = File(cacheDir, PICTURES).apply { deleteRecursively(); mkdirs() }
                File(folder, TanglesAssets.pictureName(name)).apply { writeBytes(bytes) }
            } catch (_: IOException) {
                done(id, "DataError"); return
            }
            runOnUiThread {
                if (isFinishing || isDestroyed) return@runOnUiThread
                val uri = FileProvider.getUriForFile(this@TanglesActivity, "$packageName.tangles", file)
                val send = Intent(Intent.ACTION_SEND)
                    .setType("image/png")
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                send.clipData = ClipData.newRawUri(file.name, uri)
                val opened = runCatching { startActivity(Intent.createChooser(send, null)) }.isSuccess
                done(id, if (opened) null else "AbortError")
            }
        }

        private fun done(id: Int, error: String?) {
            val value = error?.let { "'$it'" } ?: "null"
            runOnUiThread {
                if (!isDestroyed) webView.evaluateJavascript("window.__mandazaTangles && window.__mandazaTangles.done($id, $value)", null)
            }
        }
    }

    private companion object {
        const val PICTURES = "tangles-pictures"
        const val CLOSE_SHEET =
            "(() => { const d = document.querySelector('dialog[open]'); if (d) { d.close(); return true; } return false; })()"
    }
}
