// Brings the terminal of a session to the front: what a click on a cat does.
//
// Sessions run in many setups, so nothing here is made for one terminal. It walks up from the Claude Code process of the
// session, from each process to the one that started it, and acts on what it meets:
//   - the server of a terminal multiplexer that holds the session: it selects the session's pane (see `multiplexers`),
//     and the walk goes on from the multiplexer's client, which is where the pane is drawn;
//   - an app with windows: it comes to the front, and the walk ends. This works with every terminal and editor;
//   - a terminal app that can be scripted then selects the tab of the session (see `tabScripts`).
// Each step is optional. A setup that none of them knows still gets its app in front.
import AppKit

let focusNotification = Notification.Name("\(Installed.label).focus")

// Runs a command and returns its exit status and what it printed.
@discardableResult
func runCommand(_ path: String, _ args: [String], env: [String: String] = [:]) -> (status: Int32, out: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.environment = ProcessInfo.processInfo.environment.merging(env) { $1 }
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    guard (try? p.run()) != nil else { return (-1, "cannot run \(path)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
}

// The app runs under launchd with a short PATH, so look where package managers put commands.
func findCommand(_ name: String) -> String? {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let dirs = ["/opt/homebrew/bin", "/usr/local/bin", "/opt/local/bin", "\(home)/.local/bin", "\(home)/.nix-profile/bin",
                "/run/current-system/sw/bin", "/usr/bin", "/bin"]
    return dirs.map { "\($0)/\(name)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
}

// A client of a terminal multiplexer: the process that draws the panes in a window of a terminal app.
struct Client {
    var tty: String?
    var pid: Int32?
}

// A terminal multiplexer.
// `holds` says whether a process above the session is the server that holds it, given the environment of the session.
// A variable alone does not say so: a server passes the variables of the place where it started on to all that it runs.
// `select` selects the session's pane, given that server. It returns nil when it fails, and otherwise the clients
// that show the pane, as far as it can tell. Several clients can show one pane, each in a window of its own.
struct Multiplexer {
    let name: String
    let holds: (_ env: [String: String], _ pid: Int32, _ name: String) -> Bool
    let select: (_ env: [String: String], _ server: Int32) -> [Client]?
}

// The Unix sockets of a process: the kernel's addresses of its own sockets, and of the sockets that they are connected to.
func unixSockets(_ pid: pid_t) -> (own: Set<UInt64>, peers: Set<UInt64>) {
    var own: Set<UInt64> = []
    var peers: Set<UInt64> = []
    let size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
    guard size > 0 else { return (own, peers) }
    let stride = MemoryLayout<proc_fdinfo>.stride
    var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(size) / stride + 16)
    let got = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * stride))
    for fd in fds.prefix(max(0, Int(got) / stride)) where fd.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
        var info = socket_fdinfo()
        let length = Int32(MemoryLayout<socket_fdinfo>.size)
        guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &info, length) == length,
              info.psi.soi_kind == Int32(SOCKINFO_UN) else { continue }
        own.insert(info.psi.soi_pcb)
        let peer = info.psi.soi_proto.pri_un.unsi_conn_pcb
        if peer != 0 { peers.insert(peer) }
    }
    return (own, peers)
}

// The clients of a server, for a multiplexer that does not list them: the processes that run the same program as the
// server and have a terminal device. Several servers of one program can run at once, each with clients of its own.
// So only the processes with a socket that is connected to a socket of this server count, when there are any.
func clients(ofProgramOf server: Int32) -> [Client] {
    guard let path = processPath(server) else { return [] }
    var pids = [pid_t](repeating: 0, count: 8192)
    let n = Int(proc_listallpids(&pids, Int32(MemoryLayout<pid_t>.size * pids.count)))
    let sockets = unixSockets(server).own
    var all: [Client] = []
    var connected: [Client] = []
    for p in pids.prefix(max(0, n)).sorted() where p != server {
        guard let tty = procInfo(p)?.tty, processPath(p) == path else { continue }
        let client = Client(tty: "/dev/\(tty)", pid: p)
        all.append(client)
        if !unixSockets(p).peers.isDisjoint(with: sockets) { connected.append(client) }
    }
    return connected.isEmpty ? all : connected
}

// TMUX is "socket,server pid,session".
func tmuxServer(_ env: [String: String]) -> (socket: String, pid: Int32)? {
    let parts: [String] = (env["TMUX"] ?? "").split(separator: ",").map(String.init)
    guard parts.count > 1, let pid = Int32(parts[1]) else { return nil }
    return (parts[0], pid)
}

func selectTmuxPane(_ env: [String: String], _: Int32) -> [Client]? {
    // The server's own program speaks the server's version of the protocol.
    guard let server = tmuxServer(env), let pane = env["TMUX_PANE"],
          let tmux = processPath(server.pid) ?? findCommand("tmux") else { return nil }
    func run(_ args: [String]) -> (status: Int32, out: String) { runCommand(tmux, ["-S", server.socket] + args) }
    guard run(["select-window", "-t", pane]).status == 0, run(["select-pane", "-t", pane]).status == 0 else { return nil }
    let session: String = run(["display-message", "-p", "-t", pane, "#{session_id}"]).out
    var attached: [Client] = []
    var others: [Client] = []
    for line in run(["list-clients", "-F", "#{client_pid} #{session_id} #{client_tty}"]).out.split(separator: "\n") {
        let f: [String] = line.split(separator: " ", maxSplits: 2).map(String.init)
        guard f.count == 3 else { continue }
        let client = Client(tty: f[2], pid: Int32(f[0]))
        if f[1] == session { attached.append(client) } else { others.append(client) }
    }
    if !attached.isEmpty { return attached }
    // No client shows the session of the pane, so bring one to it.
    guard let client = others.first, let tty = client.tty else { return [] }
    return run(["switch-client", "-c", tty, "-t", pane]).status == 0 ? [client] : []
}

func selectHerdrPane(_ env: [String: String], _ server: Int32) -> [Client]? {
    guard let pane = env["HERDR_PANE_ID"] else { return nil }
    guard let bin = env["HERDR_BIN_PATH"].flatMap({ FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil }) ?? findCommand("herdr") else { return nil }
    let socket: [String: String] = env["HERDR_SOCKET_PATH"].map { ["HERDR_SOCKET_PATH": $0] } ?? [:]
    func run(_ args: [String]) -> (status: Int32, out: String) { runCommand(bin, args, env: socket) }
    // herdr focuses a pane by its name only when it knows the agent in it. A pane that runs something else, such as
    // tmux with the session inside, has no such command, so bring its tab into view.
    if run(["agent", "focus", pane]).status != 0 {
        guard let json = try? JSONSerialization.jsonObject(with: Data(run(["pane", "get", pane]).out.utf8)) as? [String: Any],
              let found = (json["result"] as? [String: Any])?["pane"] as? [String: Any],
              let tab = found["tab_id"] as? String,
              run(["tab", "focus", tab]).status == 0 else { return nil }
    }
    return clients(ofProgramOf: server)
}

let multiplexers: [Multiplexer] = [
    Multiplexer(name: "tmux", holds: { env, pid, _ in env["TMUX_PANE"] != nil && tmuxServer(env)?.pid == pid }, select: selectTmuxPane),
    Multiplexer(name: "herdr", holds: { env, _, name in env["HERDR_PANE_ID"] != nil && name == "herdr" }, select: selectHerdrPane),
]

// AppleScript for the terminal apps that can select a tab by the terminal device that runs in it.
// The script gets the devices as its arguments, and returns "ok" when it has selected a tab. Several windows can show
// one session, as with two clients of a multiplexer. Then the script takes the window in front, so that a user who
// already looks at the session stays where they are.
// macOS asks the user once whether nyaawn may control the terminal app.
let tabScripts: [String: String] = [
    // iTerm2 does not list its windows from front to back, so the script tries the current window first.
    // It selects the window last. `w`, `t`, and `s` name a window by its place in the list of windows, and selecting
    // a window changes that place: with the window first, the other two acted on another window. The tab comes
    // before the pane, because selecting a tab shows the pane that was selected in it before.
    "com.googlecode.iterm2": """
    on run argv
        tell application id "com.googlecode.iterm2"
            try
                if my pick(current window, argv) then return "ok"
            end try
            repeat with w in windows
                if my pick(w, argv) then return "ok"
            end repeat
        end tell
        return "no tab"
    end run

    on pick(w, devices)
        tell application id "com.googlecode.iterm2"
            repeat with t in tabs of w
                repeat with s in sessions of t
                    if devices contains (tty of s) then
                        tell t to select
                        tell s to select
                        tell w to select
                        return true
                    end if
                end repeat
            end repeat
        end tell
        return false
    end pick
    """,
    // Terminal lists its windows from front to back.
    "com.apple.Terminal": """
    on run argv
        tell application id "com.apple.Terminal"
            repeat with w in windows
                repeat with t in tabs of w
                    if argv contains (tty of t) then
                        set selected tab of w to t
                        set index of w to 1
                        return "ok"
                    end if
                end repeat
            end repeat
        end tell
        return "no tab"
    end run
    """,
]

// The app with windows that a process is, if it is one. Helper processes of an app do not count.
func windowedApp(_ pid: Int32) -> (id: String, url: URL)? {
    guard let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular,
          let id = app.bundleIdentifier, let url = app.bundleURL else { return nil }
    return (id, url)
}

// Goes to the terminal of a session, whose Claude Code process is pid.
// Calls done on the main queue with a line for each step, and whether any step worked.
func focusSession(pid: Int32?, done: @escaping (Bool, [String]) -> Void = { _, _ in }) {
    DispatchQueue.global(qos: .userInitiated).async {
        var log: [String] = []
        var worked = false
        var ttys: [String] = []
        var host: (id: String, url: URL)?
        // The process that the walk is at, and the environment of the process where this stretch of the walk began.
        var p = pid ?? 0
        var env = processEnvironment(p)
        if env.isEmpty { log.append("session: cannot read the environment of its process") }
        for _ in 0..<48 {
            guard p > 1, let info = procInfo(p) else { break }
            if let tty = info.tty, !ttys.contains("/dev/\(tty)") { ttys.append("/dev/\(tty)") }
            if let app = DispatchQueue.main.sync(execute: { windowedApp(p) }) { host = app; break }
            if let m = multiplexers.first(where: { $0.holds(env, p, info.name) }) {
                if let clients = m.select(env, p) {
                    worked = true
                    log.append("\(m.name): selected the pane")
                    ttys += clients.compactMap(\.tty).filter { !ttys.contains($0) }
                    if let client = clients.compactMap(\.pid).first {
                        // The pane is drawn where the client runs, so go on from there.
                        p = client
                        env = processEnvironment(p)
                        continue
                    }
                } else {
                    log.append("\(m.name): could not select the pane")
                }
                // The multiplexer names no client, so go on from its server.
                env = processEnvironment(p)
            }
            p = info.ppid
        }
        // A server can run apart from any app. Then its environment names the app that started it, which is the best guess.
        if host == nil, let id = env["__CFBundleIdentifier"],
           let url = DispatchQueue.main.sync(execute: { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }) {
            host = (id, url)
        }
        guard let host else {
            log.append("app: cannot tell which app hosts the session")
            DispatchQueue.main.async { done(worked, log) }
            return
        }
        // Opening an app that is already running activates it, also from an app that is not active itself.
        let activated = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: host.url, configuration: config) { running, error in
                if running != nil { worked = true }
                log.append(running != nil ? "app: activated \(host.id)" : "app: could not activate \(host.id): \(error?.localizedDescription ?? "")")
                activated.signal()
            }
        }
        _ = activated.wait(timeout: .now() + 5)
        if let script = tabScripts[host.id] {
            if ttys.isEmpty {
                log.append("tab: the session's process has no terminal device")
            } else {
                let r = runCommand("/usr/bin/osascript", ["-e", script] + ttys)
                log.append("tab: \(r.status == 0 ? r.out : "osascript failed: \(r.out)") (\(ttys.joined(separator: ", ")))")
            }
        }
        DispatchQueue.main.async { done(worked, log) }
    }
}

// Keeps what the last click did, for when a click goes nowhere.
func writeFocusLog(_ session: String, _ lines: [String]) {
    let text = (["session \(session)"] + lines).joined(separator: "\n") + "\n"
    try? text.write(to: Paths.base.appendingPathComponent("focus.log"), atomically: true, encoding: .utf8)
}

// `nyaawn focus <session_id>`: the same as a click on the cat of that session.
// The running app does it, so that macOS sees the same program as for a click.
// Without the app, or with `here`, this process does it and prints each step.
func runFocus(_ sessionID: String, here: Bool) -> Never {
    let records = loadSessions(cleanup: false)
    guard let r = records.first(where: { $0.session_id == sessionID }) ?? records.first(where: { $0.session_id.hasPrefix(sessionID) }) else {
        fail("nyaawn: no session \(sessionID)")
    }
    if !here, runningApp() != nil {
        DistributedNotificationCenter.default().postNotificationName(focusNotification, object: r.session_id, userInfo: nil, deliverImmediately: true)
        print("asked the app to go to \(r.session_id); see \(Paths.base.appendingPathComponent("focus.log").path)")
        exit(0)
    }
    focusSession(pid: r.pid) { ok, log in
        print(log.joined(separator: "\n"))
        exit(ok ? 0 : 1)
    }
    RunLoop.main.run(until: Date().addingTimeInterval(130))
    fail("nyaawn: timed out")
}
