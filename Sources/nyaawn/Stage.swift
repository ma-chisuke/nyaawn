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
    // One frame of play: the pose, and where the ball of yarn is, in pixels of the art.
    // The ball's center is `away` pixels to the left of the cat's, and `lift` pixels above the ground.
    case toy(Pose, away: Int, lift: Int)
}

final class Cat {
    let id: String
    let look: Look
    let label: String
    var slot: Int
    var x: Double
    var state: SessionState
    var flash: Double?
    var entering = true
    var leaving = false
    var sleeping = false
    var announced = false
    var toy: (away: Int, lift: Int)?
    // Frames since the session entered its state.
    var since = 0
    var actions: [Action] = []
    var pose: Pose = .walk(0)
    var flip = true
    var walkFrame = 0
    var age = 0
    private var cache: [Pose: Pixels] = [:]
    private(set) lazy var yarn = [yarnPixels(look, turn: 0), yarnPixels(look, turn: 1)]

    init(id: String, look: Look, label: String, slot: Int, x: Double, state: SessionState, flash: Double?) {
        self.id = id; self.look = look; self.label = label; self.slot = slot; self.x = x
        self.state = state; self.flash = flash
    }

    func pixels(_ p: Pose) -> Pixels {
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
    static let spacing = 84.0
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
                if cat.state != s.state { setState(cat, s.state) }
                if let f = s.flash, f != cat.flash {
                    cat.flash = f
                    if !cat.entering { cat.sleeping = false; cat.actions = [.hold(.bristle, 12), .hold(.sit, 4)] }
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
        cat.actions = wasSleeping ? [.hold(.blink, 3), .hold(.sit, 4)] : []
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
        cat.toy = nil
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
        case .toy(let p, let away, let lift):
            cat.pose = p
            cat.flip = false
            cat.toy = (away, lift)
            cat.actions.removeFirst()
        }
    }

    private func groomBout() -> [Action] {
        (0..<Int.random(in: 5...8)).flatMap { _ in [Action.hold(.groom(0), 2), .hold(.groom(1), 2)] }
    }

    // A bout of play with the ball of yarn. The ball stays on the cat's left, clear of the next cat.
    private func play() -> [Action] {
        let rest = 11
        func frames(_ pose: Pose, _ away: Int, _ lift: Int = 0, _ n: Int = 1) -> [Action] {
            Array(repeating: Action.toy(pose, away: away, lift: lift), count: n)
        }
        // The cat watches the ball, and its tail flicks.
        func watch(_ n: Int) -> [Action] {
            (0..<n).flatMap { i in frames(i % 2 == 0 ? .sit : .play(0), rest, 0, 3) }
        }
        switch Int.random(in: 0..<10) {
        case 0..<4:
            // It bats the ball away, and the ball rolls out and back.
            var a = frames(.play(1), rest, 0, 2)
            for away in [13, 15, 16, 16] { a += frames(.play(2), away) }
            for away in [15, 14, 12] { a += frames(.play(0), away) }
            return a + watch(Int.random(in: 1...2))
        case 4..<8:
            // It tosses the ball up and catches it, once to three times.
            let up = Bool.random() ? [3, 6, 8, 9, 8, 6, 3] : [4, 8, 11, 13, 14, 13, 11, 8, 4]
            var a: [Action] = []
            for _ in 0..<Int.random(in: 1...3) {
                a += frames(.play(1), rest, 0, 1)
                for (i, lift) in up.enumerated() { a += frames(i == 0 || i == up.count - 1 ? .play(1) : .play(0), rest, lift) }
            }
            return a + frames(.play(1), rest, 0, 1) + watch(1)
        default:
            return watch(Int.random(in: 2...4)) + frames(.blink, rest, 0, 1)
        }
    }

    private func nap(_ cat: Cat) -> [Action] {
        cat.sleeping = true
        return [.sleep]
    }

    // Chooses what the cat does next, from the state of its session.
    // A working cat moves in place, so that it shows without drawing the eye. The bubbles are for the states that need the user.
    private func plan(_ cat: Cat) -> [Action] {
        switch cat.state {
        case .idle:
            if cat.sleeping || cat.since > Stage.idleNap { return nap(cat) }
            var a: [Action] = [.hold(.sit, Int.random(in: 20...60)), .hold(.blink, 1)]
            if Int.random(in: 0..<4) == 0 { a += groomBout() }
            return a
        case .working:
            return play()
        case .waiting:
            return [.hold(.meow, 4), .hold(.sit, 3), .hold(.meow, 4), .hold(.sit, 10)]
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

    func draw(_ ctx: CGContext) {
        for cat in cats.values.sorted(by: { $0.x < $1.x }) {
            drawSprite(ctx, cat.pixels(cat.pose), centerX: CGFloat(cat.x), bottom: ground, scale: Stage.scale,
                       flip: cat.flip, anchorCol: headCenter(cat.pose))
            if let toy = cat.toy {
                drawSprite(ctx, cat.yarn[(toy.away + toy.lift) % 2], centerX: CGFloat(cat.x) - (CGFloat(toy.away) + 0.5) * Stage.scale,
                           bottom: ground - CGFloat(toy.lift) * Stage.scale, scale: Stage.scale)
            }
        }
        // Bubbles and names go in front of the cats. The name under the pointer goes last, in full.
        let shown = cats.values.filter { !$0.entering && !$0.leaving }.sorted { !hovered($0) && hovered($1) }
        for cat in shown {
            let calls = cat.state == .waiting
            let finished = cat.state == .done && cat.announced && !cat.sleeping
            let full = hovered(cat)
            if calls || finished {
                let lift: CGFloat = calls && (cat.age / 5) % 2 == 1 ? -3 : 0
                let left = CGFloat(cat.x) + 8
                let bottom = ground - 46 + lift
                drawBubble(ctx, calls ? .call : .done, left: left, bottom: bottom, scale: Stage.scale)
                drawLabel(ctx, cat.label, centerX: left + 13, baseline: bottom - 33 - 6, maxWidth: full ? nil : Stage.labelWidth)
            } else if full {
                let top = ground - CGFloat(cat.pixels(cat.pose).count) * Stage.scale
                drawLabel(ctx, cat.label, centerX: CGFloat(cat.x), baseline: top - 8, maxWidth: nil)
            }
        }
    }

    // Draws a name in a pill. A name wider than maxWidth is cut short with an ellipsis.
    private func drawLabel(_ ctx: CGContext, _ text: String, centerX: CGFloat, baseline: CGFloat, maxWidth: CGFloat?) {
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
        let pill = CGRect(x: x - 5, y: baseline - 11, width: w + 10, height: 15)
        ctx.addPath(CGPath(roundedRect: pill, cornerWidth: 7.5, cornerHeight: 7.5, transform: nil))
        ctx.setFillColor(col(0xFFFFFF, 0.92)); ctx.fillPath()
        ctx.addPath(CGPath(roundedRect: pill, cornerWidth: 7.5, cornerHeight: 7.5, transform: nil))
        ctx.setStrokeColor(col(0x3A3540)); ctx.setLineWidth(1); ctx.strokePath()
        ctx.saveGState()
        ctx.translateBy(x: x, y: baseline); ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
