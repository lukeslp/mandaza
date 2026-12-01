#if os(iOS)
import SwiftUI
import UIKit
import WebKit

// Tangles, Mandaza's bonus puzzle: Luke Steuber's web game from game-riffs
// (MIT), bundled under the "tangles" folder (android/app/src/main/assets/
// tangles, written by scripts/export-tangles.py) and played full screen in a
// web view. The web view reads only that folder, through its own URL scheme:
// a content rule blocks every web address, the page's own policy allows only
// bundled files, and navigation never leaves the folder. Nothing goes to the
// network.

/// Where the payload's files are and how they are typed. Pure, for the tests.
enum TanglesPayload {
    static let scheme = "mandaza-tangles"
    static let host = "app"
    static let startURL = URL(string: "mandaza-tangles://app/index.html")!
    /// The game's Home button leads here (export-tangles.py sets it).
    static let closeURL = URL(string: "mandaza://tangles/close")!

    static var bundledRoot: URL? { Bundle.main.url(forResource: "tangles", withExtension: nil) }

    /// The bundled file a request names, or nil for anything outside the
    /// folder, a folder itself, or a missing file. A path ending in "/" reads
    /// that folder's index.html; the query (cache-busting `?v=`) is ignored.
    static func file(for url: URL, root: URL, exists: (URL) -> Bool = defaultExists) -> URL? {
        guard url.scheme == scheme, url.host == host else { return nil }
        var path = url.path
        if path.isEmpty || path.hasSuffix("/") { path += "index.html" }
        let relative = path.drop(while: { $0 == "/" })
        guard !relative.isEmpty else { return nil }
        let base = root.standardizedFileURL
        let candidate = base.appendingPathComponent(String(relative)).standardizedFileURL
        guard candidate.path.hasPrefix(base.path + "/") else { return nil }
        return exists(candidate) ? candidate : nil
    }

    static func defaultExists(_ url: URL) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) && !directory.boolValue
    }

    static func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "svg": return "image/svg+xml"
        case "png": return "image/png"
        case "woff2": return "font/woff2"
        case "json": return "application/json; charset=utf-8"
        case "txt": return "text/plain; charset=utf-8"
        default: return "application/octet-stream"
        }
    }

    /// Only the payload's own pages, and the Home button's close link.
    enum Route: Equatable { case allow, close, refuse }
    static func route(_ url: URL?) -> Route {
        guard let url else { return .refuse }
        if url.scheme == closeURL.scheme, url.host == closeURL.host, url.path == closeURL.path { return .close }
        if url.scheme == scheme, url.host == host { return .allow }
        return .refuse
    }

    /// A picture's file name from the page, made safe for a file: letters,
    /// digits, dot, dash and underscore only, never hidden, always .png.
    static func pictureName(_ raw: String?) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
        let cleaned = String(String((raw ?? "").unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }).prefix(80))
        let name = cleaned.isEmpty || cleaned.hasPrefix(".") ? "tangles.png" : cleaned
        return name.lowercased().hasSuffix(".png") ? name : name + ".png"
    }

    /// Content rule: block every web, socket and FTP address, whatever asks.
    static let blockRules = #"[{"trigger":{"url-filter":"^(https?|wss?|ftp)://"},"action":{"type":"block"}}]"#
}

/// Full-screen host. The game's own Home button ("Back to Mandaza") closes it;
/// so does VoiceOver's escape gesture when no Tangles sheet is open.
struct TanglesScreen: View {
    let onClose: () -> Void

    var body: some View {
        TanglesWebView(onClose: onClose)
            .ignoresSafeArea()
            .background(Color.black.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
    }
}

private struct TanglesWebView: UIViewRepresentable {
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onClose: onClose) }

    func makeUIView(context: Context) -> TanglesWKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(TanglesSchemeHandler(), forURLScheme: TanglesPayload.scheme)
        configuration.userContentController.add(WeakScriptHandler(context.coordinator), name: "mandazaTangles")
        configuration.dataDetectorTypes = []
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = TanglesWKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.underPageBackgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        #endif
        webView.onEscape = { [weak coordinator = context.coordinator] in coordinator?.escape() }
        context.coordinator.webView = webView

        // The block rule goes in before the first load; if it cannot be
        // compiled, the page's policy and the navigation rules still hold.
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "mandaza-tangles-offline",
            encodedContentRuleList: TanglesPayload.blockRules
        ) { list, _ in
            DispatchQueue.main.async {
                if let list { webView.configuration.userContentController.add(list) }
                webView.load(URLRequest(url: TanglesPayload.startURL))
            }
        }
        return webView
    }

    func updateUIView(_ uiView: TanglesWKWebView, context: Context) {
        context.coordinator.onClose = onClose
    }

    static func dismantleUIView(_ uiView: TanglesWKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "mandazaTangles")
        uiView.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onClose: () -> Void
        weak var webView: TanglesWKWebView?
        private var shareFolder: URL?

        init(onClose: @escaping () -> Void) { self.onClose = onClose }

        // MARK: Navigation

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            switch TanglesPayload.route(action.request.url) {
            case .allow:
                decisionHandler(action.shouldPerformDownload ? .cancel : .allow)
            case .close:
                decisionHandler(.cancel)
                onClose()
            case .refuse:
                decisionHandler(.cancel)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            self.webView?.refit()
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.load(URLRequest(url: TanglesPayload.startURL))
        }

        // MARK: UI

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            nil
        }

        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                     decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
            decisionHandler(.deny)
        }

        // MARK: Escape

        /// VoiceOver's escape: close an open Tangles sheet first, otherwise
        /// go back to Mandaza.
        func escape() {
            let script = "(() => { const d = document.querySelector('dialog[open]'); if (d) { d.close(); return true; } return false; })()"
            webView?.evaluateJavaScript(script) { [weak self] result, _ in
                if (result as? Bool) != true { self?.onClose() }
            }
        }

        // MARK: Pictures

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame,
                  TanglesPayload.route(message.frameInfo.request.url) == .allow,
                  let body = message.body as? [String: Any],
                  body["type"] as? String == "share",
                  let id = body["id"] as? Int,
                  let encoded = body["data"] as? String else { return }
            let name = TanglesPayload.pictureName(body["name"] as? String)
            guard let data = Data(base64Encoded: encoded), data.starts(with: [0x89, 0x50, 0x4E, 0x47]) else {
                finish(id, error: "DataError"); return
            }
            do {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tangles-pictures", isDirectory: true)
                try? FileManager.default.removeItem(at: folder)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appendingPathComponent(name)
                try data.write(to: file, options: .atomic)
                shareFolder = folder
                present(file, id: id)
            } catch {
                finish(id, error: "DataError")
            }
        }

        private func present(_ file: URL, id: Int) {
            guard let webView, let host = webView.window?.rootViewController?.topmostPresented else {
                finish(id, error: "AbortError"); return
            }
            let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
            sheet.completionWithItemsHandler = { [weak self] _, completed, _, error in
                self?.finish(id, error: completed ? nil : (error == nil ? "AbortError" : "DataError"))
                if let folder = self?.shareFolder { try? FileManager.default.removeItem(at: folder) }
            }
            if let popover = sheet.popoverPresentationController {
                popover.sourceView = webView
                popover.sourceRect = CGRect(x: webView.bounds.midX, y: webView.bounds.midY, width: 1, height: 1)
                popover.permittedArrowDirections = []
            }
            host.present(sheet, animated: true)
        }

        private func finish(_ id: Int, error: String?) {
            let value = error.map { "'\($0)'" } ?? "null"
            webView?.evaluateJavaScript("window.__mandazaTangles && window.__mandazaTangles.done(\(id), \(value))")
        }

    }
}

/// The web view, with two additions: it asks the game to refit whenever the
/// safe area changes (WKWebView reports its insets after the first layout,
/// and on the iPhone Duo with every fold), and it passes VoiceOver's escape on.
final class TanglesWKWebView: WKWebView {
    var onEscape: (() -> Void)?

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        refit()
    }

    /// Tangles lays out on `resize`; the inset values reach CSS a moment after
    /// the native change, so it is sent again shortly after.
    func refit() {
        let script = "window.dispatchEvent(new Event('resize'))"
        evaluateJavaScript(script)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.evaluateJavaScript(script) }
    }

    override func accessibilityPerformEscape() -> Bool {
        onEscape?()
        return true
    }
}

/// Serves the bundled folder, and nothing else, to the web view.
private final class TanglesSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root = TanglesPayload.bundledRoot

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        guard let root, let file = TanglesPayload.file(for: url, root: root),
              let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            let missing = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1",
                                          headerFields: ["Content-Type": "text/plain; charset=utf-8", "Content-Length": "0"])!
            task.didReceive(missing)
            task.didFinish()
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
            "Content-Type": TanglesPayload.mimeType(for: file),
            "Content-Length": String(data.count),
            "Cache-Control": "no-cache",
        ])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// WKUserContentController keeps its handlers strongly; this keeps the
/// coordinator from being held past the screen's life.
private final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}

private extension UIViewController {
    var topmostPresented: UIViewController {
        var top = self
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }
}
#endif
