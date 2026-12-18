// The cats in the strip at the bottom of the screen. Call tick once a frame (0.1 s), then draw.
import CoreGraphics
import CoreText
import Foundation

enum Action {
    case hold(Pose, Int)
    case walkTo(Double)
    case sleep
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
    var actions: [Action] = []
    var pose: Pose = .walk(0)
    var flip = true
    var walkFrame = 0
    var age = 0
    private var cache: [Pose: Pixels] = [:]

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
    static let spacing = 80.0

    var width: Double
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
                cats[s.session_id] = Cat(id: s.session_id, look: lookFor(key: s.cwd), label: name, slot: slot,
                                         x: width + 40, state: s.state, flash: s.flash)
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
        if cat.leaving { _ = walk(cat, to: width + 200); return }
        if cat.entering {
            if walk(cat, to: slotX(cat.slot)) { cat.entering = false; cat.pose = .sit }
            return
        }
        if cat.actions.isEmpty { cat.actions = plan(cat) }
        switch cat.actions[0] {
        case .hold(let p, let n):
            cat.pose = p
            if n <= 1 { cat.actions.removeFirst() } else { cat.actions[0] = .hold(p, n - 1) }
        case .walkTo(let tx):
            if walk(cat, to: tx) { cat.actions.removeFirst(); cat.pose = .sit }
        case .sleep:
            cat.pose = .sleep((cat.age / 8) % 2)
        }
    }

    private func groomBout() -> [Action] {
        (0..<Int.random(in: 5...8)).flatMap { _ in [Action.hold(.groom(0), 2), .hold(.groom(1), 2)] }
    }

    // Chooses what the cat does next, from the state of its session.
    private func plan(_ cat: Cat) -> [Action] {
        switch cat.state {
        case .idle:
            var a: [Action] = [.hold(.sit, Int.random(in: 20...60)), .hold(.blink, 1)]
            if Int.random(in: 0..<4) == 0 { a += groomBout() }
            return a
        case .working:
            switch Int.random(in: 0..<5) {
            case 0: return groomBout() + [.hold(.sit, 6)]
            case 1:
                let home = slotX(cat.slot)
                let dx = Double(Bool.random() ? -1 : 1) * Double(Int.random(in: 9...20))
                return [.walkTo(home + dx), .hold(.sit, Int.random(in: 6...14)), .walkTo(home), .hold(.sit, 4)]
            default:
                return [.hold(.sit, Int.random(in: 10...30)), .hold(.blink, 1), .hold(.sit, Int.random(in: 4...10))]
            }
        case .waiting:
            return [.hold(.meow, 4), .hold(.sit, 3), .hold(.meow, 4), .hold(.sit, 10)]
        case .done:
            if cat.sleeping { return [.sleep] }
            cat.sleeping = true
            return [.hold(.sit, 3), .hold(.stretch, 16), .hold(.sit, 4), .hold(.blink, 3), .sleep]
        }
    }

    func draw(_ ctx: CGContext) {
        for cat in cats.values.sorted(by: { $0.x < $1.x }) {
            drawSprite(ctx, cat.pixels(cat.pose), centerX: CGFloat(cat.x), bottom: ground, scale: Stage.scale,
                       flip: cat.flip, anchorCol: headCenter(cat.pose))
        }
        // Bubbles and names go in front of the cats.
        for cat in cats.values where cat.state == .waiting && !cat.entering && !cat.leaving {
            let lift: CGFloat = (cat.age / 5) % 2 == 0 ? 0 : -3
            let left = CGFloat(cat.x) + 8
            let bottom = ground - 46 + lift
            drawBubble(ctx, left: left, bottom: bottom, scale: Stage.scale)
            drawLabel(ctx, cat.label, centerX: left + 13, baseline: bottom - 33 - 6)
        }
    }

    private func drawLabel(_ ctx: CGContext, _ text: String, centerX: CGFloat, baseline: CGFloat) {
        let font = CTFontCreateWithName("HiraginoSans-W6" as CFString, 10, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): col(0x3A3540),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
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
