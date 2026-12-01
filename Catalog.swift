// The "Not Installed" list: artifacts in the user's claude.ai gallery that
// have no installed app yet.
//
// Armoire reads the gallery the way the user sees it: it loads
// claude.ai/artifacts in a hidden web view, signed in with a session the user
// creates in Armoire's own sign-in window, and reads the cards off the page.
// It never reads the Claude app's cookies or stored credentials. The list is
// cached in ~/Library/Application Support/Armoire/catalog.json.
import AppKit
import WebKit

struct CatalogItem: Codable, Equatable {
    let uuid: String
    let title: String
    let kind: String
    /// Path on claude.ai, e.g. /artifact/<id>?org=<org>
    let href: String

    var symbol: String {
        switch kind.lowercased() {
        case "slides": return "rectangle.on.rectangle"
        case "docs", "doc", "document": return "doc.text"
        case "design": return "paintbrush"
        default: return "app.dashed"
        }
    }
}

struct CatalogState: Codable {
    var items: [CatalogItem] = []
    var fetched: Date?
    var signedIn = false
}

let catalogFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Armoire/catalog.json")

/// Claude's own list of installed artifact apps; maps each app to its artifact.
let claudeInstalledFile = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/Claude/artifact-apps-installed.json")

func installedArtifactUUIDs() -> Set<String>? {
    guard let data = try? Data(contentsOf: claudeInstalledFile),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let apps = json["apps"] as? [[String: Any]] else { return nil }
    return Set(apps.compactMap { $0["artifactUuid"] as? String })
}

private let galleryURL = URL(string: "https://claude.ai/artifacts")!
private let signInURL = URL(string: "https://claude.ai/login")!
/// claude.ai's Google sign-in refuses embedded browsers that don't look like Safari.
private let safariUserAgent =
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
private let signedOutPaths = ["/login", "/logout", "/magic-link", "/sso", "/oauth", "/google-auth"]

/// Reads the gallery cards on the page and scrolls to the last one so the
/// page loads the next batch.
private let scrapeScript = #"""
(() => {
  const cards = [...document.querySelectorAll('[data-gallery-card]')];
  const seen = new Set();
  const items = [];
  for (const c of cards) {
    const v = c.getAttribute('data-gallery-card') || '';
    const uuid = v.slice(v.indexOf(':') + 1);
    const a = c.querySelector('a[href^="/artifact/"]') || c.closest('a[href^="/artifact/"]');
    const lines = (c.innerText || '').split('\n').map(s => s.trim()).filter(Boolean);
    const kind = lines.slice(1).find(l => /^(Docs?|Slides|Design|Data|Sheets?|Diagram|Dashboard)$/i.test(l)) || '';
    if (!a || !lines[0] || seen.has(uuid)) continue;
    seen.add(uuid);
    items.push({ uuid, title: lines[0], kind, href: a.getAttribute('href') });
  }
  if (cards.length) cards[cards.length - 1].scrollIntoView({ block: 'end' });
  return JSON.stringify({ path: location.pathname, items });
})()
"""#

final class Catalog: NSObject, WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    private(set) var state: CatalogState
    private(set) var isRefreshing = false
    private(set) var lastError: String?
    private var triedThisLaunch = false

    private var scraper: WKWebView?
    private var scraperWindow: NSWindow?
    private var ticks = 0
    private var stableTicks = 0
    private var lastItems: [CatalogItem] = []

    private var signInWindow: NSWindow?
    private var signInView: WKWebView?
    private var urlObservation: NSKeyValueObservation?

    static let staleAfter: TimeInterval = 15 * 60

    override init() {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: catalogFile),
           let saved = try? dec.decode(CatalogState.self, from: data) { state = saved }
        else { state = CatalogState() }
        super.init()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: catalogFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]; enc.dateEncodingStrategy = .iso8601
        try? enc.encode(state).write(to: catalogFile, options: .atomic)
    }

    /// Gallery artifacts that have no installed app.
    func uninstalled() -> [CatalogItem] {
        if let installed = installedArtifactUUIDs() {
            return state.items.filter { !installed.contains($0.uuid) }
        }
        // Claude's list is missing or unreadable: fall back to matching names.
        let names = Set(installedApps().map { $0.name.lowercased() })
        return state.items.filter { !names.contains($0.title.lowercased()) }
    }

    /// Called whenever the menu opens: refreshes in the background when the
    /// cached list is old. Checks once per launch whether a session exists.
    func refreshIfStale() {
        guard !isRefreshing else { return }
        let stale = state.fetched.map { Date().timeIntervalSince($0) > Self.staleAfter } ?? true
        if stale && (state.signedIn || !triedThisLaunch) { refresh() }
    }

    // MARK: Reading the gallery

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        triedThisLaunch = true
        lastError = nil
        ticks = 0; stableTicks = 0; lastItems = []
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 900), configuration: config)
        view.customUserAgent = safariUserAgent
        view.navigationDelegate = self
        // The page only lays out and loads more cards inside a window, so host
        // the view in one that is never shown.
        let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 1280, height: 900),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        scraper = view
        scraperWindow = window
        view.load(URLRequest(url: galleryURL))
        poll()
    }

    private func poll() {
        let timer = Timer(timeInterval: 1, repeats: false) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        guard let scraper, isRefreshing else { return }
        ticks += 1
        scraper.evaluateJavaScript(scrapeScript) { [weak self] result, _ in
            guard let self, self.isRefreshing else { return }
            struct Page: Decodable { let path: String; let items: [CatalogItem] }
            let page = (result as? String).flatMap { try? JSONDecoder().decode(Page.self, from: Data($0.utf8)) }
            if let page, signedOutPaths.contains(where: { page.path.hasPrefix($0) }) {
                return self.finish(items: [], signedIn: false)
            }
            let items = page?.items ?? []
            if !items.isEmpty {
                self.stableTicks = items.count == self.lastItems.count ? self.stableTicks + 1 : 0
                self.lastItems = items
                if self.stableTicks >= 3 { return self.finish(items: items, signedIn: true) }
            }
            if self.ticks >= 40 {
                if !self.lastItems.isEmpty { return self.finish(items: self.lastItems, signedIn: true) }
                return self.fail("Couldn't read your artifact gallery")
            }
            self.poll()
        }
    }

    private func finish(items: [CatalogItem], signedIn: Bool) {
        state = CatalogState(items: items, fetched: signedIn ? Date() : nil, signedIn: signedIn)
        save()
        teardown()
    }

    private func fail(_ message: String) {
        lastError = message
        teardown()
    }

    private func teardown() {
        isRefreshing = false
        scraper?.stopLoading()
        scraper?.navigationDelegate = nil
        scraper = nil
        scraperWindow?.close()
        scraperWindow = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if webView === scraper { fail("Couldn't reach claude.ai") }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if webView === scraper { fail("Couldn't reach claude.ai") }
    }

    // MARK: Signing in (the user signs in themselves, in Armoire's own window)

    func showSignIn() {
        if let signInWindow {
            NSApp.activate(ignoringOtherApps: true)
            signInWindow.makeKeyAndOrderFront(nil)
            return
        }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 960, height: 720), configuration: config)
        view.customUserAgent = safariUserAgent
        view.uiDelegate = self
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 720),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Sign in to claude.ai"
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.delegate = self
        window.center()
        signInWindow = window
        signInView = view
        // Signed in once claude.ai leaves its sign-in pages.
        urlObservation = view.observe(\.url, options: [.new]) { [weak self] view, _ in
            guard let url = view.url, url.host?.hasSuffix("claude.ai") == true,
                  !signedOutPaths.contains(where: { url.path.hasPrefix($0) }), url.path != "/" else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.signInWindow?.close() }
        }
        view.load(URLRequest(url: signInURL))
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Sign-in pop-ups (Google, SSO) open in the same window.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(navigationAction.request)
        return nil
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === signInWindow else { return }
        urlObservation = nil
        signInView = nil
        signInWindow = nil
        state.fetched = nil
        refresh()
    }

    func signOut() {
        teardown()
        let store = WKWebsiteDataStore.default()
        store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
        state = CatalogState()
        save()
    }
}
