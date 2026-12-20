import Foundation
import Testing
@testable import nyaawn

// What a cat does, as far as it needs no screen: the stage only computes poses here, and draws nothing.

private func record(_ state: SessionState, compacted: Double? = nil) -> SessionRecord {
    let now = Date().timeIntervalSince1970
    return SessionRecord(session_id: "s1", cwd: "/work/site", state: state, event: "", updated: now, started: now, pid: nil,
                         flash: nil, compacted: compacted)
}

private func isHairball(_ pose: Pose?) -> Bool {
    if case .hairball = pose { return true } else { return false }
}

// A stage with one cat that has walked in and sits at its place.
private func stageWithACat(_ state: SessionState, compacted: Double? = nil) -> Stage {
    let stage = Stage(width: 300)
    stage.sync([record(state, compacted: compacted)])
    for _ in 0..<60 { stage.tick() }
    return stage
}

@Test func aCompactionMakesTheCatCoughUpAHairballOnce() {
    let stage = stageWithACat(.working)
    stage.sync([record(.working, compacted: 5)])
    var poses: [Pose] = []
    for _ in 0..<60 { stage.tick(); poses.append(stage.cat(id: "s1")!.pose) }
    #expect(isHairball(poses[0]) && poses.contains(.hairball(2)) && poses.contains(.hairball(4)))
    // Then it goes back to its work, and the same compaction does not start it again.
    #expect(!isHairball(poses.last))
    stage.sync([record(.working, compacted: 5)])
    stage.tick()
    #expect(!isHairball(stage.cat(id: "s1")!.pose))
}

@Test func aHairballComesOutEvenWhenTheStateChangesMeanwhile() {
    let stage = stageWithACat(.working)
    stage.sync([record(.working, compacted: 5)])
    for _ in 0..<5 { stage.tick() }
    stage.sync([record(.done, compacted: 5)])
    var poses: [Pose] = []
    for _ in 0..<40 { stage.tick(); poses.append(stage.cat(id: "s1")!.pose) }
    #expect(poses.contains(.hairball(2)) && poses.contains(.hairball(4)))
    #expect(stage.cat(id: "s1")!.state == .done)
}

@Test func aCompactionFromBeforeTheCatCameInGetsNoHairball() {
    let stage = stageWithACat(.done, compacted: 5)
    var poses: [Pose] = []
    for _ in 0..<40 { stage.tick(); poses.append(stage.cat(id: "s1")!.pose) }
    #expect(!poses.contains { isHairball($0) })
}
