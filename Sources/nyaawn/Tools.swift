// Images for checking the art (a sheet of all sprites, and the strip on screen), and a demo of the motion.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

func makeContext(_ w: CGFloat, _ h: CGFloat, _ scale: CGFloat) -> CGContext {
    let ctx = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: h * scale)
    ctx.scaleBy(x: scale, y: -scale)
    return ctx
}

func writePNG(_ ctx: CGContext, _ path: String) {
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
    print("wrote \(path)")
}

func drawText(_ g: CGContext, _ s: String, x: CGFloat, y: CGFloat, size: CGFloat, color: UInt32,
              bold: Bool = false, center: Bool = false) {
    let font = CTFontCreateWithName((bold ? "HiraginoSans-W6" : "HiraginoSans-W3") as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): col(color),
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    g.saveGState()
    g.translateBy(x: center ? x - CGFloat(width) / 2 : x, y: y); g.scaleBy(x: 1, y: -1)
    g.textPosition = .zero
    CTLineDraw(line, g)
    g.restoreGState()
}

// The cats on the sheet: all 24 coats, with a mix of parts.
let sampleLooks: [Look] = [
    Look(coat: coat("Orange tabby")),
    Look(coat: coat("Brown tabby"), eyes: .sharp),
    Look(coat: coat("Calico"), acc: .bandana(navy)),
    Look(coat: coat("Black"), acc: .bell(red)),
    Look(coat: coat("Tuxedo"), maro: false),
    Look(coat: coat("Gray tabby"), ears: .fold, eyes: .dot),
    Look(coat: coat("White"), odd: 0xE9C84A),
    Look(coat: coat("Orange and white"), eyes: .sleepy, acc: .bandana(green)),
    Look(coat: coat("Siamese"), eyes: .sharp),
    Look(coat: coat("Tortoiseshell"), acc: .collar(pink)),
    Look(coat: coat("Blue"), ears: .fold),
    Look(coat: coat("Mitted"), acc: .bell(navy)),
    Look(coat: coat("Brown tabby and white"), acc: .glasses),
    Look(coat: coat("Gray tabby and white"), longFur: true),
    Look(coat: coat("Piebald"), maro: true),
    Look(coat: coat("Cream"), acc: .ribbon(pink), longFur: true),
    Look(coat: coat("Silver tabby"), eyes: .sharp, bob: true),
    Look(coat: coat("Dilute calico"), ears: .fold, acc: .ribbon(navy)),
    Look(coat: coat("Abyssinian"), eyes: .sharp, acc: .collar(green)),
    Look(coat: coat("Ragdoll"), longFur: true),
    Look(coat: coat("Blue and white"), eyes: .dot, bob: true),
    Look(coat: coat("Tortoiseshell and white"), maro: true, bob: true),
    Look(coat: coat("Chocolate"), acc: .glasses),
    Look(coat: coat("Blue point"), longFur: true, bob: true),
]

func makeSheet(_ path: String) {
    let margin: CGFloat = 32
    let poseCols: [(String, Pose)] = [
        ("Sit", .sit), ("Blink", .blink), ("Meow", .meow),
        ("Walk 1", .walk(0)), ("Walk 2", .walk(1)), ("Walk 3", .walk(2)), ("Walk 4", .walk(3)),
        ("Sleep 1", .sleep(0)), ("Sleep 2", .sleep(1)), ("Stretch", .stretch),
        ("Groom 1", .groom(0)), ("Groom 2", .groom(1)), ("Bristle", .bristle),
        ("Type 1", .typing(0)), ("Type 2", .typing(1)), ("Type 3", .typing(2)),
        ("Hairball 1", .hairball(0)), ("Hairball 2", .hairball(1)), ("Hairball 3", .hairball(2)), ("Hairball 4", .hairball(3)),
        ("Hairball 5", .hairball(4)),
    ]
    let poseCell: CGFloat = 124, poseGap: CGFloat = 8, poseRowH: CGFloat = 108
    let poseLooks = [sampleLooks[0], sampleLooks[3], sampleLooks[2], sampleLooks[15]]
    let coatCell: CGFloat = 132, coatGap: CGFloat = 26, perRow = 8

    let width = margin * 2 + CGFloat(poseCols.count) * (poseCell + poseGap)
    let rows = (sampleLooks.count + perRow - 1) / perRow
    let sec1Top = margin + 30
    let gridH = CGFloat(rows) * (coatCell + 48)
    let realTop = sec1Top + gridH + 18
    let realH: CGFloat = 92
    let sec2Top = realTop + realH + 70
    let height = sec2Top + 30 + CGFloat(poseLooks.count) * (poseRowH + 12) + margin

    let ctx = makeContext(width, height, 2)
    ctx.setFillColor(col(0xF3F2EE)); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    drawText(ctx, "Coats and parts", x: margin, y: sec1Top - 8, size: 18, color: 0x3A3540, bold: true)
    let gridW = CGFloat(perRow) * coatCell + CGFloat(perRow - 1) * coatGap
    let gx0 = (width - gridW) / 2
    for (i, lk) in sampleLooks.enumerated() {
        let r = i / perRow, c = i % perRow
        let cell = CGRect(x: gx0 + CGFloat(c) * (coatCell + coatGap), y: sec1Top + 8 + CGFloat(r) * (coatCell + 48),
                          width: coatCell, height: coatCell)
        ctx.addPath(CGPath(roundedRect: cell, cornerWidth: 12, cornerHeight: 12, transform: nil))
        ctx.setFillColor(col(0xFFFFFF)); ctx.fillPath()
        drawSprite(ctx, render(build(lk, .sit), lk), centerX: cell.midX, bottom: cell.maxY - 6, scale: 6)
        drawText(ctx, lk.coat.name, x: cell.midX, y: cell.maxY + 19, size: 12, color: 0x3A3540, bold: true, center: true)
        drawText(ctx, lk.parts.joined(separator: ", "), x: cell.midX, y: cell.maxY + 35, size: 10.5,
                 color: 0x6A6570, center: true)
    }
    let realW = CGFloat(sampleLooks.count) * 52 + 40
    let realRect = CGRect(x: (width - realW) / 2, y: realTop, width: realW, height: realH)
    ctx.addPath(CGPath(roundedRect: realRect, cornerWidth: 12, cornerHeight: 12, transform: nil))
    ctx.setFillColor(col(0xC9D4DF)); ctx.fillPath()
    drawText(ctx, "Actual size on screen (1 pixel = 3 pt)", x: realRect.minX + 14, y: realRect.minY + 20, size: 12, color: 0x4A5560)
    for (i, lk) in sampleLooks.enumerated() {
        drawSprite(ctx, render(build(lk, .sit), lk), centerX: realRect.minX + 46 + CGFloat(i) * 52,
                   bottom: realRect.maxY - 10, scale: 3)
    }

    drawText(ctx, "Poses", x: margin, y: sec2Top - 8, size: 18, color: 0x3A3540, bold: true)
    for (j, (name, _)) in poseCols.enumerated() {
        let cx = margin + CGFloat(j) * (poseCell + poseGap) + poseCell / 2
        drawText(ctx, name, x: cx, y: sec2Top + 18, size: 12.5, color: 0x55505A, bold: true, center: true)
    }
    for (i, lk) in poseLooks.enumerated() {
        let rowY = sec2Top + 30 + CGFloat(i) * (poseRowH + 12)
        for (j, (_, pose)) in poseCols.enumerated() {
            let cell = CGRect(x: margin + CGFloat(j) * (poseCell + poseGap), y: rowY, width: poseCell, height: poseRowH)
            ctx.addPath(CGPath(roundedRect: cell, cornerWidth: 10, cornerHeight: 10, transform: nil))
            ctx.setFillColor(col(0xFFFFFF)); ctx.fillPath()
            drawSprite(ctx, render(build(lk, pose), lk), centerX: cell.midX, bottom: cell.maxY - 8, scale: 4)
        }
    }
    writePNG(ctx, path)
}

// Draws the strip as it looks on screen, with made-up sessions.
func makeSnapshot(_ path: String) {
    let w: CGFloat = 760
    let stage = Stage(width: Double(w))
    let now = Date().timeIntervalSince1970
    let fake: [(String, SessionState)] = [
        ("/Users/me/src/web-app", .waiting), ("/Users/me/src/api-server", .working),
        ("/Users/me/src/docs", .done), ("/Users/me/src/infra", .idle), ("/Users/me/src/mobile", .working),
    ]
    stage.sync(fake.enumerated().map { i, f in
        SessionRecord(session_id: "s\(i)", cwd: f.0, state: f.1, event: "", updated: now, started: now + Double(i), pid: nil, flash: nil)
    })
    for _ in 0..<160 { stage.tick() }
    stage.pointer = CGPoint(x: stage.slotX(3), y: 80)
    let ctx = makeContext(w, Stage.height, 2)
    ctx.setFillColor(col(0x9DB4CC)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: Stage.height))
    stage.draw(ctx)
    writePNG(ctx, path)
}

// Draws the motion of one cat frame by frame (0.1 s apart), as its session goes through every state.
func makeFilm(_ path: String) {
    // The state, what has just happened (f: a tool failed, c: the context was compacted, z: a long time passed),
    // and how many rows of frames to draw.
    let steps: [(String, SessionState, Character, Int)] = [
        ("idle", .idle, "-", 1), ("idle, after three minutes", .idle, "z", 1), ("working", .working, "-", 4), ("waiting", .waiting, "-", 1),
        ("working, after a failure", .working, "f", 1), ("working, after a compaction", .working, "c", 2),
        ("waiting, after an error that ended the turn", .waiting, "f", 1),
        ("done", .done, "-", 1), ("done, after a compaction", .done, "c", 2), ("done, after ten minutes", .done, "z", 1),
        ("stopped at a limit", .limited, "-", 2),
    ]
    let perRow = 30, cellW: CGFloat = 130, labelH: CGFloat = 18
    let rowH = Stage.height + labelH
    let w = cellW * CGFloat(perRow), h = rowH * CGFloat(steps.reduce(0) { $0 + $1.3 })
    let ctx = makeContext(w, h, 1)
    ctx.setFillColor(col(0x9DB4CC)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let stage = Stage(width: Double(cellW))
    let now = Date().timeIntervalSince1970
    var flash: Double?, compacted: Double?
    func record(_ s: SessionState) -> SessionRecord {
        SessionRecord(session_id: "film", cwd: "/Users/me/src/web-app", state: s, event: "", updated: now, started: now, pid: nil,
                      flash: flash, compacted: compacted)
    }
    stage.sync([record(.idle)])
    for _ in 0..<40 { stage.tick() }
    var row = 0
    for (i, (name, state, happened, rows)) in steps.enumerated() {
        if happened == "f" { flash = now + Double(i) }
        if happened == "c" { compacted = now + Double(i) }
        stage.sync([record(state)])
        // Let the time pass until the cat naps, without drawing it.
        if happened == "z" { for _ in 0..<(max(Stage.idleNap, Stage.doneNap) + 40) { stage.tick() } }
        drawText(ctx, name, x: 6, y: rowH * CGFloat(row) + 13, size: 11, color: 0x33404D, bold: true)
        for _ in 0..<rows {
            for c in 0..<perRow {
                stage.tick()
                ctx.saveGState()
                ctx.translateBy(x: cellW * CGFloat(c), y: rowH * CGFloat(row) + labelH)
                ctx.clip(to: CGRect(x: 0, y: 0, width: cellW, height: Stage.height))
                stage.draw(ctx)
                ctx.restoreGState()
            }
            row += 1
        }
    }
    writePNG(ctx, path)
}

// Draws the strip in motion into a GIF that repeats, frame by frame (0.1 s apart), for the READMEs.
// Four made-up sessions go through the states. The last frame shows what the first one shows, so that the GIF can repeat.
func makeGIF(_ path: String) {
    let w: CGFloat = 440, scale: CGFloat = 2
    let stage = Stage(width: Double(w))
    let now = Date().timeIntervalSince1970
    var records: [String: SessionRecord] = [:]
    var changes = 0.0
    // The directories are chosen for their cats, so that the READMEs show coats that differ:
    // a tuxedo, an orange tabby, a gray tabby, and a white cat with odd eyes.
    let paths = ["web-app": "/Users/me/web-app", "api-server": "/Users/me/Developer/api-server",
                 "docs": "/Users/me/work/docs", "shop": "/Users/me/repos/shop"]
    func set(_ dir: String, _ s: SessionState, flash: Bool = false, compacted: Bool = false) {
        changes += 1
        let old = records[dir]
        records[dir] = SessionRecord(session_id: dir, cwd: paths[dir]!, state: s, event: "", updated: now,
                                     started: old?.started ?? now + changes, pid: nil,
                                     flash: flash ? now + changes : old?.flash,
                                     compacted: compacted ? now + changes : old?.compacted)
    }
    // Three cats work when the GIF begins, with a free place between them: a fourth one sat there and has left.
    for dir in ["web-app", "api-server", "docs", "shop"] { set(dir, .working) }
    stage.sync(Array(records.values))
    for _ in 0..<150 { stage.tick() }
    records["api-server"] = nil
    stage.sync(Array(records.values))
    for _ in 0..<100 { stage.tick() }
    // The seconds from the first frame, and what happens then.
    let script: [(Double, () -> Void)] = [
        (1, { set("api-server", .working) }),
        (3, { set("web-app", .waiting) }),
        (7.5, { set("web-app", .working) }),
        (9.5, { set("api-server", .working, flash: true) }),
        (12, { set("api-server", .done) }),
        (15, { set("docs", .working, compacted: true) }),
        (19.5, { set("shop", .limited) }),
        (26, { set("shop", .working) }),
        (27.5, { records["api-server"] = nil }),
    ]
    let frames = 340
    let gif = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
    let frame = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]] as CFDictionary
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.gif.identifier as CFString, frames, nil)!
    CGImageDestinationSetProperties(d, gif)
    let ctx = makeContext(w, Stage.height, scale)
    var next = 0
    for f in 0..<frames {
        while next < script.count, script[next].0 * 10 <= Double(f) { script[next].1(); next += 1 }
        stage.sync(Array(records.values))
        stage.tick()
        ctx.setFillColor(col(0x9DB4CC)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: Stage.height))
        stage.draw(ctx)
        CGImageDestinationAddImage(d, ctx.makeImage()!, frame)
    }
    CGImageDestinationFinalize(d)
    print("wrote \(path)")
}

// Prints a line whenever the state of a session changes: the state in its record, and the state that its cat shows.
// The two differ while Stop hooks still run. It reads the records as the app does, and ends with Ctrl-C.
func runWatch() -> Never {
    setvbuf(stdout, nil, _IOLBF, 0)
    let stopHooks = StopHooks()
    var last: [String: String] = [:]
    let clock = DateFormatter()
    clock.dateFormat = "HH:mm:ss.S"
    while true {
        let records = loadSessions(cleanup: false)
        let shown = stopHooks.settle(records)
        var seen: Set<String> = []
        for (r, s) in zip(records, shown) {
            seen.insert(r.session_id)
            let line = "record \(r.state.rawValue) (\(r.event)), cat \(s.state.rawValue)"
            guard last[r.session_id] != line else { continue }
            last[r.session_id] = line
            let name = URL(fileURLWithPath: r.cwd).lastPathComponent
            print("\(clock.string(from: Date())) \(r.session_id.prefix(8)) \(name): \(line)")
        }
        for id in last.keys where !seen.contains(id) {
            last[id] = nil
            print("\(clock.string(from: Date())) \(id.prefix(8)): gone")
        }
        usleep(200_000)
    }
}

// Writes records of made-up sessions, so a running app shows cats.
func runDemo() -> Never {
    let pid = getpid()
    let start = Date().timeIntervalSince1970
    var started: [String: Double] = [:]
    func set(_ id: String, _ dir: String, _ s: SessionState, flash: Bool = false, compacted: Bool = false) {
        let now = Date().timeIntervalSince1970
        if started[id] == nil { started[id] = now }
        writeRecord(SessionRecord(session_id: "demo-\(id)", cwd: "/demo/\(dir)", state: s, event: "demo", updated: now,
                                  started: started[id]!, pid: pid, flash: flash ? now : nil, compacted: compacted ? now : nil))
    }
    let script: [(Double, () -> Void)] = [
        (0, { set("a", "web-app", .idle) }),
        (2, { set("a", "web-app", .working) }),
        (5, { set("b", "api-server", .working) }),
        (9, { set("a", "web-app", .waiting) }),
        (12, { set("c", "docs", .working) }),
        (15, { set("a", "web-app", .working) }),
        (18, { set("b", "api-server", .working, flash: true) }),
        (21, { set("b", "api-server", .done) }),
        (25, { set("d", "infra", .working) }),
        (28, { set("a", "web-app", .done) }),
        (31, { set("c", "docs", .waiting) }),
        (33, { set("d", "infra", .working, compacted: true) }),
        (36, { set("c", "docs", .working) }),
        (38, { set("d", "infra", .limited) }),
        (40, { set("c", "docs", .done) }),
        (46, { removeRecord("demo-b") }),
        (47, { set("d", "infra", .working) }),
        (52, { set("d", "infra", .done) }),
        (62, { for id in ["a", "c", "d"] { removeRecord("demo-\(id)") } }),
    ]
    print("demo: running for about 70 seconds (start the app first with `nyaawn`)")
    for (t, f) in script {
        let wait = start + t - Date().timeIntervalSince1970
        if wait > 0 { Thread.sleep(forTimeInterval: wait) }
        f()
    }
    Thread.sleep(forTimeInterval: 6)
    exit(0)
}
