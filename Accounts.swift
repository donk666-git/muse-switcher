import Foundation

struct Account: Codable, Equatable {
    let id: Int
    let name: String
    var launcher: String?

    var isNative: Bool { id == 1 }
    var badge: String { isNative ? "主" : String(id) }
    var chromeArguments: [String] {
        ["--user-data-dir=\(profileURL.path)", "--profile-directory=Default",
         "--no-first-run", "--no-default-browser-check", "--app=https://muse.ai/"]
    }

    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let folder = home.appendingPathComponent("Library/Application Support/MuseSwitcher", isDirectory: true)
    static let config = folder.appendingPathComponent("accounts.json")
    var avatarURL: URL { Self.folder.appendingPathComponent("\(id).png") }
    var launcherURL: URL? {
        launcher.map { Self.home.appendingPathComponent("Desktop/Muse 多账号").appendingPathComponent($0) }
    }
    var profileURL: URL {
        Self.home.appendingPathComponent("Library/Application Support/MuseMultiAccount/account-\(id)")
    }

    struct Invalid: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static func parse(_ data: Data) throws -> [Account] {
        let rows = try JSONDecoder().decode([Account].self, from: data)
        guard rows.first?.isNative == true, Set(rows.map(\.id)).count == rows.count else {
            throw Invalid("第一项必须是主账号（id 为 1），各项 id 不能重复。")
        }
        for row in rows {
            guard (1...9).contains(row.id),
                  !row.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  row.name.rangeOfCharacter(from: .controlCharacters) == nil else {
                throw Invalid("id 必须在 1 到 9 之间，名称应为单行非空文本。")
            }
            if let file = row.launcher {
                guard !row.isNative, file.count > 4, file.hasSuffix(".app"),
                      !file.contains("/"), !file.contains(":"),
                      file.rangeOfCharacter(from: .controlCharacters) == nil else {
                    throw Invalid("只为副账号填写 launcher，使用 .app 文件名，不要填写路径。")
                }
            }
        }
        let launchers = rows.compactMap { $0.launcher?.lowercased() }
        guard Set(launchers).count == launchers.count else {
            throw Invalid("请为每个副账号指定不同的启动器。")
        }
        return rows
    }

    static func load() throws -> [Account] {
        let fm = FileManager.default
        if !fm.fileExists(atPath: config.path) {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
            guard let source = Bundle.main.url(forResource: "accounts.example", withExtension: "json")
            else { throw Invalid("找不到默认配置，请重新编译切换栏。") }
            try fm.copyItem(at: source, to: config)
        }
        return try parse(Data(contentsOf: config))
    }
}

// Read only the argument vector of candidate Chrome processes. No shell or ps parsing.
enum ChromeProfile {
    static func arguments(of pid: pid_t) -> [String]? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var length = 0
        guard sysctl(&mib, 3, nil, &length, nil, 0) == 0, length > 4 else { return nil }
        var bytes = [UInt8](repeating: 0, count: length)
        let result = bytes.withUnsafeMutableBytes {
            sysctl(&mib, 3, $0.baseAddress, &length, nil, 0)
        }
        guard result == 0, length >= 4, length <= bytes.count else { return nil }
        // KERN_PROCARGS2 starts with argc, the executable path and NUL padding.
        let count = bytes.withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) }
        guard count > 0, let end = bytes[4..<length].firstIndex(of: 0),
              let start = bytes[end..<length].firstIndex(where: { $0 != 0 }) else { return nil }
        var args = [String]()
        var offset = start
        while args.count < count {
            guard let next = bytes[offset..<length].firstIndex(of: 0) else { return nil }
            args.append(String(decoding: bytes[offset..<next], as: UTF8.self))
            offset = next + 1
        }
        return args
    }

    static func match(_ args: [String], in accounts: [Account]) -> Account? {
        let flag = "--user-data-dir"
        var path: String?
        for (index, arg) in args.enumerated() {
            if arg == "--" { break }
            if arg.hasPrefix(flag + "=") {
                path = String(arg.dropFirst(flag.count + 1))
            } else if arg == flag, index + 1 < args.count {
                path = args[index + 1]
            }
        }
        guard let path, path.hasPrefix("/") else { return nil }
        let normalized = URL(fileURLWithPath: path).standardizedFileURL.path
        return accounts.first { !$0.isNative && $0.profileURL.path == normalized }
    }
}
