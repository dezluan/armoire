// Armoire: a menu bar launcher for Claude artifact apps. It shows one menu
// of every installed artifact app, each with inline open and close buttons,
// and lists artifacts from your claude.ai gallery that aren't installed yet.
import AppKit
import ServiceManagement
import WebKit

let appName = (Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String) ?? "Launcher"

/// For screenshots and testing, ARMOIRE_APPS_DIR, ARMOIRE_DATA_DIR and
/// ARMOIRE_CLAUDE_INSTALLED point Armoire at other folders than the real ones.
let env = ProcessInfo.processInfo.environment

let searchDirs = env["ARMOIRE_APPS_DIR"].map { [URL(fileURLWithPath: $0)] } ?? [
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Claude Apps"),
    URL(fileURLWithPath: "/Applications/Claude Apps"),
]

/// Where Armoire keeps groups.json and catalog.json.
let dataDir = env["ARMOIRE_DATA_DIR"].map { URL(fileURLWithPath: $0) }
    ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Armoire")

struct ArtifactApp {
    let name: String
    let url: URL
    /// Stable key for groups: the bundle's file name. The artifact app id
    /// changes when an app is reinstalled, the file name doesn't.
    var key: String { url.lastPathComponent }
}

// MARK: Groups (saved in ~/Library/Application Support/Armoire/groups.json)

struct AppGroup: Codable { var name: String; var apps: [String] }

let groupsFile = dataDir.appendingPathComponent("groups.json")

func loadGroups() -> [AppGroup] {
    guard let data = try? Data(contentsOf: groupsFile) else { return [] }
    return (try? JSONDecoder().decode([AppGroup].self, from: data)) ?? []
}

func saveGroups(_ groups: [AppGroup]) {
    try? FileManager.default.createDirectory(at: groupsFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    try? enc.encode(groups).write(to: groupsFile, options: .atomic)
}

func installedApps() -> [ArtifactApp] {
    var apps: [ArtifactApp] = []
    for dir in searchDirs {
        let items = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for url in items where url.pathExtension == "app" {
            let info = Bundle(url: url)?.infoDictionary ?? [:]
            guard info["ClaudeArtifactAppId"] != nil else { continue }
            let name = (info["CFBundleDisplayName"] as? String) ?? url.deletingPathExtension().lastPathComponent
            apps.append(ArtifactApp(name: name, url: url))
        }
    }
    return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
}

/// Menu bar glyph: a closet with its doors open, drawn as a template image.
func statusGlyph() -> NSImage {
    let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        NSColor.black.set()
        let body = NSBezierPath(roundedRect: NSRect(x: 5.5, y: 2.5, width: 7, height: 12), xRadius: 1, yRadius: 1)
        body.lineWidth = 1.4; body.stroke()
        for (x, dx) in [(5.5, -3.5), (12.5, 3.5)] as [(CGFloat, CGFloat)] { // open doors
            let d = NSBezierPath()
            d.move(to: NSPoint(x: x, y: 3)); d.line(to: NSPoint(x: x + dx, y: 2))
            d.line(to: NSPoint(x: x + dx, y: 15.5)); d.line(to: NSPoint(x: x, y: 14.5))
            d.lineWidth = 1.2; d.lineJoinStyle = .round; d.stroke()
        }
        for y in [5.0, 9.5] as [CGFloat] { for x in [7.0, 9.5] as [CGFloat] { // app tiles
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: 1.8, height: 1.8), xRadius: 0.5, yRadius: 0.5).fill()
        }}
        return true
    }
    img.isTemplate = true
    return img
}

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem!
    let catalog = Catalog()
    func applicationDidFinishLaunching(_ n: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = statusGlyph()
        statusItem.button?.toolTip = appName
        let menu = NSMenu()
        menu.delegate = self // rebuilt fresh every time it opens
        statusItem.menu = menu
    }

    // Opened again (Spotlight, Finder) while already running: open the menu bar menu.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem.button?.performClick(nil)
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }

    func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let apps = installedApps()
        if apps.isEmpty {
            let item = NSMenuItem(title: "No Claude apps installed", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        // Apps are listed under their group's heading (an app can be in several
        // groups); anything in no group goes under "Other".
        let openApps = apps.filter { !runningInstances(of: $0.url).isEmpty }
        let groups = loadGroups()
        var sections: [(String?, [ArtifactApp])] = groups.map { g in (g.name, apps.filter { g.apps.contains($0.key) }) }
        let grouped = Set(groups.flatMap { $0.apps })
        let others = apps.filter { !grouped.contains($0.key) }
        if !others.isEmpty { sections.append((groups.isEmpty ? nil : "Other", others)) }

        let width = rowWidth(for: apps.map { $0.name })
        var shortcut = 0
        for (title, members) in sections {
            if let title {
                if menu.items.count > 0 && !apps.isEmpty { menu.addItem(.separator()) }
                menu.addItem(heading(title))
                if members.isEmpty {
                    let empty = NSMenuItem(title: "Empty – add apps under Groups", action: nil, keyEquivalent: "")
                    empty.isEnabled = false
                    menu.addItem(empty)
                }
            }
            for app in members {
                shortcut += 1
                addAppItems(app, to: menu, isOpen: openApps.contains { $0.url == app.url }, shortcut: shortcut, width: width)
            }
        }
        if openApps.count > 1 {
            menu.addItem(.separator())
            menu.addItem(action("Close All Apps", #selector(closeAll)))
        }
        menu.addItem(.separator())
        let available = catalog.uninstalled()
        let availItem = NSMenuItem(title: available.isEmpty ? "Not Installed" : "Not Installed (\(available.count))",
                                   action: nil, keyEquivalent: "")
        availItem.image = NSImage(systemSymbolName: "square.and.arrow.down", accessibilityDescription: nil)
        availItem.submenu = catalogMenu(available)
        menu.addItem(availItem)
        catalog.refreshIfStale()
        menu.addItem(.separator())
        let groupsItem = NSMenuItem(title: "Groups", action: nil, keyEquivalent: "")
        groupsItem.submenu = groupsMenu(groups: groups, apps: apps)
        menu.addItem(groupsItem)
        menu.addItem(action("Show in Finder", #selector(openFolder)))
        let login = action("Open at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(action("Quit \(appName)", #selector(quit)))
    }

    /// One app row with inline buttons: a dot marks open apps, the arrow opens the
    /// app (or brings it to the front) and the cross closes it. Clicking the row
    /// itself also opens it; 1–9 still work as shortcuts.
    func addAppItems(_ app: ArtifactApp, to menu: NSMenu, isOpen: Bool, shortcut: Int, width: CGFloat) {
        let key = shortcut <= 9 ? "\(shortcut)" : ""
        let icon = NSWorkspace.shared.icon(forFile: app.url.path)
        icon.size = NSSize(width: 18, height: 18)
        let item = NSMenuItem(title: app.name, action: #selector(pick(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = []
        item.target = self
        item.representedObject = app.url
        let open = RowButton(symbol: "arrow.up.forward.app", tip: isOpen ? "Bring \(app.name) to the front" : "Open \(app.name)")
        let close = RowButton(symbol: "xmark.circle", tip: "Close \(app.name)")
        let row = MenuRowView(title: app.name, detail: key, icon: icon, isOpen: isOpen, buttons: [open, close], width: width)
        open.onPress = { [weak self] in self?.openApp(app.url); row.dismissMenu() }
        close.onPress = { [weak self, weak row] in
            guard let self else { return }
            self.runningInstances(of: app.url).forEach { $0.terminate() }
            // Keep the menu open so several apps can be closed in a row; update
            // this row once the app has actually quit.
            self.whenClosed(app.url) { row?.setOpen(false); close.isEnabled = false }
        }
        close.isEnabled = isOpen
        row.onClick = { [weak self] in self?.openApp(app.url) }
        item.view = row
        menu.addItem(item)
    }

    /// Polls (also while the menu is tracking) until the app has quit.
    func whenClosed(_ url: URL, tries: Int = 25, _ done: @escaping () -> Void) {
        let timer = Timer(timeInterval: 0.2, repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.runningInstances(of: url).isEmpty { done() }
            else if tries > 0 { self.whenClosed(url, tries: tries - 1, done) }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    func rowWidth(for titles: [String], extra: CGFloat = 0) -> CGFloat {
        let font = NSFont.menuFont(ofSize: 0)
        let widest = titles.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return min(max(260, ceil(widest) + MenuRowView.chrome + extra), 460)
    }

    // MARK: Not installed (artifacts in the claude.ai gallery without an app)

    func catalogMenu(_ available: [CatalogItem]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if !catalog.state.signedIn {
            let signIn = action("Sign in to claude.ai…", #selector(signIn))
            signIn.image = NSImage(systemSymbolName: "person.crop.circle", accessibilityDescription: nil)
            menu.addItem(signIn)
            let note = NSMenuItem(title: "Lists the artifacts you haven’t installed", action: nil, keyEquivalent: "")
            note.isEnabled = false
            menu.addItem(note)
        } else if available.isEmpty {
            let none = NSMenuItem(title: catalog.isRefreshing && catalog.state.items.isEmpty ? "Loading your artifacts…"
                                  : "Every artifact is installed", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        } else {
            menu.addItem(heading("Artifacts without an app"))
            let how = NSMenuItem(title: "Opens in Claude, where you choose Install as App…", action: nil, keyEquivalent: "")
            how.isEnabled = false
            menu.addItem(how)
            let width = rowWidth(for: available.map { $0.title }, extra: 60)
            // Live search: typing hides the rows that don't match every word.
            let search = NSMenuItem()
            let field = MenuSearchView(width: width, placeholder: "Search \(available.count) artifacts")
            search.view = field
            menu.addItem(search)
            let noMatch = NSMenuItem(title: "No matches", action: nil, keyEquivalent: "")
            noMatch.isEnabled = false
            noMatch.isHidden = true
            menu.addItem(noMatch)
            var rows: [(NSMenuItem, String)] = []
            for art in available {
                let item = NSMenuItem(title: art.title, action: nil, keyEquivalent: "")
                let icon = NSImage(systemSymbolName: art.symbol, accessibilityDescription: nil)
                let open = RowButton(symbol: "arrow.up.forward.app", tip: "Open \(art.title) in Claude, then choose Install as App…", title: "Open")
                let row = MenuRowView(title: art.title, detail: art.kind, icon: icon, isOpen: nil, buttons: [open], width: width)
                open.onPress = { [weak self] in self?.install(art); row.dismissMenu() }
                row.onClick = { [weak self] in self?.install(art) }
                item.view = row
                menu.addItem(item)
                rows.append((item, (art.title + " " + art.kind).lowercased()))
            }
            field.onChange = { text in
                let words = text.lowercased().split(separator: " ").map(String.init)
                var shown = 0
                for (item, haystack) in rows {
                    let match = words.allSatisfy { haystack.contains($0) }
                    item.isHidden = !match
                    if match { shown += 1 }
                }
                noMatch.isHidden = shown > 0
            }
            field.onSubmit = { [weak self] in
                // Return opens the only match.
                let visible = rows.filter { !$0.0.isHidden }
                if visible.count == 1, let i = rows.firstIndex(where: { $0.0 === visible[0].0 }) {
                    self?.install(available[i])
                    field.dismissMenu()
                }
            }
        }
        menu.addItem(.separator())
        if catalog.state.signedIn {
            let refresh = action(catalog.isRefreshing ? "Refreshing…" : "Refresh", #selector(refreshCatalog))
            refresh.isEnabled = !catalog.isRefreshing
            menu.addItem(refresh)
            if let when = catalog.state.fetched {
                let f = RelativeDateTimeFormatter(); f.unitsStyle = .full
                let stamp = NSMenuItem(title: "Updated \(f.localizedString(for: when, relativeTo: Date()))", action: nil, keyEquivalent: "")
                stamp.isEnabled = false
                menu.addItem(stamp)
            }
            if let error = catalog.lastError {
                let e = NSMenuItem(title: error, action: nil, keyEquivalent: "")
                e.isEnabled = false
                menu.addItem(e)
            }
        }
        menu.addItem(action("Open Gallery in Claude", #selector(openGallery)))
        if catalog.state.signedIn { menu.addItem(action("Sign Out of claude.ai", #selector(signOut))) }
        return menu
    }

    /// Opens the artifact in the Claude app, where "Install as App…" lives.
    /// Claude only installs on the user's own click there (it checks for a real
    /// gesture and asks to confirm the name), so Armoire can't install directly.
    func install(_ art: CatalogItem) { openInClaude(path: art.href) }

    func openInClaude(path: String) {
        if let url = URL(string: "claude://claude.ai" + path), NSWorkspace.shared.open(url) { return }
        if let url = URL(string: "https://claude.ai" + path) { NSWorkspace.shared.open(url) }
    }

    @objc func openGallery() { openInClaude(path: "/artifacts") }
    @objc func refreshCatalog() { catalog.refresh() }
    @objc func signIn() { catalog.showSignIn() }
    @objc func signOut() { catalog.signOut() }

    func heading(_ title: String) -> NSMenuItem {
        if #available(macOS 14.0, *) { return NSMenuItem.sectionHeader(title: title) }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    /// Groups ▸ <group> ▸ tick apps in or out · Open All · Close All · Rename… · Delete
    ///        New Group…
    func groupsMenu(groups: [AppGroup], apps: [ArtifactApp]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (gi, group) in groups.enumerated() {
            let sub = NSMenu()
            sub.autoenablesItems = false
            sub.addItem(heading("Apps in \(group.name)"))
            for app in apps {
                let item = action(app.name, #selector(toggleMembership(_:)))
                item.representedObject = [gi, app.key] as [Any]
                item.state = group.apps.contains(app.key) ? .on : .off
                let icon = NSWorkspace.shared.icon(forFile: app.url.path)
                icon.size = NSSize(width: 16, height: 16)
                item.image = icon
                sub.addItem(item)
            }
            sub.addItem(.separator())
            let members = apps.filter { group.apps.contains($0.key) }
            let openAll = action("Open All", #selector(openGroup(_:)))
            openAll.representedObject = gi
            openAll.isEnabled = !members.isEmpty
            sub.addItem(openAll)
            let closeAll = action("Close All", #selector(closeGroup(_:)))
            closeAll.representedObject = gi
            closeAll.isEnabled = members.contains { !runningInstances(of: $0.url).isEmpty }
            sub.addItem(closeAll)
            sub.addItem(.separator())
            for (title, sel) in [("Rename…", #selector(renameGroup(_:))), ("Move Up", #selector(moveGroupUp(_:))),
                                 ("Delete Group", #selector(deleteGroup(_:)))] {
                let item = action(title, sel)
                item.representedObject = gi
                if sel == #selector(moveGroupUp(_:)) { item.isEnabled = gi > 0 }
                sub.addItem(item)
            }
            let groupItem = NSMenuItem(title: group.name, action: nil, keyEquivalent: "")
            groupItem.submenu = sub
            menu.addItem(groupItem)
        }
        if !groups.isEmpty { menu.addItem(.separator()) }
        menu.addItem(action("New Group…", #selector(newGroup)))
        return menu
    }

    /// Small text prompt; returns nil if cancelled or left empty.
    func ask(_ message: String, button: String, initial: String = "") -> String? {
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = initial
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard runFrontmost(alert) == .alertFirstButtonReturn else { return nil }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// A menu bar app isn't frontmost when its menu is clicked, so bring the
    /// dialog forward explicitly; otherwise typing goes to the app behind it.
    func runFrontmost(_ alert: NSAlert) -> NSApplication.ModalResponse {
        alert.window.level = .modalPanel
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            alert.window.makeKeyAndOrderFront(nil)
            alert.window.makeFirstResponder(alert.window.initialFirstResponder)
        }
        return alert.runModal()
    }

    @objc func newGroup() {
        guard let name = ask("New group name", button: "Create") else { return }
        var groups = loadGroups()
        groups.append(AppGroup(name: name, apps: []))
        saveGroups(groups)
    }

    @objc func renameGroup(_ sender: NSMenuItem) {
        guard let gi = sender.representedObject as? Int else { return }
        var groups = loadGroups()
        guard groups.indices.contains(gi),
              let name = ask("Rename \"\(groups[gi].name)\"", button: "Rename", initial: groups[gi].name) else { return }
        groups[gi].name = name
        saveGroups(groups)
    }

    @objc func deleteGroup(_ sender: NSMenuItem) {
        guard let gi = sender.representedObject as? Int else { return }
        var groups = loadGroups()
        guard groups.indices.contains(gi) else { return }
        let alert = NSAlert()
        alert.messageText = "Delete the group \"\(groups[gi].name)\"?"
        alert.informativeText = "The apps stay installed; they just leave this group."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard runFrontmost(alert) == .alertFirstButtonReturn else { return }
        groups.remove(at: gi)
        saveGroups(groups)
    }

    @objc func moveGroupUp(_ sender: NSMenuItem) {
        guard let gi = sender.representedObject as? Int, gi > 0 else { return }
        var groups = loadGroups()
        guard groups.indices.contains(gi) else { return }
        groups.swapAt(gi, gi - 1)
        saveGroups(groups)
    }

    @objc func toggleMembership(_ sender: NSMenuItem) {
        guard let info = sender.representedObject as? [Any], let gi = info[0] as? Int,
              let key = info[1] as? String else { return }
        var groups = loadGroups()
        guard groups.indices.contains(gi) else { return }
        if let idx = groups[gi].apps.firstIndex(of: key) { groups[gi].apps.remove(at: idx) }
        else { groups[gi].apps.append(key) }
        saveGroups(groups)
    }

    func members(ofGroup gi: Int) -> [ArtifactApp] {
        let groups = loadGroups()
        guard groups.indices.contains(gi) else { return [] }
        return installedApps().filter { groups[gi].apps.contains($0.key) }
    }

    @objc func openGroup(_ sender: NSMenuItem) {
        guard let gi = sender.representedObject as? Int else { return }
        for app in members(ofGroup: gi) {
            NSWorkspace.shared.openApplication(at: app.url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    @objc func closeGroup(_ sender: NSMenuItem) {
        guard let gi = sender.representedObject as? Int else { return }
        members(ofGroup: gi).flatMap { runningInstances(of: $0.url) }.forEach { $0.terminate() }
    }

    func action(_ title: String, _ sel: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc func pick(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        openApp(url)
    }

    func openApp(_ url: URL) {
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func runningInstances(of url: URL) -> [NSRunningApplication] {
        let path = url.standardizedFileURL.path
        return NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.standardizedFileURL.path == path }
    }

    @objc func close(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        runningInstances(of: url).forEach { $0.terminate() }
    }

    @objc func closeAll() {
        installedApps().flatMap { runningInstances(of: $0.url) }.forEach { $0.terminate() }
    }

    @objc func openFolder() {
        let dir = searchDirs.first { FileManager.default.fileExists(atPath: $0.path) } ?? searchDirs[0]
        NSWorkspace.shared.open(dir)
    }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Open at Login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            _ = runFrontmost(alert)
        }
    }

    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar app: no running indicator or app menu
app.run()
