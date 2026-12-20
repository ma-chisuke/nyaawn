// Records of session state. The hook writes one file per session, and the app reads them.
import Darwin
import Foundation

enum SessionState: String, Codable { case idle, working, waiting, done }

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

func procInfo(_ pid: pid_t) -> (ppid: pid_t, name: String, tty: String?)? {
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
    return (info.kp_eproc.e_ppid, name, tty)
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

// MARK: - hook

// Maps a hook event to a state. nil means: keep the current state.
func nextState(event: String, input: [String: Any], previous: SessionState?) -> SessionState? {
    switch event {
    case "SessionStart": return previous ?? .idle
    case "UserPromptSubmit", "PostToolUse", "PostToolUseFailure", "PermissionDenied", "SubagentStart":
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
    case "Stop", "StopFailure":
        return .done
    case "Interrupt":
        return .idle
    default:
        return nil
    }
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

    let url = Paths.sessions.appendingPathComponent(fileName(for: sid))
    let prev = readRecord(url)
    // Async hooks can finish out of order, so never overwrite a newer record.
    if let p = prev, p.updated > now { exit(0) }
    guard let state = nextState(event: event, input: input, previous: prev?.state) ?? prev?.state else { exit(0) }
    let failed = event == "PostToolUseFailure" || event == "StopFailure"
    let record = SessionRecord(
        session_id: sid,
        cwd: input["cwd"] as? String ?? prev?.cwd ?? "",
        state: state,
        event: event,
        updated: now,
        started: prev?.started ?? now,
        pid: ownerPID() ?? prev?.pid,
        flash: failed ? now : prev?.flash
    )
    writeRecord(record)
    exit(0)
}

// Prints the hooks to add to settings.json. They run the installed copy when there is one, and this executable otherwise.
func printHooks() {
    let installed = Installed.binary.path
    let exe = FileManager.default.isExecutableFile(atPath: installed) ? installed : (Bundle.main.executablePath ?? CommandLine.arguments[0])
    let events = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
                  "PermissionRequest", "PermissionDenied", "Notification", "Stop", "StopFailure", "Interrupt"]
    var hooks: [String: Any] = [:]
    for e in events {
        hooks[e] = [["hooks": [["type": "command", "command": "'\(exe)' hook", "async": true, "timeout": 10]]]]
    }
    let obj: [String: Any] = ["hooks": hooks]
    let data = try! JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    print(String(data: data, encoding: .utf8)!)
}
