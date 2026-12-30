import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 168, height: 38),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let switcher = Switcher()
    private var accounts = [Account]()
    private var bar: Bar?
    private let defaults = UserDefaults.standard
    private var named: Bool { defaults.bool(forKey: "showsAccountNames") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        switcher.onError = { [weak self] message in self?.showError(message) }
        reload()
        panel.orderFrontRegardless()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(moved), name: NSWindow.didMoveNotification, object: panel)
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

    private func rebuildBar() {
        let oldFrame = bar == nil ? nil : panel.frame
        var view = Bar(accounts: accounts, named: named, menu: makeMenu())
        if let screen = panel.screen ?? NSScreen.main, view.frame.width > screen.visibleFrame.width - 8 {
            view = Bar(accounts: accounts, named: false, menu: makeMenu())
        }
        view.onSelect = { [weak self] row in
            guard let self else { return }
            self.switcher.select(row, in: self.accounts)
        }
        bar = view
        let size = view.frame.size
        panel.setContentSize(size)
        panel.contentView = view
        if let oldFrame {
            position(NSPoint(x: oldFrame.midX - size.width/2, y: oldFrame.minY))
        } else if let saved = defaults.string(forKey: "barOrigin") {
            let parts = saved.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 && parts.allSatisfy({ $0.isFinite }) {
                position(NSPoint(x: parts[0], y: parts[1]))
            } else { centerAtTop() }
        } else { centerAtTop() }
        updateSelection()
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
        _ = item("移到屏幕顶部中央", #selector(centerAtTop))
        menu.addItem(.separator())
        _ = item("打开配置文件夹…", #selector(openFolder))
        _ = item("重新载入配置", #selector(reload))
        menu.addItem(.separator())
        _ = item("退出 Muse 切换栏", #selector(quit))
        return menu
    }
    @objc private func toggleNames() {
        defaults.set(!named, forKey: "showsAccountNames")
        rebuildBar()
    }
    @objc private func openFolder() { NSWorkspace.shared.open(Account.folder) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func centerAtTop() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let f = screen.visibleFrame
        position(NSPoint(x: f.midX - panel.frame.width/2, y: f.maxY - panel.frame.height - 6))
    }
    private func position(_ origin: NSPoint) {
        let rect = NSRect(origin: origin, size: panel.frame.size)
        let screen = NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main
        guard let f = screen?.visibleFrame.insetBy(dx: 4, dy: 4) else { return }
        panel.setFrameOrigin(NSPoint(x: max(f.minX, min(origin.x, f.maxX - rect.width)).rounded(),
                                     y: max(f.minY, min(origin.y, f.maxY - rect.height)).rounded()))
    }
    @objc private func screensChanged() { position(panel.frame.origin) }
    @objc private func moved() {
        let o = panel.frame.origin
        defaults.set("\(o.x),\(o.y)", forKey: "barOrigin")
    }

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
