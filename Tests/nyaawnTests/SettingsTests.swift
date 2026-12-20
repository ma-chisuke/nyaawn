// `hooks add` and `hooks remove` change a settings file as text: nothing but the hooks of nyaawn may change,
// and removing them must give back the file byte for byte.
import Foundation
import Testing
@testable import nyaawn

// The command that this version writes.
let command = hookCommand(for: "/Applications/Some Folder/nyaawn")
let other = #"{"hooks": [{"type": "command", "command": "afplay done.aiff"}]}"#

func bytes(_ s: String) -> [UInt8] { Array(s.utf8) }
func text(_ b: [UInt8]) -> String { String(decoding: b, as: UTF8.self) }

// Settings files in the shapes that people keep them in.
let files: [String] = [
    "{}\n",
    "{\n  \"model\": \"opus\"\n}\n",
    "{\n\t\"model\": \"opus\",\n\t\"env\": {\n\t\t\"A\": \"1\"\n\t}\n}\n",
    "{\n    \"model\": \"opus\",\n    \"hooks\": {\n        \"Notification\": [\n            \(other)\n        ]\n    }\n}\n",
    "{\n  \"hooks\": {\n    \"Stop\": [\n      \(other)\n    ],\n    \"PreCompact\": [\n      \(other)\n    ]\n  },\n  \"model\": \"opus\"\n}\n",
    "{\"model\": \"opus\", \"hooks\": {\"Stop\": [\(other)]}}",
    "{\r\n  \"model\": \"opus\",\r\n  \"hooks\": {\r\n    \"Stop\": [\r\n      \(other)\r\n    ]\r\n  }\r\n}\r\n",
    "{\n  \"名前\": \"ねこ \\\" \\\\ {[,]}\",\n  \"hooks\": {\n    \"Stop\": [\n      \(other)\n    ]\n  }\n}",
]

@Test(arguments: files)
func addingThenRemovingGivesBackTheFile(file: String) throws {
    let added = try addingNyaawnHooks(bytes(file), command: command)
    let found = try nyaawnHooks(in: added)
    #expect(found.keys.sorted() == hookEvents.sorted())
    #expect(found.values.allSatisfy { $0 == [command] })
    #expect(text(try removingNyaawnHooks(added)) == file)
}

// A file on one line has no other lines to keep: the hooks go into the middle of that line.
@Test(arguments: files.filter { $0.components(separatedBy: "\n").count > 2 })
func addingKeepsEveryOtherLine(file: String) throws {
    // Every line of the file is still there, in the same order. A line can only have gained a comma at its end.
    let added = text(try addingNyaawnHooks(bytes(file), command: command))
    var rest = added.components(separatedBy: "\n")[...]
    for line in file.components(separatedBy: "\n") where line.contains("\"") {
        let core = line.trimmingCharacters(in: CharacterSet(charactersIn: ",\r"))
        guard let at = rest.firstIndex(where: { $0.contains(core) }) else {
            Issue.record("the line \(line) is gone, or out of order")
            return
        }
        rest = rest[(at + 1)...]
    }
}

@Test func theHooksGoAfterTheOnesThatAreThere() throws {
    let file = "{\n  \"hooks\": {\n    \"Stop\": [\n      \(other)\n    ]\n  }\n}\n"
    let added = text(try addingNyaawnHooks(bytes(file), command: command))
    let expected = """
    {
      "hooks": {
        "Stop": [
          \(other),
          {
            "hooks": [
              {
                "type": "command",
                "command": "\(command)",
                "async": true,
                "timeout": 10
              }
            ]
          }
        ],
        "SessionStart": [
    """
    #expect(added.hasPrefix(expected))
    #expect(added.hasSuffix("\n    ]\n  }\n}\n"))
}

@Test func theIndentationFollowsTheFile() throws {
    let added = text(try addingNyaawnHooks(bytes("{\n\t\"model\": \"opus\"\n}\n"), command: command))
    #expect(added.hasPrefix("{\n\t\"model\": \"opus\",\n\t\"hooks\": {\n\t\t\"SessionStart\": [\n\t\t\t{\n\t\t\t\t\"hooks\": [\n"))
    #expect(!added.contains("  "))
}

@Test func theHooksCoverEveryEventThatSetsAState() {
    // An event that the mapping knows but that has no hook never arrives.
    for event in hookEvents where event != "SessionEnd" {
        let known = nextState(event: event, input: [:], previous: nil) != nil || event == "Notification"
        #expect(known, "\(event) has a hook but no state")
    }
    for event in ["PermissionRequest", "Elicitation", "Stop", "StopFailure", "Interrupt", "UserPromptSubmit", "PreToolUse"] {
        #expect(hookEvents.contains(event))
    }
}

// A file with the hooks of an older nyaawn in the user's own formatting: fewer events, and the plain command.
let plain = "'/Applications/Some Folder/nyaawn' hook"
func olderFile(events: [String], command: String) -> String {
    let entry = "{\"async\": true, \"command\": \"\(command)\", \"timeout\": 10, \"type\": \"command\"}"
    let groups = events.map { "    \"\($0)\": [\n      {\"hooks\": [\(entry)]}\n    ]" }.joined(separator: ",\n")
    return "{\n  \"hooks\": {\n\(groups),\n    \"Stop\": [\n      \(other)\n    ]\n  },\n  \"model\": \"opus\"\n}\n"
}
let without = "{\n  \"hooks\": {\n    \"Stop\": [\n      \(other)\n    ]\n  },\n  \"model\": \"opus\"\n}\n"

// Every line of `file` that is not a hook of nyaawn is still in `text`, in the same order.
func keepsTheLines(of file: String, in text: String, changed: String? = nil) -> Bool {
    var rest = text.components(separatedBy: "\n")[...]
    for line in file.components(separatedBy: "\n") where line.contains("\"") {
        var core = line.trimmingCharacters(in: CharacterSet(charactersIn: ","))
        if let changed { core = core.replacingOccurrences(of: changed, with: command) }
        guard let at = rest.firstIndex(where: { $0.contains(core) }) else { return false }
        rest = rest[(at + 1)...]
    }
    return true
}

@Test func aNewerVersionAddsOnlyTheEventsThatAreMissing() throws {
    let file = olderFile(events: hookEvents.filter { $0 != "Elicitation" && $0 != "Stop" }, command: command)
    let set = try settingNyaawnHooks(bytes(file), command: command)
    #expect(set.changed == 0 && set.added == ["Elicitation", "Stop"])
    #expect(try nyaawnHooks(in: set.bytes).keys.sorted() == hookEvents.sorted())
    // The hooks that were there keep their place and their form.
    #expect(keepsTheLines(of: file, in: text(set.bytes)))
    #expect(text(try removingNyaawnHooks(set.bytes)) == without)
    // A second time changes nothing.
    let again = try settingNyaawnHooks(set.bytes, command: command)
    #expect(again.bytes == set.bytes && again.changed == 0 && again.added.isEmpty)
}

@Test func hooksWithAnOlderCommandGetTheCommandInPlace() throws {
    // The plain command of older versions, and the command of a copy in another place.
    for old in [plain, "'/old/place/nyaawn' hook", hookCommand(for: "/old/place/nyaawn")] {
        let events = hookEvents.filter { $0 != "Stop" }
        let file = olderFile(events: events, command: old.replacingOccurrences(of: "\"", with: "\\\""))
        let set = try settingNyaawnHooks(bytes(file), command: command)
        #expect(set.changed == events.count && set.added == ["Stop"])
        let found = try nyaawnHooks(in: set.bytes)
        #expect(found.keys.sorted() == hookEvents.sorted() && found.values.allSatisfy { $0 == [command] })
        // Only the text of the command changed in the lines that were there.
        #expect(keepsTheLines(of: file, in: text(set.bytes), changed: old))
        // The one group for `Stop` is all that is new: ten lines.
        #expect(text(set.bytes).components(separatedBy: "\n").count - file.components(separatedBy: "\n").count == 10)
        #expect(text(try removingNyaawnHooks(set.bytes)) == without)
    }
}

@Test func twoHooksForOneEventAreTakenOutAndPutInAgain() throws {
    let entry = "{\"type\": \"command\", \"command\": \"\(plain)\"}"
    let file = "{\n  \"hooks\": {\n    \"Stop\": [\n      {\"hooks\": [\(entry)]},\n      {\"hooks\": [\(entry)]}\n    ],\n    \"PreCompact\": [\n      {\"hooks\": [\(entry)]}\n    ]\n  }\n}\n"
    let set = try settingNyaawnHooks(bytes(file), command: command)
    let found = try nyaawnHooks(in: set.bytes)
    #expect(found.keys.sorted() == hookEvents.sorted() && found.values.allSatisfy { $0 == [command] })
    #expect(set.added == hookEvents)
}

@Test func anEmptyFileGetsAnObject() throws {
    let added = try addingNyaawnHooks([], command: command)
    #expect(try nyaawnHooks(in: added).count == hookEvents.count)
    #expect(text(try removingNyaawnHooks(added)) == "{}\n")
}

@Test func removingTakesOnlyOurHookOutOfASharedGroup() throws {
    let file = """
    {
      "hooks": {
        "Stop": [
          {
            "hooks": [
              {"type": "command", "command": "'/x/y/nyaawn' hook", "async": true},
              {"type": "command", "command": "afplay ok.aiff"}
            ]
          }
        ],
        "Notification": [
          {"hooks": [{"type": "command", "command": "~/bin/nyaawn hook"}]}
        ]
      },
      "model": "opus"
    }

    """
    let expected = """
    {
      "hooks": {
        "Stop": [
          {
            "hooks": [
              {"type": "command", "command": "afplay ok.aiff"}
            ]
          }
        ]
      },
      "model": "opus"
    }

    """
    #expect(text(try removingNyaawnHooks(bytes(file))) == expected)
}

@Test func removingFromAFileWithoutOurHooksChangesNothing() throws {
    for file in files {
        #expect(text(try removingNyaawnHooks(bytes(file))) == file)
    }
}

@Test(arguments: [
    "{\n  // a comment\n  \"model\": \"opus\"\n}\n",
    "{\"model\": \"opus\",}\n",
    "{\"model\": \"opus\"} trailing\n",
    "{\"model\": opus}\n",
    "[]\n",
    "{\"hooks\": []}\n",
    "{\"hooks\": {\"Stop\": {}}}\n",
])
func aFileThatIsNotWhatWeExpectIsRefused(file: String) {
    #expect(throws: (any Error).self) { try addingNyaawnHooks(bytes(file), command: command) }
}

@Test(arguments: [
    ("'/Applications/Some Folder/nyaawn' hook", true),
    ("[ ! -x '/Applications/Some Folder/nyaawn' ] || exec '/Applications/Some Folder/nyaawn' hook", true),
    ("[ ! -x '/usr/local/bin/other' ] || exec '/usr/local/bin/other' hook", false),
    ("\"/a b/nyaawn\" hook", true),
    ("~/bin/nyaawn hook", true),
    ("nyaawn hook", true),
    ("  /usr/local/bin/nyaawn hook  ", true),
    ("/usr/local/bin/nyaawn hooks", false),
    ("/usr/local/bin/nyaawn hook --verbose", false),
    ("/usr/local/bin/not-nyaawn hook", false),
    ("echo nyaawn hook", false),
    ("afplay done.aiff", false),
])
func onlyACommandThatRunsOurHookIsOurs(command: String, ours: Bool) {
    #expect(isNyaawnHook(command) == ours)
}

extension TestsThatStartProcesses {
    @Test func theCommandDoesNothingWhenTheCopyIsGone() throws {
        func run(_ command: String) throws -> (status: Int32, out: String) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", command]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = pipe
            p.standardInput = FileHandle.nullDevice
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return (p.terminationStatus, String(decoding: data, as: UTF8.self))
        }
        let gone = try run(hookCommand(for: "/no such folder/it's gone/nyaawn"))
        #expect(gone.status == 0 && gone.out == "")
        // With a program in that place, the command runs it with the one argument hook. /bin/echo stands in for it.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nyaawn test \(UUID().uuidString) it's")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let exe = dir.appendingPathComponent("nyaawn").path
        try FileManager.default.createSymbolicLink(atPath: exe, withDestinationPath: "/bin/echo")
        let there = try run(hookCommand(for: exe))
        #expect(there.status == 0 && there.out == "hook\n")
        #expect(isNyaawnHook(hookCommand(for: exe)))
    }
}

@Test func theVersionIsThreeNumbers() {
    let parts = version.split(separator: ".", omittingEmptySubsequences: false)
    #expect(parts.count == 3 && parts.allSatisfy { Int($0) != nil && String(Int($0)!) == $0 })
}

@Test func aLaunchAgentThatSaysTheSameIsNotWrittenAgain() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nyaawn-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("agent.plist")
    let plist = launchAgent(program: "/Applications/Some Folder/nyaawn")
    #expect(!isLaunchAgent(at: file, plist))
    // The same content, in either format of a property list.
    for format in [PropertyListSerialization.PropertyListFormat.xml, .binary] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0).write(to: file)
        #expect(isLaunchAgent(at: file, plist))
        #expect(!isLaunchAgent(at: file, launchAgent(program: "/another/place/nyaawn")))
    }
    try Data("not a property list".utf8).write(to: file)
    #expect(!isLaunchAgent(at: file, plist))
}


@Test func theLockTellsAnAppWithoutAnIDFromNoApp() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nyaawn-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let path = dir.appendingPathComponent("app.lock").path
    #expect(appLock(at: path) == .free)
    // An app takes the lock, as an app of the first version did: it writes nothing into the file.
    let fd = open(path, O_CREAT | O_RDWR, 0o644)
    #expect(fd >= 0 && flock(fd, LOCK_EX | LOCK_NB) == 0)
    #expect(appLock(at: path) == .unknown)
    // An app of today writes its ID there.
    _ = "4321\n".withCString { pwrite(fd, $0, strlen($0), 0) }
    #expect(appLock(at: path) == .app(4321))
    // The app is gone: the file stays, and the lock is free.
    close(fd)
    #expect(appLock(at: path) == .free)
}
