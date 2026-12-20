// Adds the hooks to the settings file of Claude Code, and removes them, without touching anything else in the file.
//
// People keep this file under version control, so a change must be as small as a careful hand would make it.
// Reading the file into a dictionary and writing it back would reorder its keys and reformat it. So this works on
// the text: it finds where each value begins and ends, and inserts or deletes text at those places only.
// Removing what was added gives back the file as it was, byte for byte.
import Foundation

let hookEvents = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
                  "PermissionRequest", "PermissionDenied", "Elicitation", "Notification", "Stop", "StopFailure", "Interrupt"]

// The command of a hook for an executable. It does nothing when the executable is gone, as after a user has deleted
// the installed copy by hand: without the test, Claude Code shows "hook failed" on every event of every session.
// `exec` puts the hook in the place of the shell, so the test costs no process.
func hookCommand(for exe: String) -> String {
    let quoted = "'" + exe.replacingOccurrences(of: "'", with: "'\\''") + "'"
    return "[ ! -x \(quoted) ] || exec \(quoted) hook"
}

// The command of a hook: the installed copy if there is one, and otherwise this executable.
func hookCommand() -> String {
    let installed = Installed.binary.path
    return hookCommand(for: FileManager.default.isExecutableFile(atPath: installed) ? installed : (Bundle.main.executablePath ?? CommandLine.arguments[0]))
}

// Whether a hook's command runs `nyaawn hook`, from whatever place: the last thing that it runs is a program named
// nyaawn with the one argument hook. That holds for the command above, and for the plain form of older versions.
func isNyaawnHook(_ command: String) -> Bool {
    let c = command.trimmingCharacters(in: .whitespaces)
    guard c.hasSuffix(" hook") else { return false }
    let exe = c.dropLast(5).trimmingCharacters(in: CharacterSet(charactersIn: "'\" "))
    return URL(fileURLWithPath: exe).lastPathComponent == "nyaawn"
}

enum SettingsError: Error, CustomStringConvertible {
    case notJSON(Int)
    case shape(String)
    var description: String {
        switch self {
        case .notJSON(let at): return "it is not plain JSON (at byte \(at))"
        case .shape(let what): return what
        }
    }
}

// A JSON value and the place of its text: from `start` up to, but not including, `end`.
struct JSONValue {
    enum Kind { case object([Member]), array([JSONValue]), string, other }
    struct Member {
        let key: String
        let start: Int
        let value: JSONValue
        var end: Int { value.end }
    }
    let start: Int
    let end: Int
    let kind: Kind

    var members: [Member]? { if case .object(let m) = kind { return m } else { return nil } }
    var elements: [JSONValue]? { if case .array(let e) = kind { return e } else { return nil } }
    subscript(key: String) -> JSONValue? { members?.first { $0.key == key }?.value }
}

struct JSONReader {
    let bytes: [UInt8]
    var i = 0

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    static func read(_ bytes: [UInt8]) throws -> JSONValue {
        var r = JSONReader(bytes)
        let v = try r.value()
        r.skipSpace()
        guard r.i == bytes.count else { throw SettingsError.notJSON(r.i) }
        return v
    }

    mutating func skipSpace() {
        let space: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
        while i < bytes.count, space.contains(bytes[i]) { i += 1 }
    }

    mutating func expect(_ c: Character) throws {
        guard i < bytes.count, bytes[i] == c.asciiValue else { throw SettingsError.notJSON(i) }
        i += 1
    }

    func string(_ v: JSONValue) throws -> String {
        guard let s = try? JSONSerialization.jsonObject(with: Data(bytes[v.start..<v.end]), options: .fragmentsAllowed) as? String else {
            throw SettingsError.notJSON(v.start)
        }
        return s
    }

    mutating func value() throws -> JSONValue {
        skipSpace()
        guard i < bytes.count else { throw SettingsError.notJSON(i) }
        let start = i
        switch bytes[i] {
        case UInt8(ascii: "{"):
            i += 1
            var members: [JSONValue.Member] = []
            skipSpace()
            if i < bytes.count, bytes[i] == UInt8(ascii: "}") { i += 1; return JSONValue(start: start, end: i, kind: .object([])) }
            while true {
                skipSpace()
                let keyStart = i
                let key = try value()
                guard case .string = key.kind else { throw SettingsError.notJSON(keyStart) }
                skipSpace()
                try expect(":")
                let v = try value()
                members.append(JSONValue.Member(key: try string(key), start: keyStart, value: v))
                skipSpace()
                if i < bytes.count, bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                try expect("}")
                return JSONValue(start: start, end: i, kind: .object(members))
            }
        case UInt8(ascii: "["):
            i += 1
            var elements: [JSONValue] = []
            skipSpace()
            if i < bytes.count, bytes[i] == UInt8(ascii: "]") { i += 1; return JSONValue(start: start, end: i, kind: .array([])) }
            while true {
                elements.append(try value())
                skipSpace()
                if i < bytes.count, bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                try expect("]")
                return JSONValue(start: start, end: i, kind: .array(elements))
            }
        case UInt8(ascii: "\""):
            i += 1
            while i < bytes.count, bytes[i] != UInt8(ascii: "\"") { i += bytes[i] == UInt8(ascii: "\\") ? 2 : 1 }
            try expect("\"")
            return JSONValue(start: start, end: i, kind: .string)
        default:
            // A number, true, false, or null.
            let ends: [UInt8] = Array("{}[],:\" \t\r\n".utf8)
            while i < bytes.count, !ends.contains(bytes[i]) { i += 1 }
            let word = String(decoding: bytes[start..<i], as: UTF8.self)
            guard ["true", "false", "null"].contains(word) || Double(word) != nil else { throw SettingsError.notJSON(start) }
            return JSONValue(start: start, end: i, kind: .other)
        }
    }
}

struct TextEdit {
    let range: Range<Int>
    let text: String
}

func apply(_ edits: [TextEdit], to bytes: [UInt8]) -> [UInt8] {
    var out = bytes
    for e in edits.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
        out.replaceSubrange(e.range, with: Array(e.text.utf8))
    }
    return out
}

// The ranges to delete so that some items of an object or an array go away, together with their commas.
func deletions(in container: JSONValue, items: [(start: Int, end: Int)], drop: [Bool]) -> [Range<Int>] {
    guard drop.contains(true) else { return [] }
    // Nothing stays: empty the brackets.
    guard let firstKept = drop.firstIndex(of: false) else { return [(container.start + 1)..<(container.end - 1)] }
    var out: [Range<Int>] = []
    for (i, gone) in drop.enumerated() where gone {
        // Before the first item that stays, an item goes with the comma after it. Later, with the comma before it.
        if i < firstKept {
            out.append(items[i].start..<items[i + 1].start)
        } else {
            out.append(items[i - 1].end..<items[i].end)
        }
    }
    return out
}

// The text of the file without the hooks of nyaawn. A group, an event, or the "hooks" object that held nothing else goes too.
func removingNyaawnHooks(_ bytes: [UInt8]) throws -> [UInt8] {
    let reader = JSONReader(bytes)
    let root = try JSONReader.read(bytes)
    guard let rootMembers = root.members else { throw SettingsError.shape("its top level is not an object") }
    guard let hooks = root["hooks"], let events = hooks.members else { return bytes }
    var ranges: [Range<Int>] = []
    var dropEvent = [Bool](repeating: false, count: events.count)
    for (e, event) in events.enumerated() {
        guard let groups = event.value.elements else { continue }
        var dropGroup = [Bool](repeating: false, count: groups.count)
        var inner: [Range<Int>] = []
        for (g, group) in groups.enumerated() {
            guard let list = group["hooks"], let entries = list.elements else { continue }
            let ours = try entries.map { entry -> Bool in
                guard let command = entry["command"], case .string = command.kind else { return false }
                return isNyaawnHook(try reader.string(command))
            }
            if !ours.isEmpty, !ours.contains(false) {
                dropGroup[g] = true
            } else {
                inner += deletions(in: list, items: entries.map { ($0.start, $0.end) }, drop: ours)
            }
        }
        if !dropGroup.isEmpty, !dropGroup.contains(false) {
            dropEvent[e] = true
        } else {
            ranges += inner + deletions(in: event.value, items: groups.map { ($0.start, $0.end) }, drop: dropGroup)
        }
    }
    if !dropEvent.isEmpty, !dropEvent.contains(false) {
        ranges += deletions(in: root, items: rootMembers.map { ($0.start, $0.end) }, drop: rootMembers.map { $0.key == "hooks" })
    } else {
        ranges += deletions(in: hooks, items: events.map { ($0.start, $0.end) }, drop: dropEvent)
    }
    return apply(ranges.map { TextEdit(range: $0, text: "") }, to: bytes)
}

// The text of the file with the hooks of nyaawn for some events, each as a group of its own at the end of its event.
// The text must hold none of them yet for those events.
func addingNyaawnHooks(_ original: [UInt8], command: String, events wanted: [String] = hookEvents) throws -> [UInt8] {
    var bytes = original
    let space: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
    if bytes.allSatisfy({ space.contains($0) }) { bytes = Array("{}\n".utf8) }
    let root = try JSONReader.read(bytes)
    guard let rootMembers = root.members else { throw SettingsError.shape("its top level is not an object") }
    let text = String(decoding: bytes, as: UTF8.self)
    let nl = text.contains("\r\n") ? "\r\n" : "\n"
    // The indentation of the file: what stands before its first key.
    var unit = "  "
    if let first = rootMembers.first {
        var j = first.start
        while j > 0, bytes[j - 1] == 0x20 || bytes[j - 1] == 0x09 { j -= 1 }
        if j > 0, bytes[j - 1] == 0x0A, j < first.start { unit = String(decoding: bytes[j..<first.start], as: UTF8.self) }
    }
    func ind(_ depth: Int) -> String { String(repeating: unit, count: depth) }
    let quoted = String(decoding: try JSONSerialization.data(withJSONObject: command, options: [.fragmentsAllowed, .withoutEscapingSlashes]), as: UTF8.self)
    // One group, whose first line the caller indents to `depth`.
    func group(_ depth: Int) -> String {
        let a: String = ind(depth + 1), b: String = ind(depth + 2), c: String = ind(depth + 3)
        var lines: [String] = ["{"]
        lines.append("\(a)\"hooks\": [")
        lines.append("\(b){")
        lines.append("\(c)\"type\": \"command\",")
        lines.append("\(c)\"command\": \(quoted),")
        lines.append("\(c)\"async\": true,")
        lines.append("\(c)\"timeout\": 10")
        lines.append("\(b)}")
        lines.append("\(a)]")
        lines.append("\(ind(depth))}")
        return lines.joined(separator: nl)
    }
    func eventMember(_ event: String) -> String {
        let open: String = "\"\(event)\": ["
        return "\(open)\(nl)\(ind(3))\(group(3))\(nl)\(ind(2))]"
    }
    // Puts items at the end of an object or an array whose own items are at `depth`.
    func append(_ items: [String], to container: JSONValue, lastEnd: Int?, depth: Int) -> TextEdit {
        let between: String = ",\(nl)\(ind(depth))"
        let body: String = items.joined(separator: between)
        if let lastEnd { return TextEdit(range: lastEnd..<lastEnd, text: "\(between)\(body)") }
        let inside: Range<Int> = (container.start + 1)..<(container.end - 1)
        return TextEdit(range: inside, text: "\(nl)\(ind(depth))\(body)\(nl)\(ind(depth - 1))")
    }
    var edits: [TextEdit] = []
    if let hooks = root["hooks"] {
        guard let events = hooks.members else { throw SettingsError.shape("its \"hooks\" is not an object") }
        var missing: [String] = []
        for event in wanted {
            guard let value = events.first(where: { $0.key == event })?.value else { missing.append(eventMember(event)); continue }
            guard let groups = value.elements else { throw SettingsError.shape("its hooks for \(event) are not a list") }
            edits.append(append([group(3)], to: value, lastEnd: groups.last?.end, depth: 3))
        }
        if !missing.isEmpty { edits.append(append(missing, to: hooks, lastEnd: events.last?.end, depth: 2)) }
    } else {
        let all: String = wanted.map(eventMember).joined(separator: ",\(nl)\(ind(2))")
        let member: String = "\"hooks\": {\(nl)\(ind(2))\(all)\(nl)\(ind(1))}"
        edits.append(append([member], to: root, lastEnd: rootMembers.last?.end, depth: 1))
    }
    return apply(edits, to: bytes)
}

// The commands of the nyaawn hooks in the file, by event.
func nyaawnHooks(in bytes: [UInt8]) throws -> [String: [String]] {
    guard let root = try JSONSerialization.jsonObject(with: Data(bytes)) as? [String: Any] else { return [:] }
    var out: [String: [String]] = [:]
    for (event, groups) in (root["hooks"] as? [String: Any]) ?? [:] {
        for group in (groups as? [[String: Any]]) ?? [] {
            for entry in (group["hooks"] as? [[String: Any]]) ?? [] {
                if let c = entry["command"] as? String, isNyaawnHook(c) { out[event, default: []].append(c) }
            }
        }
    }
    return out
}

enum HooksState { case none, current, other }

// The text of the file with this command in every hook of nyaawn that has another one: a hook of an older version,
// or of a copy in another place. Only the text of the command changes, so the hooks keep their place and their form.
func replacingNyaawnCommands(_ bytes: [UInt8], command: String) throws -> (bytes: [UInt8], count: Int) {
    let reader = JSONReader(bytes)
    let root = try JSONReader.read(bytes)
    let quoted = String(decoding: try JSONSerialization.data(withJSONObject: command, options: [.fragmentsAllowed, .withoutEscapingSlashes]), as: UTF8.self)
    var edits: [TextEdit] = []
    for event in root["hooks"]?.members ?? [] {
        for group in event.value.elements ?? [] {
            for entry in group["hooks"]?.elements ?? [] {
                guard let value = entry["command"], case .string = value.kind else { continue }
                let old = try reader.string(value)
                if isNyaawnHook(old), old != command { edits.append(TextEdit(range: value.start..<value.end, text: quoted)) }
            }
        }
    }
    return (apply(edits, to: bytes), edits.count)
}

// The text of the file with the hooks of nyaawn as this version wants them, changing as little as it can:
// hooks that are there get the command, and events without a hook get one. Only a file whose hooks of nyaawn are
// not one for an event of today, such as two for one event, has them all taken out and put in again.
// Returns how many commands changed, and the events that got a hook.
func settingNyaawnHooks(_ original: [UInt8], command: String) throws -> (bytes: [UInt8], changed: Int, added: [String]) {
    let space: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
    let start = original.allSatisfy({ space.contains($0) }) ? Array("{}\n".utf8) : original
    let (bytes, changed) = try replacingNyaawnCommands(start, command: command)
    let found = try nyaawnHooks(in: bytes)
    guard found.allSatisfy({ hookEvents.contains($0.key) && $0.value.count == 1 }) else {
        return (try addingNyaawnHooks(try removingNyaawnHooks(bytes), command: command), 0, hookEvents)
    }
    let missing = hookEvents.filter { found[$0] == nil }
    return (missing.isEmpty ? bytes : try addingNyaawnHooks(bytes, command: command, events: missing), changed, missing)
}

// The settings file of Claude Code for this user.
func defaultSettingsPath() -> String {
    let dir = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"].flatMap { $0.isEmpty ? nil : $0 }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude").path
    return dir + "/settings.json"
}

func readSettings(_ path: String) -> [UInt8] {
    FileManager.default.contents(atPath: path).map { [UInt8]($0) } ?? []
}

// Whether the file has the hooks, and whether they are the ones that `add` would write now.
func hooksState(_ path: String) -> HooksState {
    guard let found = try? nyaawnHooks(in: readSettings(path)), !found.isEmpty else { return .none }
    let command = hookCommand()
    let current = found.keys.sorted() == hookEvents.sorted() && found.values.allSatisfy { $0 == [command] }
    return current ? .current : .other
}

// Changes the settings file: adds the hooks, or removes them. Returns what it did, for the user.
func editSettings(_ path: String, add: Bool) throws -> String {
    let fm = FileManager.default
    // The file can be a link into a repository of settings. Write the file itself, and leave the link.
    let target = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    let before = readSettings(target.path)
    if add, hooksState(target.path) == .current { return "The hooks are already in \(path)." }
    if before.isEmpty, !add { return "There is no \(path), so there are no hooks to remove." }
    var after: [UInt8]
    var did = "Removed the hooks of nyaawn from \(path)"
    if add {
        let set = try settingNyaawnHooks(before, command: hookCommand())
        after = set.bytes
        var parts: [String] = []
        if set.changed > 0 { parts.append("Changed the command of \(set.changed) hooks in \(path)") }
        if set.added.count == hookEvents.count {
            parts.append("Added the hooks for \(hookEvents.count) events to \(path)")
        } else if !set.added.isEmpty {
            parts.append("Added the hooks for \(set.added.joined(separator: ", ")) to \(path)")
        }
        did = parts.joined(separator: "\n")
    } else {
        after = try removingNyaawnHooks(before)
    }
    if after == before { return "There are no hooks of nyaawn in \(path)." }
    // Check the result before writing it: it must be JSON, and hold the hooks, or none of them.
    let found = try nyaawnHooks(in: after)
    guard add ? found.keys.sorted() == hookEvents.sorted() : found.isEmpty else { throw SettingsError.shape("the change did not come out right") }
    var note = ""
    if !before.isEmpty {
        let backup = Paths.base.appendingPathComponent("settings.backup.json")
        try fm.createDirectory(at: Paths.base, withIntermediateDirectories: true)
        try Data(before).write(to: backup, options: .atomic)
        note = "\nThe file as it was before is in \(backup.path)"
    }
    let mode = (try? fm.attributesOfItem(atPath: target.path))?[.posixPermissions]
    try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(after).write(to: target, options: .atomic)
    if let mode { try? fm.setAttributes([.posixPermissions: mode], ofItemAtPath: target.path) }
    return did + note
}

// `nyaawn hooks`, `nyaawn hooks add [file]`, and `nyaawn hooks remove [file]`.
func runHooks(_ args: [String]) -> Never {
    guard let action = args.first else { printHooks(); exit(0) }
    guard action == "add" || action == "remove" else { fail("nyaawn: hooks takes add or remove") }
    let path = args.dropFirst().first ?? defaultSettingsPath()
    do {
        print(try editSettings(path, add: action == "add"))
        exit(0)
    } catch {
        fail("nyaawn: did not change \(path): \(error)\nTo change it by hand, see the output of `nyaawn hooks`.")
    }
}

// Asks a yes-or-no question on a terminal. Without a terminal, the answer is no.
func confirm(_ question: String) -> Bool {
    guard isatty(STDIN_FILENO) != 0 else { return false }
    print(question + " [Y/n] ", terminator: "")
    let answer = (readLine() ?? "n").trimmingCharacters(in: .whitespaces).lowercased()
    return answer.isEmpty || answer == "y" || answer == "yes"
}
