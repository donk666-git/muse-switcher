import Cocoa

final class Switcher {
    static let museID = "com.meta.endo"
    static let chromeID = "com.google.Chrome"
    private let workspace = NSWorkspace.shared
    private var opening = Set<Int>()
    var onError: ((String) -> Void)?

    func account(for app: NSRunningApplication, in accounts: [Account]) -> Account? {
        switch app.bundleIdentifier {
        case Self.museID:
            return accounts.first(where: \.isNative)
        case Self.chromeID:
            guard let args = ChromeProfile.arguments(of: app.processIdentifier) else { return nil }
            return ChromeProfile.match(args, in: accounts)
        default:
            return nil
        }
    }

    func select(_ target: Account, in accounts: [Account]) {
        if target.isNative {
            reopenMuse()
            return
        }
        let browsers = NSRunningApplication.runningApplications(withBundleIdentifier: Self.chromeID)
        if let instance = browsers.first(where: { account(for: $0, in: accounts)?.id == target.id }) {
            if instance.isHidden { instance.unhide() }
            if !instance.activate(options: [.activateAllWindows]) {
                onError?("无法激活「\(target.name)」。请检查该账号的 Chrome 窗口。")
            }
            return
        }

        // Multiple clicks while Chrome is starting must not launch multiple windows.
        guard !opening.contains(target.id) else { return }
        if let url = target.launcherURL {
            guard let executable = Bundle(url: url)?.executableURL,
                  FileManager.default.isExecutableFile(atPath: executable.path) else {
                onError?("找不到可用的「\(url.lastPathComponent)」。请检查桌面的「Muse 多账号」文件夹、启动器名称和访问权限。")
                return
            }
            open(url, name: target.name)
        } else {
            guard let chrome = workspace.urlForApplication(withBundleIdentifier: Self.chromeID) else {
                onError?("请先安装 Google Chrome，或在 accounts.json 里为副账号指定启动器。")
                return
            }
            open(chrome, name: target.name, arguments: target.chromeArguments)
        }
        opening.insert(target.id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.opening.remove(target.id)
        }
    }

    private func reopenMuse() {
        // A running process can have no open windows. Launch Services sends a
        // reopen event to it, just as clicking the app in the Dock would.
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Self.museID).first
        let candidates = [
            running?.bundleURL,
            URL(fileURLWithPath: "/Applications/Muse.app"),
            Account.home.appendingPathComponent("Applications/Muse.app"),
            workspace.urlForApplication(withBundleIdentifier: Self.museID)
        ]
        guard let url = candidates.compactMap({ $0 }).first(where: {
            Bundle(url: $0)?.bundleIdentifier == Self.museID
        }) else {
            onError?("找不到 Muse 桌面应用，请先安装 Muse.app。")
            return
        }
        if running?.isHidden == true { running?.unhide() }
        open(url, name: "Muse")
    }

    private func open(_ url: URL, name: String, arguments: [String] = []) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.createsNewApplicationInstance = !arguments.isEmpty
        config.arguments = arguments
        workspace.openApplication(at: url, configuration: config) { [weak self] _, error in
            guard let error else { return }
            DispatchQueue.main.async {
                self?.onError?("无法打开「\(name)」。\n\(error.localizedDescription)")
            }
        }
    }
}
