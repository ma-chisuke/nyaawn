// Installs a copy of this program that starts at login, so that the cats do not depend on a build directory or a terminal.
import Darwin
import Foundation

enum Installed {
    static let label = "io.github.ma-chisuke.nyaawn"
    // The copy that the login item and the hooks run. A build never touches it; only `install` replaces it.
    static var binary: URL { Paths.base.appendingPathComponent("bin/nyaawn") }
    static var agent: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }
    static var lock: URL { Paths.base.appendingPathComponent("app.lock") }
}

@discardableResult
func launchctl(_ args: [String]) -> Int32 {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return -1 }
    p.waitUntilExit()
    return p.terminationStatus
}

// Who holds the lock of the app: nobody, the app with the ID that it wrote into the lock file, or an app that wrote
// no ID there. That is an app of the first version, or one that has only just started.
enum AppLock: Equatable { case free, app(Int32), unknown }

func appLock(at path: String = Installed.lock.path) -> AppLock {
    let fd = open(path, O_RDWR)
    guard fd >= 0 else { return .free }
    defer { close(fd) }
    if flock(fd, LOCK_EX | LOCK_NB) == 0 { flock(fd, LOCK_UN); return .free }
    var buf = [UInt8](repeating: 0, count: 32)
    let n = pread(fd, &buf, 31, 0)
    guard n > 0, let pid = Int32(String(decoding: buf[0..<n], as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
          pid > 0 else { return .unknown }
    return .app(pid)
}

// The ID of the app that is running, when it says which one it is.
func runningApp() -> Int32? {
    if case .app(let pid) = appLock() { return pid }
    return nil
}

// Stops the login item, and any other app that is running, and waits until the lock is free.
// false means that an app still holds the lock: the next one would exit at once.
func stopApp() -> Bool {
    launchctl(["bootout", "gui/\(getuid())/\(Installed.label)"])
    for _ in 0..<30 {
        switch appLock() {
        case .free: return true
        case .app(let pid): kill(pid, SIGTERM)
        case .unknown: break
        }
        usleep(100_000)
    }
    return appLock() == .free
}

let stillRunning = "Another nyaawn is running, and it did not stop. Stop it yourself: press Ctrl-C in its terminal, or run `pkill -x nyaawn`."

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

// The launch agent that starts the app at login.
func launchAgent(program: String) -> [String: Any] {
    [
        "Label": Installed.label,
        "ProgramArguments": [program],
        "RunAtLoad": true,
        // Start again after a crash, but not after the app exits by itself.
        "KeepAlive": ["SuccessfulExit": false],
        "ProcessType": "Interactive",
        "LimitLoadToSessionType": "Aqua",
    ]
}

// Whether the file at `url` holds this launch agent, whatever its formatting.
func isLaunchAgent(at url: URL, _ plist: [String: Any]) -> Bool {
    guard let data = try? Data(contentsOf: url),
          let found = try? PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary else { return false }
    return found.isEqual(to: plist)
}

// `hooks` says whether to add the hooks to the settings file of Claude Code. nil means: ask, if there is a terminal.
func runInstall(hooks: Bool?) -> Never {
    let fm = FileManager.default
    guard let exe = Bundle.main.executableURL?.resolvingSymlinksInPath() else { fail("nyaawn: cannot find its own executable") }
    // The new app exits at once while another one holds the lock, and launchd does not start it again after that.
    guard stopApp() else { fail("nyaawn: \(stillRunning) Then run `nyaawn install` again.") }
    let dest = Installed.binary
    do {
        try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        if exe.path != dest.resolvingSymlinksInPath().path {
            // Copy next to the destination, then rename. A hook that runs at this moment gets the old file or the new one, whole.
            let tmp = dest.deletingLastPathComponent().appendingPathComponent(".nyaawn.\(getpid()).tmp")
            try? fm.removeItem(at: tmp)
            try fm.copyItem(at: exe, to: tmp)
            guard rename(tmp.path, dest.path) == 0 else { try? fm.removeItem(at: tmp); fail("nyaawn: cannot write \(dest.path)") }
        }
        // macOS reads a launch agent again when its file is written, and when the executable is another one by then,
        // it shows "Background Items Added" once more. So an upgrade leaves a file alone that already says the same.
        let plist = launchAgent(program: dest.path)
        if !isLaunchAgent(at: Installed.agent, plist) {
            try fm.createDirectory(at: Installed.agent.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: Installed.agent, options: .atomic)
        }
    } catch {
        fail("nyaawn: \(error.localizedDescription)")
    }
    // launchd can refuse a service that it has not finished stopping, so try a few times.
    var status: Int32 = -1
    for _ in 0..<10 {
        status = launchctl(["bootstrap", "gui/\(getuid())", Installed.agent.path])
        if status == 0 { break }
        usleep(300_000)
    }
    guard status == 0 else { fail("nyaawn: launchctl could not start \(Installed.agent.path) (status \(status))") }
    print("""
    Installed \(dest.path)
    The app is running, and it starts at each login.
    The app and the hooks run this copy. Run `nyaawn install` again after an upgrade or a build, to replace it.

    """)
    // Claude Code tells the app about its sessions through hooks in its settings file.
    let settings = defaultSettingsPath()
    let state = hooksState(settings)
    switch state {
    case .current:
        print("Claude Code is connected: the hooks are in \(settings).")
    case .none, .other:
        let ask = state == .none ? "Connect Claude Code now, by adding the hooks to \(settings)?"
                                 : "The hooks in \(settings) are of another version or copy of nyaawn. Update them?"
        if hooks ?? confirm(ask) {
            do { print(try editSettings(settings, add: true)) } catch {
                print("Did not change \(settings): \(error)\nTo change it by hand, see the output of `nyaawn hooks`.")
            }
        } else {
            print("\(state == .none ? "To connect Claude Code" : "To update the hooks in \(settings)"), run:\n  '\(dest.path)' hooks add")
        }
    }
    exit(0)
}

func runUninstall(hooks: Bool?) -> Never {
    let fm = FileManager.default
    // The hooks first: once the copy is gone, each of them would fail on every event of every session.
    let settings = defaultSettingsPath()
    var left = false
    if hooksState(settings) != .none {
        if hooks ?? confirm("Remove the hooks of nyaawn from \(settings)?") {
            do { print(try editSettings(settings, add: false)) } catch {
                print("Did not change \(settings): \(error)")
                left = true
            }
        } else {
            left = true
        }
    }
    let stopped = stopApp()
    try? fm.removeItem(at: Installed.agent)
    try? fm.removeItem(at: Installed.binary)
    try? fm.removeItem(at: Installed.binary.deletingLastPathComponent())
    print("Removed the login item and \(Installed.binary.path)")
    if !stopped { print(stillRunning) }
    if left { print("The hooks in \(settings) are still there. Remove the ones that run `nyaawn hook`.") }
    exit(0)
}
