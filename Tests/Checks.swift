import Foundation

@main
struct Checks {
    static func main() throws {
        var checks = 0
        func check(_ value: Bool, _ message: String) {
            precondition(value, message)
            checks += 1
        }
        let sample = try Data(contentsOf: URL(fileURLWithPath: "accounts.example.json"))
        let rows = try Account.parse(sample)
        check(rows.map(\.id) == [1, 2, 3, 4], "Sample accounts")
        check(rows.first?.isNative == true && rows.dropFirst().allSatisfy { !$0.isNative }, "Native route")
        for row in rows.dropFirst() {
            let args = row.chromeArguments
            check(args.contains("--app=https://muse.ai/"), "Website")
            check(ChromeProfile.match(args, in: rows) == row, "Chrome launch/match round trip")
        }
        let dir = rows[1].profileURL.path
        func match(_ args: [String]) -> Int? { ChromeProfile.match(args, in: rows)?.id }
        check(match(["--user-data-dir", dir + "/"]) == 2, "Separated argument, trailing slash")
        check(match(["--user-data-dir=\(dir)0"]) == nil, "account-20 is not account-2")
        check(match(["--user-data-dir=/tmp/MuseMultiAccount/account-2"]) == nil, "Different root")
        check(match(["--app=https://example.invalid/\(dir)"]) == nil, "Unrelated argument")
        check(match(["--", "--user-data-dir=\(dir)"]) == nil, "End of options")
        check(match(["--user-data-dir"]) == nil, "Missing path")
        check(match([]) == nil, "Ordinary Chrome")
        check(match(["--user-data-dir=\(rows[0].profileURL.path)"]) == nil, "Native never matches Chrome")
        check(ChromeProfile.arguments(of: getpid())?.first == CommandLine.arguments.first, "Read current argv")
        let primary = Account(id: 1, name: "Main")
        let launcher = Account(id: 2, name: "Two", launcher: "Custom 2.app")
        let custom = try Account.parse(JSONEncoder().encode([primary, launcher]))
        check(custom.last?.launcherURL?.lastPathComponent == "Custom 2.app", "Custom launcher")
        check(custom.last?.launcherURL?.deletingLastPathComponent().lastPathComponent == "Muse 多账号", "Location")
        let invalid: [[Account]] = [
            [], [launcher], [primary, primary], [primary, Account(id: 10, name: "Ten")],
            [primary, Account(id: 2, name: "   ")], [primary, Account(id: 2, name: "a\nb")],
            [Account(id: 1, name: "Main", launcher: "Other.app")],
            [primary, Account(id: 2, name: "Two", launcher: "../Other.app")],
            [primary, Account(id: 2, name: "Two", launcher: "/tmp/Other.app")],
            [primary, Account(id: 2, name: "Two", launcher: "run.command")],
            [primary, launcher, Account(id: 3, name: "Three", launcher: "custom 2.app")]
        ]
        for test in invalid {
            let data = try JSONEncoder().encode(test)
            check((try? Account.parse(data)) == nil, "Unexpectedly accepted invalid config")
        }
        check((try? Account.parse(Data("{".utf8))) == nil, "Corrupt JSON")
        print("Passed \(checks) checks.")
    }
}
