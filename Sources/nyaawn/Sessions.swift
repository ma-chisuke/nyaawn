// Records of session state. The hook writes one file per session, and the app reads them.
import Darwin
import Foundation

// limited: the session stopped at a usage limit or a rate limit, and goes on when the limit is over.
enum SessionState: String, Codable { case idle, working, waiting, done, limited }

struct SessionRecord: Codable {
    var session_id: String
    var cwd: String
    var state: SessionState
    var event: String
    var updated: Double
    var started: Double
    var pid: Int32?
    // A one-off reaction, such as bristling after a failure. The time tells a new one from one already shown.
    var flash: Double?
    // When the session last compacted its context. The cat coughs up a hairball once for each time.
    var compacted: Double? = nil
    // When the session stopped while a subagent of it still ran, and so stayed at working. nil once it has gone on.
    var waitsSince: Double? = nil
}

enum Paths {
    static var base: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/nyaawn")
    }
    static var sessions: URL { base.appendingPathComponent("sessions") }
}

func fileName(for sessionID: String) -> String {
    let ok = sessionID.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    return (ok && !sessionID.isEmpty ? sessionID : String(fnv(sessionID), radix: 16)) + ".json"
}

func readRecord(_ url: URL) -> SessionRecord? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(SessionRecord.self, from: data)
}

func writeRecord(_ r: SessionRecord) {
    let dir = Paths.sessions
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let url = dir.appendingPathComponent(fileName(for: r.session_id))
    let tmp = dir.appendingPathComponent(".\(UUID().uuidString).tmp")
    guard let data = try? JSONEncoder().encode(r) else { return }
    do {
        try data.write(to: tmp)
        // Replace the file by rename, so a reader never sees a half-written file.
        if rename(tmp.path, url.path) != 0 { try? FileManager.default.removeItem(at: tmp) }
    } catch {
        try? FileManager.default.removeItem(at: tmp)
    }
}

func removeRecord(_ sessionID: String) {
    try? FileManager.default.removeItem(at: Paths.sessions.appendingPathComponent(fileName(for: sessionID)))
}

func processAlive(_ pid: Int32) -> Bool {
    kill(pid, 0) == 0 || errno == EPERM
}

func procInfo(_ pid: pid_t) -> (ppid: pid_t, name: String, tty: String?, started: Double)? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
    let name = withUnsafePointer(to: &info.kp_proc.p_comm) {
        $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXCOMLEN) + 1) { String(cString: $0) }
    }
    // The terminal device, such as "ttys003", when the process has one.
    let dev = info.kp_eproc.e_tdev
    let tty = dev == -1 ? nil : devname(dev, S_IFCHR).map { String(cString: $0) }
    return (info.kp_eproc.e_ppid, name, tty, startTime(info))
}

// The time when a process started, in seconds since 1970.
func startTime(_ info: kinfo_proc) -> Double {
    let t = info.kp_proc.p_un.__p_starttime
    return Double(t.tv_sec) + Double(t.tv_usec) / 1e6
}

// The children of a process, each with the time when it started.
func children(of parent: pid_t) -> [(pid: pid_t, started: Double)] {
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL]
    var size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0 else { return [] }
    // Leave room for processes that start between the two calls.
    size += size / 8
    let stride = MemoryLayout<kinfo_proc>.stride
    var procs = [kinfo_proc](repeating: kinfo_proc(), count: size / stride)
    guard sysctl(&mib, 3, &procs, &size, nil, 0) == 0 else { return [] }
    return procs.prefix(size / stride).filter { $0.kp_eproc.e_ppid == parent }.map { ($0.kp_proc.p_pid, startTime($0)) }
}

// The path of the program that a process runs.
func processPath(_ pid: pid_t) -> String? {
    var buf = [CChar](repeating: 0, count: 4096)
    return proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? String(cString: buf) : nil
}

// The environment of a process of the same user, read from the kernel. Empty when the process is gone or belongs to someone else.
func processEnvironment(_ pid: pid_t) -> [String: String] {
    var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
    var size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [:] }
    var buf = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0 else { return [:] }
    // The buffer holds the number of arguments, the path of the executable, the arguments, and then the environment.
    let argc = buf.withUnsafeBytes { $0.load(as: Int32.self) }
    var i = MemoryLayout<Int32>.size
    func skipString() { while i < size, buf[i] != 0 { i += 1 } }
    func skipZeros() { while i < size, buf[i] == 0 { i += 1 } }
    skipString(); skipZeros()
    for _ in 0..<argc { skipString(); i += 1 }
    var env: [String: String] = [:]
    while i < size, buf[i] != 0 {
        let start = i
        skipString()
        let entry = String(decoding: buf[start..<i], as: UTF8.self)
        if let eq = entry.firstIndex(of: "=") { env[String(entry[..<eq])] = String(entry[entry.index(after: eq)...]) }
        i += 1
    }
    return env
}

// The Claude Code process that ran the hook. Shells between the two are skipped.
func ownerPID() -> Int32? {
    var pid = getppid()
    for _ in 0..<4 {
        guard let info = procInfo(pid) else { return nil }
        if ["sh", "bash", "zsh", "dash", "fish", "env"].contains(info.name) && info.ppid > 1 {
            pid = info.ppid
        } else {
            return pid
        }
    }
    return pid
}

// Reads the records, and removes those of sessions that have ended: their Claude Code process is gone,
// or they have not changed for 12 hours.
func loadSessions(cleanup: Bool) -> [SessionRecord] {
    let fm = FileManager.default
    guard let names = try? fm.contentsOfDirectory(atPath: Paths.sessions.path) else { return [] }
    let now = Date().timeIntervalSince1970
    var out: [SessionRecord] = []
    for name in names where name.hasSuffix(".json") && !name.hasPrefix(".") {
        let url = Paths.sessions.appendingPathComponent(name)
        guard let r = readRecord(url) else { continue }
        let dead = (r.pid.map { !processAlive($0) } ?? false) || now - r.updated > 12 * 3600
        if dead {
            if cleanup { try? fm.removeItem(at: url) }
            continue
        }
        out.append(r)
    }
    return out
}

// MARK: - Stop hooks that still run

// `Stop` does not say that the turn has ended. Claude Code starts all the Stop hooks of a session at once, and ours
// is only one of them. Another one, such as a hook that runs the checks of a project, can take minutes, and can then
// tell Claude to go on. No event reports that: the next one is Claude's next tool call or its next `Stop`.
// So the app holds a session at working while the hooks that started together with ours still run. After hooks that
// ran for a while, it waits a little longer for Claude to go on. Hooks that end soon, such as one that plays a sound,
// do not delay the cat.
final class StopHooks {
    // Hooks of one event start within this many seconds of each other.
    static let together = 0.5
    // Hooks that ran this long are taken for checks, which may send Claude back to work.
    static let slow = 3.0
    // How long to wait after such hooks for Claude to go on.
    static let grace = 10.0
    // A hook that never ends, such as one that runs in the background, does not hold the cat for ever.
    // Neither does a subagent that the session waits for and that gives no sign of life.
    static let limit = 600.0

    private struct Watch {
        var stop: Double
        var hooks: [(pid: pid_t, started: Double)]
        var had: Bool
        var ended: Double?
    }
    private var watches: [String: Watch] = [:]

    // The records, with done turned back into working where the Stop hooks of the session have not settled.
    func settle(_ records: [SessionRecord], now: Double = Date().timeIntervalSince1970) -> [SessionRecord] {
        var seen: Set<String> = []
        let out = records.map { r -> SessionRecord in
            seen.insert(r.session_id)
            // A `Stop` that left the state at working waits for a subagent. Each tool call of the subagent writes the
            // record again. A record that nothing has touched for this long is of a subagent that is taken for gone,
            // unless a tool call is under way: that can take longer.
            if r.state == .working, r.waitsSince != nil || r.event == "Stop", r.event != "PreToolUse",
               now - r.updated >= StopHooks.limit {
                watches[r.session_id] = nil
                var done = r
                done.state = .done
                return done
            }
            // An event after `Stop` that leaves the state at done, such as the notification that Claude waits for input,
            // ends the watch as well.
            guard r.state == .done, r.event == "Stop", let pid = r.pid else {
                watches[r.session_id] = nil
                return r
            }
            var w = watches[r.session_id] ?? Watch(stop: 0, hooks: [], had: false, ended: nil)
            if w.stop != r.updated {
                let hooks = children(of: pid).filter { abs($0.started - r.updated) <= StopHooks.together }
                w = Watch(stop: r.updated, hooks: hooks, had: !hooks.isEmpty, ended: nil)
            }
            // The start time tells a hook from a later process that got the same ID.
            w.hooks = w.hooks.filter { procInfo($0.pid)?.started == $0.started }
            if w.hooks.isEmpty, w.had, w.ended == nil { w.ended = now }
            watches[r.session_id] = w
            var held = false
            if !w.hooks.isEmpty {
                held = now - w.stop < StopHooks.limit
            } else if let ended = w.ended {
                held = ended - w.stop >= StopHooks.slow && now - ended < StopHooks.grace
            }
            guard held else { return r }
            var working = r
            working.state = .working
            return working
        }
        watches = watches.filter { seen.contains($0.key) }
        return out
    }
}

// MARK: - hook

// Whether a session that stops still has a subagent that runs in the background. Its answer is not there yet, and
// it goes on by itself when the subagent ends, or when the user stops the subagent: then `UserPromptSubmit` arrives,
// although the user typed nothing. A shell in the background does not count, because a development server never ends.
func waitsForSubagent(_ input: [String: Any]) -> Bool {
    let tasks = input["background_tasks"] as? [[String: Any]] ?? []
    return tasks.contains { ($0["type"] as? String) == "subagent" && ($0["status"] as? String) == "running" }
}

// Whether a turn ended because of a limit: a usage limit of a subscription, or a rate limit of the API.
func isLimit(_ input: [String: Any]) -> Bool {
    (input["hook_event_name"] as? String) == "StopFailure" && (input["error"] as? String) == "rate_limit"
}

// Maps a hook event to a state. nil means: keep the current state.
func nextState(event: String, input: [String: Any], previous: SessionState?) -> SessionState? {
    switch event {
    case "SessionStart": return previous ?? .idle
    case "UserPromptSubmit", "PostToolUse", "PostToolUseFailure", "PermissionDenied":
        return .working
    case "PreToolUse":
        return (input["tool_name"] as? String) == "AskUserQuestion" ? .waiting : .working
    case "PermissionRequest", "Elicitation":
        return .waiting
    case "Notification":
        switch input["notification_type"] as? String {
        case "permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input":
            return .waiting
        default:
            return nil
        }
    case "Stop":
        return waitsForSubagent(input) ? .working : .done
    case "StopFailure":
        // Any other error leaves the turn unfinished until the user does something: tries again, logs in, or pays.
        // So it calls the user, as a question does. A check mark would say that the answer is there.
        return isLimit(input) ? .limited : .waiting
    case "Interrupt":
        return .idle
    default:
        return nil
    }
}

// The record of a session after an event, or nil when the event changes nothing.
// `pid` finds the Claude Code process. It is asked only when there is a record to write.
func nextRecord(input: [String: Any], previous: SessionRecord?, now: Double, pid: () -> Int32?) -> SessionRecord? {
    guard let sid = input["session_id"] as? String, let event = input["hook_event_name"] as? String else { return nil }
    // Async hooks can finish out of order, so never overwrite a newer record.
    if let p = previous, p.updated > now { return nil }
    guard let state = nextState(event: event, input: input, previous: previous?.state) ?? previous?.state else { return nil }
    // A limit is no failure to bristle at: the cat waits under an hourglass.
    let failed = event == "PostToolUseFailure" || (event == "StopFailure" && !isLimit(input))
    // After a compaction, typed or automatic, Claude Code sends SessionStart with this source.
    let compacted = event == "SessionStart" && (input["source"] as? String) == "compact"
    // The wait for a subagent begins with a `Stop` that leaves the state at working, and lasts through the events of
    // the subagent, until the session goes on or stops for good.
    let waitsSince: Double?
    switch event {
    case "Stop": waitsSince = state == .working ? now : nil
    case "UserPromptSubmit", "StopFailure", "Interrupt": waitsSince = nil
    default: waitsSince = previous?.waitsSince
    }
    return SessionRecord(
        session_id: sid,
        cwd: input["cwd"] as? String ?? previous?.cwd ?? "",
        state: state,
        event: event,
        updated: now,
        started: previous?.started ?? now,
        pid: pid() ?? previous?.pid,
        flash: failed ? now : previous?.flash,
        compacted: compacted ? now : previous?.compacted,
        waitsSince: waitsSince
    )
}

// Run by a Claude Code hook. Reads the hook's JSON from stdin, writes the record, and prints nothing.
func runHook() -> Never {
    let now = Date().timeIntervalSince1970
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let input = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let sid = input["session_id"] as? String,
          let event = input["hook_event_name"] as? String
    else { exit(0) }

    if event == "SessionEnd" { removeRecord(sid); exit(0) }

    let prev = readRecord(Paths.sessions.appendingPathComponent(fileName(for: sid)))
    if let record = nextRecord(input: input, previous: prev, now: now, pid: ownerPID) { writeRecord(record) }
    exit(0)
}

// Prints the hooks to add to settings.json. They run the installed copy when there is one, and this executable otherwise.
func printHooks() {
    var hooks: [String: Any] = [:]
    for e in hookEvents {
        hooks[e] = [["hooks": [["type": "command", "command": hookCommand(), "async": true, "timeout": 10]]]]
    }
    let obj: [String: Any] = ["hooks": hooks]
    let data = try! JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    print(String(data: data, encoding: .utf8)!)
}
