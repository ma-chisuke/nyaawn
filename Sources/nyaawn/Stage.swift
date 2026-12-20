// The cats in the strip at the bottom of the screen. Call tick once a frame (0.1 s), then draw.
import CoreGraphics
import CoreText
import Foundation

enum Action {
    case hold(Pose, Int)
    case walkTo(Double)
    case sleep
    // Shows the check mark over a cat whose session has finished.
    case announce
    // One frame at the laptop: the pose, and whether the code on the screen scrolls by a line.
    case desk(Pose, scroll: Bool)
}

final class Cat {
    let id: String
    let look: Look
    let label: String
    var slot: Int
    var x: Double
    var state: SessionState
    var flash: Double?
    var compacted: Double?
    var pid: Int32?
    var entering = true
    var leaving = false
    var sleeping = false
    var announced = false
    var atDesk = false
    var screen = 0
    // Frames since the session entered its state.
    var since = 0
    var actions: [Action] = []
    var pose: Pose = .walk(0)
    var flip = true
    var walkFrame = 0
    var age = 0
    private var cache: [Pose: Pixels] = [:]
    private var mirroredCache: [Pose: Pixels] = [:]
    private(set) lazy var laptop = (0..<codeLines.count).map { laptopPixels(look, screen: $0) }

    init(id: String, look: Look, label: String, slot: Int, x: Double, state: SessionState, flash: Double?) {
        self.id = id; self.look = look; self.label = label; self.slot = slot; self.x = x
        self.state = state; self.flash = flash
    }

    // The pixels of a pose, for the way that the cat faces now.
    func pixels(_ p: Pose) -> Pixels {
        if flip {
            if let c = mirroredCache[p] { return c }
            let r = render(build(look, p, mirrored: true), look)
            mirroredCache[p] = r
            return r
        }
        if let c = cache[p] { return c }
        let r = render(build(look, p), look)
        cache[p] = r
        return r
    }
}

final class Stage {
    static let height: CGFloat = 120
    static let scale: CGFloat = 3
    static let speed = 4.5
    static let spacing = 90.0
    // A cat naps when nothing has happened for this many frames: 10 minutes after its session finished, 3 when idle.
    static let doneNap = 6000, idleNap = 1800
    static let labelWidth: CGFloat = 74

    var width: Double
    // Where the pointer is, in the strip's coordinates. A cat under it shows the name of its directory.
    var pointer: CGPoint?
    private(set) var cats: [String: Cat] = [:]
    var ground: CGFloat { Stage.height - 4 }

    init(width: Double) { self.width = width }

    func slotX(_ i: Int) -> Double { width - 60 - Double(i) * Stage.spacing }

    // Adds, sends home, and updates cats to match the session records.
    func sync(_ sessions: [SessionRecord]) {
        let ids = Set(sessions.map { $0.session_id })
        for s in sessions.sorted(by: { $0.started < $1.started }) {
            if let cat = cats[s.session_id] {
                guard !cat.leaving else { continue }
                cat.pid = s.pid
                if cat.state != s.state { setState(cat, s.state) }
                if let f = s.flash, f != cat.flash {
                    cat.flash = f
                    if !cat.entering { cat.sleeping = false; cat.actions = [.hold(.bristle, 12), .hold(.sit, 4)] }
                }
                if let c = s.compacted, c != cat.compacted {
                    cat.compacted = c
                    if !cat.entering { cat.sleeping = false; cat.actions = hairball() }
                }
            } else {
                let used = Set(cats.values.filter { !$0.leaving }.map { $0.slot })
                var slot = 0
                while used.contains(slot) { slot += 1 }
                let name = s.cwd.isEmpty ? "?" : URL(fileURLWithPath: s.cwd).lastPathComponent
                let cat = Cat(id: s.session_id, look: lookFor(key: s.cwd), label: name, slot: slot,
                              x: width + 40, state: s.state, flash: s.flash)
                // A session that finished long before the cat came in does not announce it again.
                cat.since = max(0, Int((Date().timeIntervalSince1970 - s.updated) * 10))
                cat.pid = s.pid
                // A compaction from before the cat came in gets no hairball.
                cat.compacted = s.compacted
                cats[s.session_id] = cat
            }
        }
        for cat in cats.values where !ids.contains(cat.id) && !cat.leaving {
            cat.leaving = true; cat.entering = false; cat.actions = []
        }
    }

    private func setState(_ cat: Cat, _ s: SessionState) {
        let wasSleeping = cat.sleeping
        cat.state = s
        cat.sleeping = false
        cat.announced = false
        cat.since = 0
        guard !cat.entering else { return }
        // A hairball that is on its way comes out first: a turn often ends a moment after a compaction.
        let coughing = cat.actions.contains { if case .hold(.hairball, _) = $0 { return true } else { return false } }
        if !coughing { cat.actions = wasSleeping ? [.hold(.blink, 3), .hold(.sit, 4)] : [] }
    }

    func tick() {
        for cat in cats.values { step(cat) }
        cats = cats.filter { !($0.value.leaving && $0.value.x > width + 80) }
    }

    // Walks one step. Returns true on arrival.
    private func walk(_ cat: Cat, to tx: Double) -> Bool {
        let d = tx - cat.x
        if abs(d) <= Stage.speed { cat.x = tx; return true }
        cat.x += d > 0 ? Stage.speed : -Stage.speed
        cat.flip = d < 0
        cat.walkFrame += 1
        cat.pose = .walk(cat.walkFrame % 4)
        return false
    }

    private func step(_ cat: Cat) {
        cat.age += 1
        cat.atDesk = false
        if cat.leaving { _ = walk(cat, to: width + 200); return }
        if cat.entering {
            if walk(cat, to: slotX(cat.slot)) { cat.entering = false; cat.pose = .sit }
            return
        }
        cat.since += 1
        if cat.actions.isEmpty { cat.actions = plan(cat) }
        switch cat.actions[0] {
        case .hold(let p, let n):
            cat.pose = p
            if n <= 1 { cat.actions.removeFirst() } else { cat.actions[0] = .hold(p, n - 1) }
        case .walkTo(let tx):
            if walk(cat, to: tx) { cat.actions.removeFirst(); cat.pose = .sit }
        case .sleep:
            cat.pose = .sleep((cat.age / 8) % 2)
        case .announce:
            cat.announced = true
            cat.actions.removeFirst()
        case .desk(let p, let scroll):
            cat.pose = p
            cat.flip = false
            cat.atDesk = true
            if scroll { cat.screen += 1 }
            cat.actions.removeFirst()
        }
    }

    // The cat coughs up a hairball: it heaves three times, the hairball comes out and lands at its side,
    // and the cat looks at it for a while.
    private func hairball() -> [Action] {
        [.hold(.hairball(0), 3), .hold(.hairball(1), 2), .hold(.hairball(0), 2), .hold(.hairball(1), 2), .hold(.hairball(0), 2),
         .hold(.hairball(1), 1), .hold(.hairball(2), 4), .hold(.hairball(3), 1),
         .hold(.hairball(4), 12), .hold(.hairball(5), 1), .hold(.hairball(4), 8)]
    }

    private func groomBout() -> [Action] {
        (0..<Int.random(in: 5...8)).flatMap { _ in [Action.hold(.groom(0), 2), .hold(.groom(1), 2)] }
    }

    // A bout of work at the laptop: the cat types with one paw, and the code scrolls up the screen.
    private func work() -> [Action] {
        func frames(_ pose: Pose, _ n: Int, scroll: Bool = false) -> [Action] {
            (0..<n).map { Action.desk(pose, scroll: scroll && $0 == 0) }
        }
        var a: [Action] = []
        // Each key press: the paw comes down on the keyboard, then lifts. A line of code appears every other press.
        for i in 0..<Int.random(in: 4...12) { a += frames(.typing(2), 1, scroll: i % 2 == 0) + frames(.typing(1), 1) }
        switch Int.random(in: 0..<6) {
        case 0: a += frames(.groom(1), Int.random(in: 8...14))                      // It thinks, with a paw at its mouth.
        case 1: a += frames(.typing(0), 3) + frames(.blink, 1) + frames(.sit, 4)      // It looks up, and its tail flicks.
        default: a += frames(.typing(2), Int.random(in: 2...4))                       // It rests the paw on the keys.
        }
        return a
    }

    private func nap(_ cat: Cat) -> [Action] {
        cat.sleeping = true
        return [.sleep]
    }

    // Chooses what the cat does next, from the state of its session.
    // A working cat works in place, so that it shows without drawing the eye. The bubbles are for the states that need the user.
    private func plan(_ cat: Cat) -> [Action] {
        switch cat.state {
        case .idle:
            if cat.sleeping || cat.since > Stage.idleNap { return nap(cat) }
            var a: [Action] = [.hold(.sit, Int.random(in: 20...60)), .hold(.blink, 1)]
            if Int.random(in: 0..<4) == 0 { a += groomBout() }
            return a
        case .working:
            return work()
        case .waiting:
            return [.hold(.meow, 4), .hold(.sit, 3), .hold(.meow, 4), .hold(.sit, 10)]
        case .limited:
            // It waits, awake, so that the hourglass stays over a cat that sits.
            return [.hold(.sit, Int.random(in: 20...60)), .hold(.blink, 1)]
        case .done:
            if cat.sleeping || cat.since > Stage.doneNap { return nap(cat) }
            if !cat.announced { return [.hold(.sit, 3), .hold(.stretch, 16), .hold(.sit, 2), .announce] }
            return [.hold(.sit, Int.random(in: 20...60)), .hold(.blink, 1)]
        }
    }

    private func hovered(_ cat: Cat) -> Bool {
        guard let p = pointer, p.y >= 0, p.y <= Stage.height else { return false }
        return abs(Double(p.x) - cat.x) <= 30
    }

    // The cat that a click belongs to. Clicks arrive only on drawn pixels: a cat, its bubble, its name, or its laptop.
    // A name and a laptop reach further towards the next cat than half the way, so they are asked first.
    // Anything else belongs to the nearest cat. A click on a cat that walks home belongs to nobody.
    func cat(at p: CGPoint) -> Cat? {
        let staying = cats.values.filter { !$0.leaving }
        // The name under the pointer is drawn last, over the other names.
        let names = staying.sorted { hovered($0) && !hovered($1) }
        if let cat = names.first(where: { name($0)?.pill.contains(p) ?? false }) { return cat }
        if let cat = staying.first(where: { laptopRect($0)?.contains(p) ?? false }) { return cat }
        return staying.filter { abs($0.x - Double(p.x)) <= Stage.spacing / 2 }
            .min { abs($0.x - Double(p.x)) < abs($1.x - Double(p.x)) }
    }

    func cat(id: String) -> Cat? { cats[id] }

    // The cat answers a click with a short meow.
    func poke(_ cat: Cat) {
        cat.actions.insert(.hold(.meow, 3), at: 0)
    }

    // The bubble over a cat whose session calls the user, has finished, or waits for a limit to be over.
    private func bubble(_ cat: Cat) -> (kind: Bubble, left: CGFloat, bottom: CGFloat)? {
        guard !cat.entering, !cat.leaving else { return nil }
        let calls = cat.state == .waiting
        let finished = cat.state == .done && cat.announced && !cat.sleeping
        let limited = cat.state == .limited
        guard calls || finished || limited else { return nil }
        let lift: CGFloat = calls && (cat.age / 5) % 2 == 1 ? -3 : 0
        // The sand takes three seconds: above, running, below. It moves slowly, so that it does not draw the eye.
        let sand = [0, 0, 0, 1, 2, 2][(cat.age / 5) % 6]
        return (calls ? .call : limited ? .limit(sand) : .done, CGFloat(cat.x) + 8, ground - 46 + lift)
    }

    // A name in its pill, laid out.
    struct Name {
        let line: CTLine
        let x: CGFloat
        let baseline: CGFloat
        let pill: CGRect
    }

    // The name that a cat shows: over its bubble, or over its head while the pointer is on it, and then in full.
    func name(_ cat: Cat) -> Name? {
        guard !cat.entering, !cat.leaving else { return nil }
        let full = hovered(cat)
        if let b = bubble(cat) {
            return layOut(cat.label, centerX: b.left + 13, baseline: b.bottom - 33 - 6, maxWidth: full ? nil : Stage.labelWidth)
        }
        guard full else { return nil }
        let top = ground - CGFloat(cat.pixels(cat.pose).count) * Stage.scale
        return layOut(cat.label, centerX: CGFloat(cat.x), baseline: top - 8, maxWidth: nil)
    }

    // Where the laptop of a cat is drawn, while the cat is at it.
    func laptopRect(_ cat: Cat) -> CGRect? {
        guard cat.atDesk else { return nil }
        let px = cat.laptop[cat.screen % cat.laptop.count]
        let w = CGFloat(px[0].count) * Stage.scale, h = CGFloat(px.count) * Stage.scale
        return CGRect(x: (CGFloat(cat.x) - 12 * Stage.scale - w / 2).rounded(), y: ground - h, width: w, height: h)
    }

    func draw(_ ctx: CGContext) {
        for cat in cats.values.sorted(by: { $0.x < $1.x }) {
            drawSprite(ctx, cat.pixels(cat.pose), centerX: CGFloat(cat.x), bottom: ground, scale: Stage.scale,
                       flip: cat.flip, anchorCol: headCenter(cat.pose))
            if cat.atDesk {
                drawSprite(ctx, cat.laptop[cat.screen % cat.laptop.count], centerX: CGFloat(cat.x) - 12 * Stage.scale,
                           bottom: ground, scale: Stage.scale)
            }
        }
        // Bubbles and names go in front of the cats. The name under the pointer goes last, in full.
        for cat in cats.values.sorted(by: { !hovered($0) && hovered($1) }) {
            if let b = bubble(cat) { drawBubble(ctx, b.kind, left: b.left, bottom: b.bottom, scale: Stage.scale) }
            if let n = name(cat) { drawName(ctx, n) }
        }
    }

    // Lays out a name in a pill. A name wider than maxWidth is cut short with an ellipsis.
    private func layOut(_ text: String, centerX: CGFloat, baseline: CGFloat, maxWidth: CGFloat?) -> Name {
        let font = CTFontCreateWithName("HiraginoSans-W6" as CFString, 10, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): col(0x3A3540),
        ]
        var line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        if let m = maxWidth, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) > m {
            let dots = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{2026}", attributes: attrs))
            line = CTLineCreateTruncatedLine(line, Double(m), .end, dots) ?? line
        }
        let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        var x = centerX - w / 2
        x = min(max(x, 6), CGFloat(width) - w - 6)
        return Name(line: line, x: x, baseline: baseline, pill: CGRect(x: x - 5, y: baseline - 11, width: w + 10, height: 15))
    }

    private func drawName(_ ctx: CGContext, _ n: Name) {
        ctx.addPath(CGPath(roundedRect: n.pill, cornerWidth: 7.5, cornerHeight: 7.5, transform: nil))
        ctx.setFillColor(col(0xFFFFFF, 0.92)); ctx.fillPath()
        ctx.addPath(CGPath(roundedRect: n.pill, cornerWidth: 7.5, cornerHeight: 7.5, transform: nil))
        ctx.setStrokeColor(col(0x3A3540)); ctx.setLineWidth(1); ctx.strokePath()
        ctx.saveGState()
        ctx.translateBy(x: n.x, y: n.baseline); ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(n.line, ctx)
        ctx.restoreGState()
    }
}

