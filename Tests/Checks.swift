import CoreGraphics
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
        // Negative coordinates simulate a display on the left of the primary one.
        let screen = CGRect(x: -1440, y: 60, width: 1440, height: 840)
        let vertical = CGSize(width: 38, height: 168)
        let horizontal = CGSize(width: 168, height: 38)
        let presets: [(Edge, CGPoint)] = [
            (.left, CGPoint(x: -1432, y: 396)), (.right, CGPoint(x: -46, y: 396)),
            (.top, CGPoint(x: -804, y: 854)), (.bottom, CGPoint(x: -804, y: 68))
        ]
        for (edge, origin) in presets {
            let dock = Placement(centeredOn: edge)
            let size = dock.vertical ? vertical : horizontal
            let rect = dock.frame(size: size, in: screen)
            check(rect.origin == origin, "Centered preset and margin")
            check(Edge.nearest(to: rect, in: screen) == edge, "Edge detection")
            let data = try JSONEncoder().encode(dock)
            let restored = try JSONDecoder().decode(Placement.self, from: data)
            check(restored.frame(size: size, in: screen) == rect, "Restore after restart")
        }
        let floating = CGRect(x: -950, y: 250, width: 38, height: 168)
        check(Edge.nearest(to: floating, in: screen) == nil, "Free placement")
        let free = Placement(frame: floating, in: screen, vertical: true, edge: nil)
        check(free.vertical && free.frame(size: vertical, in: screen) == floating, "Keep orientation")
        let right = Placement(frame: floating, in: screen, vertical: false, edge: .right)
        check(right.vertical, "Horizontal to vertical")
        let expanded = right.frame(size: CGSize(width: 84, height: 168), in: screen)
        check(expanded.maxX == screen.maxX - 8 && expanded.midY == floating.midY, "Names expand inward")
        let smaller = CGRect(x: 0, y: 0, width: 800, height: 550)
        check(smaller.contains(right.frame(size: vertical, in: smaller)), "Screen resize")
        let outside = CGRect(x: -2000, y: 950, width: 38, height: 168)
        let clamped = Placement(frame: outside, in: screen, vertical: true, edge: nil)
        check(screen.contains(clamped.frame(size: vertical, in: screen)), "Clamp missing display")
        print("Passed \(checks) checks.")
    }
}
