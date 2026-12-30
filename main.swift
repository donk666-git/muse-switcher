import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 168, height: 38),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let switcher = Switcher()
    private var accounts = [Account]()
    private var bar: Bar?
    private let defaults = UserDefaults.standard
    private var placement = Placement(centeredOn: .top)
    private var nameKey: String {
        placement.vertical ? "showsVerticalNames" : "showsAccountNames"
    }
    private var named: Bool { defaults.bool(forKey: nameKey) }
    private var legacyOrigin: NSPoint?

    private func screenID(_ screen: NSScreen) -> Int? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.intValue
    }
    private var preferredScreen: NSScreen? {
        if let origin = legacyOrigin, let found = NSScreen.screens.first(where: { $0.frame.contains(origin) }) {
            return found
        }
        let id = defaults.integer(forKey: "barDisplay")
        return NSScreen.screens.first { screenID($0) == id } ?? panel.screen ?? NSScreen.main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        switcher.onError = { [weak self] message in self?.showError(message) }
        if let data = defaults.data(forKey: "barPlacement"),
           let saved = try? JSONDecoder().decode(Placement.self, from: data) {
            placement = saved
        } else if let saved = defaults.string(forKey: "barOrigin") {
            let parts = saved.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 && parts.allSatisfy({ $0.isFinite }) {
                legacyOrigin = NSPoint(x: parts[0], y: parts[1])
            }
        }
        reload()
        panel.orderFrontRegardless()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(screensChanged),
                           name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification,
                     NSWorkspace.didTerminateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(updateSelection), name: name, object: nil)
        }
    }

    @objc private func reload() {
        do {
            accounts = try Account.load()
            rebuildBar()
        } catch {
            if accounts.isEmpty {
                accounts = [Account(id: 1, name: "主账号")]
                rebuildBar()
            }
            showError("无法读取 accounts.json，已保留可用配置。\n\(error.localizedDescription)")
        }
    }

    private func rebuildBar(on display: NSScreen? = nil) {
        guard let screen = display ?? preferredScreen else { return }
        let area = screen.visibleFrame
        func makeView(named: Bool) -> Bar {
            Bar(accounts: accounts, named: named, menu: makeMenu(), vertical: placement.vertical)
        }
        var view = makeView(named: named)
        if view.frame.width > area.width - 2 * Placement.margin { view = makeView(named: false) }
        if let origin = legacyOrigin {
            legacyOrigin = nil
            let old = NSRect(origin: origin, size: view.frame.size)
            let edge = Edge.nearest(to: old, in: area)
            placement = Placement(frame: old, in: area, vertical: false,
                                  edge: edge?.vertical == false ? edge : nil)
            savePlacement(on: screen)
            view.menu?.items.forEach { item in
                if let edge = item.representedObject as? Edge {
                    item.state = edge == placement.edge ? .on : .off
                }
            }
        }
        view.onSelect = { [weak self] row in
            guard let self else { return }
            self.switcher.select(row, in: self.accounts)
        }
        view.onMove = { [weak self] rect, point, ended in
            self?.drag(rect, pointer: point, ended: ended)
        }
        bar = view
        panel.setFrame(placement.frame(size: view.frame.size, in: area), display: false)
        panel.contentView = view
        panel.invalidateShadow()
        updateSelection()
    }

    private func savePlacement(on screen: NSScreen) {
        defaults.set(try? JSONEncoder().encode(placement), forKey: "barPlacement")
        defaults.set(screenID(screen), forKey: "barDisplay")
    }
    private func drag(_ rect: NSRect, pointer: NSPoint, ended: Bool) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) })
                ?? panel.screen ?? NSScreen.main else { return }
        if !ended {
            panel.setFrameOrigin(rect.origin)
            return
        }
        let area = screen.visibleFrame
        let edge = Edge.nearest(to: rect, in: area)
        placement = Placement(frame: rect, in: area, vertical: placement.vertical, edge: edge)
        savePlacement(on: screen)
        rebuildBar(on: screen)
    }

    @objc private func updateSelection() {
        guard let front = NSWorkspace.shared.frontmostApplication else { return }
        bar?.selectedID = switcher.account(for: front, in: accounts)?.id
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        func item(_ title: String, _ selector: Selector) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: selector, keyEquivalent: "")
            item.target = self
            return item
        }
        item("显示账号名称", #selector(toggleNames)).state = named ? .on : .off
        menu.addItem(.separator())
        for edge in Edge.allCases {
            let option = item(edge.title, #selector(dock(_:)))
            option.representedObject = edge
            option.state = edge == placement.edge ? .on : .off
        }
        menu.addItem(.separator())
        _ = item("打开配置文件夹…", #selector(openFolder))
        _ = item("重新载入配置", #selector(reload))
        menu.addItem(.separator())
        _ = item("退出 Muse 切换栏", #selector(quit))
        return menu
    }
    @objc private func toggleNames() {
        defaults.set(!named, forKey: nameKey)
        rebuildBar()
    }
    @objc private func openFolder() { NSWorkspace.shared.open(Account.folder) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func dock(_ sender: NSMenuItem) {
        guard let edge = sender.representedObject as? Edge, let screen = panel.screen ?? NSScreen.main else { return }
        placement = Placement(centeredOn: edge)
        savePlacement(on: screen)
        rebuildBar(on: screen)
    }
    @objc private func screensChanged() { rebuildBar() }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Muse 切换栏"
        alert.informativeText = message
        alert.addButton(withTitle: "知道了")
        alert.addButton(withTitle: "打开配置文件夹")
        alert.window.level = .floating
        if alert.runModal() == .alertSecondButtonReturn { openFolder() }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
