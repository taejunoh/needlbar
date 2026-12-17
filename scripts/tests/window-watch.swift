// Read-only window watcher for `make swift-test`.
//
//   window-watch <root-pid> <report-file>   watch until the root process exits
//   window-watch --classify <pid,pid,...>   classify made-up windows from stdin (contract tests)
//
// It polls the window list every 50 ms and reports every window owned by the root's process tree
// that is on screen (or is a status item window, see below). It reads the list only: it posts no
// events, creates no windows and activates nothing. It never prints or stores anything about
// windows of processes outside the tree, because another checkout may be running tests too.
//
// Exit codes: 0 no window was seen, 1 a window was seen, 2 bad usage.
//
// Status item windows: AppKit status items live at the status window level (25). They do not show
// in the on-screen list on this Mac, so a slower look at the full window list (every 250 ms)
// reports a tree-owned window at that level even when it is not on screen. Unordered render
// windows are all at level 0 in the logs of earlier suite runs, so level 25 tells them apart. This
// has been checked only against made-up lists and those logs, never against a real status item.
//
// What it can miss: a window that is shown for less than one poll (50 ms), and a window of a
// process that exits before the tree refresh (250 ms) could see it. The suite's own windows are
// ordered in and out far slower than that when they are shown at all, but a flash can slip through.
//
// Unreadable list: when the window list cannot be read at all (nil or empty every time, as in a
// headless session) it says so on stderr and exits 0, so a session without a window server does
// not fail the suite.
import Darwin
import CoreGraphics
import Foundation

let statusWindowLevel = 25

struct WindowRecord: Equatable {
    var pid: Int32
    var owner: String
    var number: Int
    var width: Int
    var height: Int
    var layer: Int
    var onScreen: Bool
}

enum FindingKind: String {
    case onScreen = "on-screen"
    case statusItem = "status-item"
}

struct Finding: Equatable {
    var window: WindowRecord
    var kind: FindingKind
}

/// Pure classification: which of `windows` belong to the process `tree` and count as a failure.
/// An owned window that is on screen fails; an owned window at the status window level fails even
/// when it is not on screen; any other owned window (an unordered render window) is ignored.
func classify(_ windows: [WindowRecord], tree: Set<Int32>) -> [Finding] {
    var findings: [Finding] = []
    for window in windows where tree.contains(window.pid) {
        if window.onScreen {
            findings.append(Finding(window: window, kind: .onScreen))
        } else if window.layer == statusWindowLevel {
            findings.append(Finding(window: window, kind: .statusItem))
        }
    }
    return findings
}

func describe(_ finding: Finding, at time: String) -> String {
    let w = finding.window
    return "WINDOW kind=\(finding.kind.rawValue) owner=\(w.owner) pid=\(w.pid) size=\(w.width)x\(w.height) layer=\(w.layer) at=\(time)"
}

func parseTree(_ text: String) -> Set<Int32>? {
    var set = Set<Int32>()
    for part in text.split(separator: ",") {
        guard let pid = Int32(part), pid > 0 else { return nil }
        set.insert(pid)
    }
    return set.isEmpty ? nil : set
}

func usage() -> Never {
    FileHandle.standardError.write(Data("usage: window-watch <root-pid> <report-file> | window-watch --classify <pid,pid,...>\n".utf8))
    exit(2)
}

// MARK: made-up lists

/// stdin lines: pid|owner|width|height|layer|onscreen(0 or 1)
func runClassify(treeArgument: String) -> Never {
    guard let tree = parseTree(treeArgument) else { usage() }
    var windows: [WindowRecord] = []
    var number = 0
    while let line = readLine() {
        if line.isEmpty { continue }
        let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard f.count == 6, let pid = Int32(f[0]), let w = Int(f[2]), let h = Int(f[3]), let layer = Int(f[4]),
              f[5] == "0" || f[5] == "1" else { usage() }
        number += 1
        windows.append(WindowRecord(pid: pid, owner: f[1], number: number, width: w, height: h, layer: layer, onScreen: f[5] == "1"))
    }
    let findings = classify(windows, tree: tree)
    for finding in findings { print(describe(finding, at: "made-up")) }
    exit(findings.isEmpty ? 0 : 1)
}

// MARK: process tree

func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
    var info = proc_bsdinfo()
    let size = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
    return size == Int32(MemoryLayout<proc_bsdinfo>.size) ? info : nil
}

func parentMap() -> [Int32: Int32] {
    let count = proc_listallpids(nil, 0)
    guard count > 0 else { return [:] }
    var pids = [Int32](repeating: 0, count: Int(count) + 64)
    let got = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<Int32>.size))
    var map: [Int32: Int32] = [:]
    for pid in pids.prefix(Int(max(got, 0))) where pid > 0 {
        if let info = bsdInfo(pid) { map[pid] = Int32(info.pbi_ppid) }
    }
    return map
}

func descendants(of root: Int32, _ map: [Int32: Int32]) -> Set<Int32> {
    var set: Set<Int32> = [root]
    var changed = true
    while changed {
        changed = false
        for (pid, ppid) in map where set.contains(ppid) && !set.contains(pid) {
            set.insert(pid)
            changed = true
        }
    }
    return set
}

/// Alive and not a zombie that nobody has reaped yet.
func isRunning(_ pid: Int32) -> Bool {
    guard kill(pid, 0) == 0 || errno == EPERM else { return false }
    if let info = bsdInfo(pid), info.pbi_status == UInt32(SZOMB) { return false }
    return true
}

/// Walk up the parent chain of a pid that is not in the known tree yet (a child that appeared and
/// owns a window within one tree refresh).
func hasAncestor(_ pid: Int32, root: Int32) -> Bool {
    var current = pid
    for _ in 0..<64 {
        if current == root { return true }
        guard current > 1, let info = bsdInfo(current) else { return false }
        current = Int32(info.pbi_ppid)
    }
    return false
}

// MARK: window list

func readWindows(_ options: CGWindowListOption) -> [WindowRecord]? {
    if ProcessInfo.processInfo.environment["NEEDLBAR_WINDOW_WATCH_SIMULATE_UNREADABLE"] != nil { return nil }
    guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]], !list.isEmpty else {
        return nil
    }
    return list.map { w in
        let bounds = (w[kCGWindowBounds as String] as? [String: Any]) ?? [:]
        func number(_ key: String) -> Int { (bounds[key] as? NSNumber)?.intValue ?? 0 }
        return WindowRecord(
            pid: Int32(truncatingIfNeeded: (w[kCGWindowOwnerPID as String] as? Int) ?? 0),
            owner: (w[kCGWindowOwnerName as String] as? String) ?? "",
            number: (w[kCGWindowNumber as String] as? Int) ?? -1,
            width: number("Width"),
            height: number("Height"),
            layer: (w[kCGWindowLayer as String] as? Int) ?? -1,
            onScreen: (w[kCGWindowIsOnscreen as String] as? Bool) ?? options.contains(.optionOnScreenOnly)
        )
    }
}

// MARK: watch

func runWatch(rootArgument: String, reportPath: String) -> Never {
    guard let root = Int32(rootArgument), root > 1 else { usage() }
    FileManager.default.createFile(atPath: reportPath, contents: nil)
    guard let report = FileHandle(forWritingAtPath: reportPath) else {
        FileHandle.standardError.write(Data("window-watch: cannot write \(reportPath)\n".utf8))
        exit(2)
    }
    let start = Date()
    let clock = ISO8601DateFormatter()
    var tree: Set<Int32> = [root]
    var lastTree = Date.distantPast
    var lastAll = Date.distantPast
    var reported = Set<String>()
    var found = false
    var readAnything = false
    var rejected = Set<Int32>()

    func record(_ findings: [Finding], now: Date) {
        for finding in findings {
            let key = "\(finding.window.pid)/\(finding.window.number)/\(finding.kind.rawValue)"
            if reported.insert(key).inserted {
                found = true
                let offset = String(format: "+%.3fs", now.timeIntervalSince(start))
                let line = describe(finding, at: "\(clock.string(from: now)) \(offset)")
                report.write(Data((line + "\n").utf8))
            }
        }
    }

    /// Windows of pids outside the known tree are checked once against the parent chain.
    func ownedList(_ windows: [WindowRecord]) -> [WindowRecord] {
        for pid in Set(windows.map(\.pid)) where !tree.contains(pid) && !rejected.contains(pid) {
            if hasAncestor(pid, root: root) { tree.insert(pid) } else { rejected.insert(pid) }
        }
        return windows
    }

    repeat {
        let now = Date()
        if now.timeIntervalSince(lastTree) > 0.25 {
            tree.formUnion(descendants(of: root, parentMap()))
            rejected.removeAll()
            lastTree = now
        }
        if let onScreen = readWindows([.optionOnScreenOnly]) {
            readAnything = true
            record(classify(ownedList(onScreen), tree: tree), now: now)
        }
        if now.timeIntervalSince(lastAll) > 0.25 {
            lastAll = now
            if let all = readWindows([.optionAll]) {
                readAnything = true
                record(classify(ownedList(all), tree: tree), now: now)
            }
        }
        usleep(50_000)
    } while isRunning(root)

    if !readAnything {
        FileHandle.standardError.write(Data("window-watch: the window list cannot be read in this session (headless?); no window check was made\n".utf8))
    }
    exit(found ? 1 : 0)
}

let arguments = CommandLine.arguments
if arguments.count == 3, arguments[1] == "--classify" {
    runClassify(treeArgument: arguments[2])
} else if arguments.count == 3 {
    runWatch(rootArgument: arguments[1], reportPath: arguments[2])
} else {
    usage()
}
