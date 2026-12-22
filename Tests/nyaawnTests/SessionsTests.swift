// The mapping from hook events to states, the record that the hook writes, and the wait for other Stop hooks.
import Foundation
import Testing
@testable import nyaawn

@Test(arguments: [
    ("UserPromptSubmit", SessionState.working),
    ("PreToolUse", .working),
    ("PostToolUse", .working),
    ("PostToolUseFailure", .working),
    ("PermissionDenied", .working),
    ("PermissionRequest", .waiting),
    ("Elicitation", .waiting),
    ("Stop", .done),
    ("StopFailure", .waiting),
    ("Interrupt", .idle),
])
func anEventSetsTheState(event: String, state: SessionState) {
    for previous in [nil, SessionState.idle, .working, .waiting, .done] {
        #expect(nextState(event: event, input: [:], previous: previous) == state)
    }
}

@Test func aQuestionToTheUserIsWaiting() {
    #expect(nextState(event: "PreToolUse", input: ["tool_name": "AskUserQuestion"], previous: .working) == .waiting)
    #expect(nextState(event: "PreToolUse", input: ["tool_name": "Bash"], previous: .waiting) == .working)
}

@Test func aNotificationIsWaitingOnlyWhenClaudeNeedsTheUser() {
    for type in ["permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input"] {
        #expect(nextState(event: "Notification", input: ["notification_type": type], previous: .working) == .waiting)
    }
    // The notification that Claude has waited for input for a while comes after `Stop`, and must leave done as it is.
    #expect(nextState(event: "Notification", input: ["notification_type": "idle_prompt"], previous: .done) == nil)
    #expect(nextState(event: "Notification", input: [:], previous: .working) == nil)
}

@Test func aStopWithARunningSubagentIsNotDone() {
    func stop(_ tasks: [[String: Any]]) -> SessionState? {
        nextState(event: "Stop", input: ["background_tasks": tasks, "session_crons": [Any]()], previous: .working)
    }
    let subagent: [String: Any] = ["id": "a1", "type": "subagent", "status": "running", "description": "Read a file", "agent_type": "general-purpose"]
    let shell: [String: Any] = ["id": "b1", "type": "shell", "status": "running", "description": "Serve", "command": "npm run dev"]
    #expect(stop([subagent]) == .working)
    #expect(stop([shell, subagent]) == .working)
    // A shell in the background can be a server that never ends, so it does not hold the cat.
    #expect(stop([shell]) == .done)
    #expect(stop([]) == .done)
    var ended = subagent
    ended["status"] = "completed"
    #expect(stop([ended]) == .done)
    // A failure calls the user, whatever still runs.
    #expect(nextState(event: "StopFailure", input: ["background_tasks": [subagent]], previous: .working) == .waiting)
    // An input in a shape that is not known is done, as before.
    #expect(nextState(event: "Stop", input: ["background_tasks": "none"], previous: .working) == .done)
}

@Test func aSessionStartKeepsTheStateOfAResumedSession() {
    #expect(nextState(event: "SessionStart", input: [:], previous: nil) == .idle)
    #expect(nextState(event: "SessionStart", input: [:], previous: .working) == .working)
}

@Test func anUnknownEventKeepsTheState() {
    #expect(nextState(event: "PreCompact", input: [:], previous: .working) == nil)
    // The start of a subagent comes between the two events of the Agent tool call, which set working already.
    #expect(nextState(event: "SubagentStart", input: [:], previous: .done) == nil)
}

func event(_ name: String, _ more: [String: Any] = [:]) -> [String: Any] {
    more.merging(["session_id": "s1", "hook_event_name": name]) { a, _ in a }
}

let earlier = SessionRecord(session_id: "s1", cwd: "/work/site", state: .working, event: "PreToolUse",
                            updated: 100, started: 50, pid: 7, flash: nil)

@Test func theFirstEventMakesARecord() throws {
    let r = try #require(nextRecord(input: event("UserPromptSubmit", ["cwd": "/work/site"]), previous: nil, now: 10) { 42 })
    #expect(r.session_id == "s1" && r.cwd == "/work/site" && r.state == .working && r.event == "UserPromptSubmit")
    #expect(r.updated == 10 && r.started == 10 && r.pid == 42 && r.flash == nil)
}

@Test func anOlderEventDoesNotReplaceANewerRecord() {
    // Async hooks can finish out of order: this `Stop` was read before the record of time 100 was written.
    #expect(nextRecord(input: event("Stop"), previous: earlier, now: 99) { 7 } == nil)
    #expect(nextRecord(input: event("Stop"), previous: earlier, now: 101) { 7 }?.state == .done)
}

@Test func aLaterEventKeepsWhatItDoesNotKnow() throws {
    let r = try #require(nextRecord(input: event("Stop"), previous: earlier, now: 200) { nil })
    #expect(r.cwd == "/work/site" && r.started == 50 && r.pid == 7 && r.updated == 200)
}

@Test func anEventThatChangesNothingStillRecordsItsName() throws {
    // The app ends its watch of the Stop hooks when it sees another event in the record.
    let done = SessionRecord(session_id: "s1", cwd: "/work/site", state: .done, event: "Stop", updated: 100, started: 50, pid: 7, flash: nil)
    let r = try #require(nextRecord(input: event("Notification", ["notification_type": "idle_prompt"]), previous: done, now: 110) { 7 })
    #expect(r.state == .done && r.event == "Notification")
}

@Test func anEventWithoutAStateAndWithoutARecordWritesNothing() {
    var asked = false
    #expect(nextRecord(input: event("Notification"), previous: nil, now: 10) { asked = true; return 1 } == nil)
    #expect(!asked)
    #expect(nextRecord(input: ["hook_event_name": "Stop"], previous: nil, now: 10) { 1 } == nil)
}

@Test func aFailureMarksTheTimeOfTheReaction() throws {
    let failed = try #require(nextRecord(input: event("PostToolUseFailure"), previous: earlier, now: 200) { 7 })
    #expect(failed.flash == 200)
    let next = try #require(nextRecord(input: event("PostToolUse"), previous: failed, now: 210) { 7 })
    #expect(next.flash == 200)
}

@Test func aLimitMakesTheSessionLimitedUntilItGoesOn() throws {
    let limit = event("StopFailure", ["error": "rate_limit", "error_details": "429 Too Many Requests"])
    let stopped = try #require(nextRecord(input: limit, previous: earlier, now: 200) { 7 })
    // No bristle: the cat waits under an hourglass.
    #expect(stopped.state == .limited && stopped.flash == nil)
    // A notification leaves it there, and the next prompt, typed or sent by Claude Code after the reset, ends it.
    let idle = try #require(nextRecord(input: event("Notification", ["notification_type": "idle_prompt"]), previous: stopped, now: 210) { 7 })
    #expect(idle.state == .limited)
    let resumed = try #require(nextRecord(input: event("UserPromptSubmit"), previous: idle, now: 9000) { 7 })
    #expect(resumed.state == .working)
}

@Test func anyOtherErrorThatEndsATurnCallsTheUser() throws {
    // The turn is not finished, and it goes on only when the user does something. The cat bristles, and then calls.
    for error in ["server_error", "authentication_failed", "billing_error", "max_output_tokens", "model_not_found", "unknown"] {
        let failed = try #require(nextRecord(input: event("StopFailure", ["error": error]), previous: earlier, now: 200) { 7 })
        #expect(failed.state == .waiting && failed.flash == 200)
    }
    let plain = try #require(nextRecord(input: event("StopFailure"), previous: earlier, now: 200) { 7 })
    #expect(plain.state == .waiting && plain.flash == 200)
    // The notification that the session is idle leaves the call, and the next prompt ends it.
    let idle = try #require(nextRecord(input: event("Notification", ["notification_type": "idle_prompt"]), previous: plain, now: 260) { 7 })
    #expect(idle.state == .waiting)
    let retried = try #require(nextRecord(input: event("UserPromptSubmit"), previous: idle, now: 300) { 7 })
    #expect(retried.state == .working)
}

@Test func aCompactionMarksItsTimeAndKeepsTheState() throws {
    // Claude Code sends SessionStart with the source "compact" after a compaction, in the middle of a session.
    let compacted = try #require(nextRecord(input: event("SessionStart", ["source": "compact"]), previous: earlier, now: 200) { 7 })
    #expect(compacted.compacted == 200 && compacted.state == .working && compacted.flash == nil)
    let next = try #require(nextRecord(input: event("PostToolUse"), previous: compacted, now: 210) { 7 })
    #expect(next.compacted == 200)
    // A start of another kind is no compaction.
    for source in ["startup", "resume", "clear"] {
        let r = try #require(nextRecord(input: event("SessionStart", ["source": source]), previous: earlier, now: 200) { 7 })
        #expect(r.compacted == nil)
    }
}

@Test func aRecordOfAnOlderVersionStillReads() throws {
    // Records from before the hairball have no `compacted`.
    let old = #"{"session_id":"s1","cwd":"/work/site","state":"done","event":"Stop","updated":100,"started":50,"pid":7}"#
    let r = try JSONDecoder().decode(SessionRecord.self, from: Data(old.utf8))
    #expect(r.state == .done && r.compacted == nil && r.flash == nil)
}

@Test func aSessionIDBecomesASafeFileName() {
    #expect(fileName(for: "0f3c-ab_12") == "0f3c-ab_12.json")
    for id in ["../../etc/passwd", "a/b", "", "セッション", "a b"] {
        let name = fileName(for: id)
        #expect(name.hasSuffix(".json") && !name.contains("/") && !name.contains("..") && name.count > 5)
    }
}

@Test func theWaitForASubagentLastsUntilTheSessionGoesOn() throws {
    func event(_ name: String, _ more: [String: Any] = [:]) -> [String: Any] {
        ["session_id": "s1", "cwd": "/work/site", "hook_event_name": name].merging(more) { $1 }
    }
    let subagent: [String: Any] = ["id": "a1", "type": "subagent", "status": "running"]
    let working = SessionRecord(session_id: "s1", cwd: "/work/site", state: .working, event: "PostToolUse", updated: 100, started: 50, pid: 7, flash: nil)
    let stopped = try #require(nextRecord(input: event("Stop", ["background_tasks": [subagent]]), previous: working, now: 200) { 7 })
    #expect(stopped.state == .working && stopped.waitsSince == 200)
    // The events of the subagent keep it.
    let before = try #require(nextRecord(input: event("PreToolUse", ["tool_name": "Read"]), previous: stopped, now: 210) { 7 })
    let after = try #require(nextRecord(input: event("PostToolUse"), previous: before, now: 220) { 7 })
    #expect(before.waitsSince == 200 && after.waitsSince == 200)
    // The session goes on when the subagent has ended, or stops without one.
    #expect(try #require(nextRecord(input: event("UserPromptSubmit"), previous: after, now: 230) { 7 }).waitsSince == nil)
    #expect(try #require(nextRecord(input: event("Stop"), previous: after, now: 230) { 7 }).waitsSince == nil)
    // A `Stop` without a subagent begins no wait.
    #expect(try #require(nextRecord(input: event("Stop"), previous: working, now: 200) { 7 }).waitsSince == nil)
}

// MARK: - Stop hooks

// Starts a process that stands in for another Stop hook of the session: a child of this process.
func startHook() throws -> (process: Process, record: SessionRecord) {
    let hook = Process()
    hook.executableURL = URL(fileURLWithPath: "/bin/sleep")
    hook.arguments = ["30"]
    try hook.run()
    let started = try #require(procInfo(hook.processIdentifier)?.started)
    // Claude Code starts all hooks of an event together, so ours wrote the record at about this time.
    let record = SessionRecord(session_id: "s-\(hook.processIdentifier)", cwd: "/work/site", state: .done, event: "Stop",
                               updated: started, started: started - 100, pid: getpid(), flash: nil)
    return (hook, record)
}

func end(_ hook: Process) {
    hook.terminate()
    hook.waitUntilExit()
}

// The wait for Stop hooks looks at the children of this process. So every test that starts a process is in this
// suite, where one test runs after the other: a child of another test would count as a Stop hook.
@Suite(.serialized) struct TestsThatStartProcesses {
    @Test func doneWaitsWhileAnotherStopHookRuns() throws {
        let (hook, record) = try startHook()
        defer { end(hook) }
        let stops = StopHooks()
        let t = record.updated
        #expect(stops.settle([record], now: t + 0.2)[0].state == .working)
        #expect(stops.settle([record], now: t + 120)[0].state == .working)
        // A hook that never ends does not hold the cat for ever.
        #expect(stops.settle([record], now: t + StopHooks.limit + 1)[0].state == .done)
    }

    @Test func doneWaitsALittleAfterASlowHook() throws {
        let (hook, record) = try startHook()
        let stops = StopHooks()
        let t = record.updated
        #expect(stops.settle([record], now: t + 0.2)[0].state == .working)
        end(hook)
        // The hook ran for 5 seconds: it may have sent Claude back to work, and no event says so.
        #expect(stops.settle([record], now: t + 5)[0].state == .working)
        #expect(stops.settle([record], now: t + 5 + StopHooks.grace - 0.1)[0].state == .working)
        #expect(stops.settle([record], now: t + 5 + StopHooks.grace + 0.1)[0].state == .done)
    }

    @Test func aQuickHookDoesNotDelayDone() throws {
        let (hook, record) = try startHook()
        let stops = StopHooks()
        let t = record.updated
        #expect(stops.settle([record], now: t + 0.2)[0].state == .working)
        end(hook)
        #expect(stops.settle([record], now: t + 1)[0].state == .done)
    }

    @Test func anotherEventEndsTheWait() throws {
        let (hook, record) = try startHook()
        defer { end(hook) }
        let stops = StopHooks()
        let t = record.updated
        #expect(stops.settle([record], now: t + 0.2)[0].state == .working)
        var later = record
        later.event = "Notification"
        later.updated = t + 4
        #expect(stops.settle([later], now: t + 4.1)[0].state == .done)
    }

    @Test func aSubagentWithoutASignOfLifeDoesNotHoldTheCatForEver() {
        // The record of a `Stop` that found a subagent still running.
        let record = SessionRecord(session_id: "s-sub", cwd: "/work/site", state: .working, event: "Stop",
                                   updated: 1000, started: 900, pid: getpid(), flash: nil)
        let stops = StopHooks()
        #expect(stops.settle([record], now: 1001)[0].state == .working)
        #expect(stops.settle([record], now: 1000 + StopHooks.limit - 1)[0].state == .working)
        #expect(stops.settle([record], now: 1000 + StopHooks.limit + 1)[0].state == .done)
        // A tool call of the subagent writes the record again. While it is under way, there is no limit.
        var tool = record
        tool.event = "PreToolUse"
        tool.waitsSince = 1000
        #expect(stops.settle([tool], now: 1000 + StopHooks.limit + 1)[0].state == .working)
        // After the tool call, the limit counts again: a subagent that hangs then does not hold the cat either.
        tool.event = "PostToolUse"
        #expect(stops.settle([tool], now: 1000 + StopHooks.limit - 1)[0].state == .working)
        #expect(stops.settle([tool], now: 1000 + StopHooks.limit + 1)[0].state == .done)
        // A session that waits for no subagent has no such limit.
        tool.waitsSince = nil
        #expect(stops.settle([tool], now: 1000 + StopHooks.limit + 1)[0].state == .working)
    }

    @Test func doneWithoutOtherHooksShowsAtOnce() {
        let now = Date().timeIntervalSince1970
        // No child of this process started an hour ago.
        let record = SessionRecord(session_id: "s-none", cwd: "/work/site", state: .done, event: "Stop",
                                   updated: now - 3600, started: now - 7200, pid: getpid(), flash: nil)
        #expect(StopHooks().settle([record], now: now - 3599)[0].state == .done)
    }
}
