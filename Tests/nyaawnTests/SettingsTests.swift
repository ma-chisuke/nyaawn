// `hooks add` and `hooks remove` change a settings file as text: nothing but the hooks of nyaawn may change,
// and removing them must give back the file byte for byte.
import Foundation
import Testing
@testable import nyaawn

let command = "'/Applications/Some Folder/nyaawn' hook"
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

@Test func aNewerVersionAddsOnlyTheEventsThatAreMissing() throws {
    // A file with the hooks of an older nyaawn, which knew fewer events, in the user's own formatting.
    let old = hookEvents.filter { $0 != "Elicitation" && $0 != "Stop" }
    let entry = "{\"async\": true, \"command\": \"\(command)\", \"timeout\": 10, \"type\": \"command\"}"
    let groups = old.map { "    \"\($0)\": [\n      {\"hooks\": [\(entry)]}\n    ]" }.joined(separator: ",\n")
    let file = "{\n  \"hooks\": {\n\(groups),\n    \"Stop\": [\n      \(other)\n    ]\n  },\n  \"model\": \"opus\"\n}\n"
    #expect(missingEvents(in: bytes(file), command: command) == ["Elicitation", "Stop"])
    let missing = try #require(missingEvents(in: bytes(file), command: command))
    let added = text(try addingNyaawnHooks(bytes(file), command: command, events: missing))
    #expect(try nyaawnHooks(in: bytes(added)).keys.sorted() == hookEvents.sorted())
    #expect(missingEvents(in: bytes(added), command: command) == nil)
    // Every line of the old file is still there, in order: the hooks that were there keep their place and their form.
    var rest = added.components(separatedBy: "\n")[...]
    for line in file.components(separatedBy: "\n") where line.contains("\"") {
        let core = line.trimmingCharacters(in: CharacterSet(charactersIn: ","))
        let at = try #require(rest.firstIndex(where: { $0.contains(core) }))
        rest = rest[(at + 1)...]
    }
    #expect(text(try removingNyaawnHooks(bytes(added))) == "{\n  \"hooks\": {\n    \"Stop\": [\n      \(other)\n    ]\n  },\n  \"model\": \"opus\"\n}\n")
}

@Test func hooksOfAnotherCopyAreReplacedWhole() {
    let entry = "{\"type\": \"command\", \"command\": \"'/old/place/nyaawn' hook\"}"
    let file = "{\n  \"hooks\": {\n    \"Stop\": [\n      {\"hooks\": [\(entry)]}\n    ]\n  }\n}\n"
    #expect(missingEvents(in: bytes(file), command: command) == nil)
    #expect(missingEvents(in: bytes("{}\n"), command: command) == nil)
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
