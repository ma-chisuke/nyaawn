// Pixel-art cats. Parts (head, body, tail, legs) are written as rows of characters,
// assembled for each pose, and painted for each coat.
import CoreGraphics
import Foundation

// MARK: - Colors

func col(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) }
    func m(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) }
    return (m(16) << 16) | (m(8) << 8) | m(0)
}

// MARK: - Coats

struct Coat {
    let name: String
    var base: UInt32, shade: UInt32, light: UInt32
    var stripe: UInt32? = nil, patchA: UInt32? = nil, patchB: UInt32? = nil
    var blaze: UInt32? = nil, point: UInt32? = nil, socks: UInt32? = nil, tail: UInt32? = nil
    var eye: UInt32, outline: UInt32, nose: UInt32, inner: UInt32, blush: UInt32? = nil
    var darkFur: Bool = false
}

let allCoats: [Coat] = [
    Coat(name: "Orange tabby", base: 0xF4A85C, shade: 0xD98A45, light: 0xFFF1DD, stripe: 0xD9772F,
         eye: 0x3A2A22, outline: 0x4A2E22, nose: 0xEE8A8A, inner: 0xF6B8B0, blush: 0xF6A0A0),
    Coat(name: "Brown tabby", base: 0xA08060, shade: 0x84684C, light: 0xEFE2CC, stripe: 0x55402C,
         eye: 0x3A2A22, outline: 0x3A2A1E, nose: 0xD98880, inner: 0xE8B0A8, blush: 0xF0A0A0),
    Coat(name: "Calico", base: 0xFFFBF3, shade: 0xE6DCCF, light: 0xFFFDF8, patchA: 0xF2A256, patchB: 0x3F3943,
         tail: 0x3F3943, eye: 0x3A2A22, outline: 0x4A3A34, nose: 0xEE9A9A, inner: 0xF6BDB6, blush: 0xF7B0B0),
    Coat(name: "Black", base: 0x3D3949, shade: 0x2B2834, light: 0x3D3949,
         eye: 0xE9C84A, outline: 0x16141C, nose: 0x7A5F6E, inner: 0x6E5566, darkFur: true),
    Coat(name: "Tuxedo", base: 0x35323E, shade: 0x26232D, light: 0xFFFFFF, blaze: 0xFFFFFF,
         eye: 0xC9D65A, outline: 0x15131A, nose: 0xF0A0A8, inner: 0x6E5566, darkFur: true),
    Coat(name: "Gray tabby", base: 0xA9AEB6, shade: 0x8C9199, light: 0xEEF0F2, stripe: 0x5C6169,
         eye: 0x34343C, outline: 0x363A42, nose: 0xE59AA0, inner: 0xEDB5B8, blush: 0xF2B0B4),
    Coat(name: "White", base: 0xFDFBF7, shade: 0xE2E0E6, light: 0xFFFFFF,
         eye: 0x6FA8DC, outline: 0x5A5560, nose: 0xF2A0A8, inner: 0xF6C0C4, blush: 0xF7B8BC),
    Coat(name: "Orange and white", base: 0xF2A65E, shade: 0xD88A44, light: 0xFFFFFF, stripe: 0xDE8238, blaze: 0xFFFFFF,
         eye: 0x3A2A22, outline: 0x4A2E22, nose: 0xEE8A8A, inner: 0xF6B8B0, blush: 0xF6A0A0),
    Coat(name: "Siamese", base: 0xF3E6CF, shade: 0xDCCBAE, light: 0xFAF3E6, point: 0x5E4436,
         eye: 0x6FA8DC, outline: 0x3E2C24, nose: 0x4A342A, inner: 0x8A6A5A),
    Coat(name: "Tortoiseshell", base: 0x3A2E2C, shade: 0x2A2120, light: 0x3A2E2C, stripe: 0xB86E34,
         patchA: 0xC8783A, patchB: 0x6A4A3A, tail: 0x6A4A3A,
         eye: 0xE0B040, outline: 0x16100E, nose: 0x6A4A4A, inner: 0x7A5A50, darkFur: true),
    Coat(name: "Blue", base: 0x8090A2, shade: 0x687788, light: 0x8090A2,
         eye: 0x9CCB5A, outline: 0x2C3440, nose: 0x8A7080, inner: 0xA08898, darkFur: true),
    Coat(name: "Mitted", base: 0x5C524A, shade: 0x463E38, light: 0xFFFFFF, stripe: 0x3A322C, socks: 0xFFFFFF,
         eye: 0xD8B84A, outline: 0x201A16, nose: 0xE9A0A0, inner: 0x8A6A60, darkFur: true),
    Coat(name: "Brown tabby and white", base: 0xA08060, shade: 0x84684C, light: 0xFFFFFF, stripe: 0x55402C, blaze: 0xFFFFFF,
         eye: 0x3A2A22, outline: 0x3A2A1E, nose: 0xD98880, inner: 0xE8B0A8, blush: 0xF0A0A0),
    Coat(name: "Gray tabby and white", base: 0xA9AEB6, shade: 0x8C9199, light: 0xFFFFFF, stripe: 0x5C6169, blaze: 0xFFFFFF,
         eye: 0x34343C, outline: 0x363A42, nose: 0xE59AA0, inner: 0xEDB5B8, blush: 0xF2B0B4),
    Coat(name: "Piebald", base: 0xFDFBF7, shade: 0xE2E0E6, light: 0xFFFFFF, patchA: 0x302D38, patchB: 0x302D38,
         tail: 0x302D38, eye: 0x3A2A22, outline: 0x3A3640, nose: 0xF0A0A8, inner: 0xF6C0C4, blush: 0xF7B8BC),
    Coat(name: "Cream", base: 0xF3DCAE, shade: 0xDEC08A, light: 0xFFF6E6, stripe: 0xE2B878,
         eye: 0x5A3A28, outline: 0x6A4A30, nose: 0xEE9A9A, inner: 0xF6C4B8, blush: 0xF6B0A8),
    Coat(name: "Silver tabby", base: 0xD2D6DB, shade: 0xB4B9C0, light: 0xEEF0F2, stripe: 0x33363D,
         eye: 0x3E6A2E, outline: 0x30333A, nose: 0xD9909A, inner: 0xE6B4B8, blush: 0xEAB0B6),
    Coat(name: "Dilute calico", base: 0xFFFBF3, shade: 0xE6DCCF, light: 0xFFFDF8, patchA: 0xF2CFA0, patchB: 0xA9AAB8,
         tail: 0xA9AAB8, eye: 0x3A2A22, outline: 0x5A4A44, nose: 0xEE9A9A, inner: 0xF6BDB6, blush: 0xF7B0B0),
    Coat(name: "Abyssinian", base: 0xC98A50, shade: 0xA96E3C, light: 0xE8C9A0,
         eye: 0x3A2A22, outline: 0x4A2E1E, nose: 0xD98070, inner: 0xE8A898),
    Coat(name: "Ragdoll", base: 0xF6EFE4, shade: 0xE0D4C2, light: 0xFFFFFF, point: 0x6A5446, socks: 0xFFFFFF,
         eye: 0x6FA8DC, outline: 0x4A4048, nose: 0x6A5050, inner: 0x9A8A90),
    Coat(name: "Blue and white", base: 0x8090A2, shade: 0x687788, light: 0xFFFFFF, blaze: 0xFFFFFF,
         eye: 0xD8B84A, outline: 0x2C3440, nose: 0xF0A0A8, inner: 0xA08898, darkFur: true),
    Coat(name: "Tortoiseshell and white", base: 0x3A2E2C, shade: 0x2A2120, light: 0xFFFFFF, stripe: 0xB86E34,
         patchA: 0xC8783A, patchB: 0x6A4A3A, blaze: 0xFFFFFF, tail: 0x6A4A3A,
         eye: 0xE0B040, outline: 0x16100E, nose: 0xF0A0A8, inner: 0x7A5A50, darkFur: true),
    Coat(name: "Chocolate", base: 0x6A4A3A, shade: 0x553A2E, light: 0x6A4A3A,
         eye: 0xE8B84A, outline: 0x24160F, nose: 0x8A5A50, inner: 0x9A6A60, darkFur: true),
    Coat(name: "Blue point", base: 0xF2F0EC, shade: 0xDCD8D2, light: 0xFAF8F4, point: 0x7A8296,
         eye: 0x6FA8DC, outline: 0x3E4250, nose: 0x5A5F70, inner: 0x9AA0B0),
]

func coat(_ name: String) -> Coat { allCoats.first { $0.name == name }! }

// MARK: - Parts

enum Ears { case up, fold }
enum Eyes { case round, dot, sleepy, sharp, closed }
enum Mouth { case normal, meow, tongue, yawn }
enum Acc { case none, collar(UInt32), bell(UInt32), bandana(UInt32), ribbon(UInt32), glasses }

let red: UInt32 = 0xD9484A, navy: UInt32 = 0x3E6FC4, green: UInt32 = 0x4FA36A
let pink: UInt32 = 0xEE7FA6, orange: UInt32 = 0xE8A23A

struct Look {
    var coat: Coat
    var ears: Ears = .up
    var eyes: Eyes = .round
    var odd: UInt32? = nil
    var acc: Acc = .none
    var longFur = false
    var maro = false
    var bob = false

    var accColor: UInt32? {
        switch acc {
        case .collar(let c), .bell(let c), .bandana(let c), .ribbon(let c): return c
        case .none, .glasses: return nil
        }
    }

    var neckwear: Bool {
        switch acc {
        case .collar, .bell, .bandana: return true
        default: return false
        }
    }

    var parts: [String] {
        var p: [String] = []
        switch eyes {
        case .dot: p.append("dot eyes")
        case .sleepy: p.append("sleepy eyes")
        case .sharp: p.append("sharp eyes")
        default: break
        }
        if odd != nil { p.append("odd eyes") }
        if ears == .fold { p.append("folded ears") }
        if longFur { p.append("long fur") }
        if maro { p.append("eyebrow dots") }
        if bob { p.append("bobtail") }
        switch acc {
        case .collar: p.append("collar")
        case .bell: p.append("bell")
        case .bandana: p.append("bandana")
        case .ribbon: p.append("ribbon")
        case .glasses: p.append("glasses")
        case .none: break
        }
        return p
    }
}

func fnv(_ s: String) -> UInt64 {
    var h: UInt64 = 0xcbf29ce484222325
    for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
    return h
}

// Chooses a cat from the working directory, so the same directory always gets the same cat.
func lookFor(key: String) -> Look {
    var h = fnv(key)
    func next(_ n: Int) -> Int {
        h = h &* 6364136223846793005 &+ 1442695040888963407
        return Int((h >> 33) % UInt64(n))
    }
    var look = Look(coat: allCoats[next(allCoats.count)])
    let e = next(10)
    look.eyes = e < 5 ? .round : (e < 7 ? .sharp : (e < 9 ? .dot : .sleepy))
    if look.coat.name == "White" && next(3) == 0 { look.eyes = .round; look.odd = 0xE9C84A }
    look.ears = next(7) == 0 ? .fold : .up
    look.longFur = next(5) == 0
    look.maro = next(10) == 0
    look.bob = next(7) == 0
    let colors = [red, navy, green, pink, orange]
    let c = colors[next(colors.count)]
    switch next(12) {
    case 0, 1: look.acc = .collar(c)
    case 2, 3: look.acc = .bell(c)
    case 4: look.acc = .bandana(c)
    case 5: look.acc = .ribbon(c)
    case 6: look.acc = .glasses
    default: break
    }
    return look
}

// MARK: - Assembly

// Characters: . transparent / O line / B fur / D far legs, shade / L chest, belly / J muzzle
//   W tuxedo blaze / S stripes / A X left and right ear / P Q face patches / p q body patches
//   F f near and far paws / T tail / Z tail stripes / E e left and right eye / H eye highlight
//   V eyelid / N nose / I inner ear / K cheek / M mouth / U tongue / m eyebrow dots
//   C collar / G bell / Y bandana, ribbon / y ribbon knot / g glasses / z sleep mark
//   t d laptop frame and keyboard / s screen / a b c lines of code
typealias Grid = [[Character]]

func blank(_ w: Int, _ h: Int) -> Grid { Grid(repeating: [Character](repeating: ".", count: w), count: h) }

// Turns the cells of other parts that touch the placed part into lines: the outline of a part in front.
func occlude(_ g: inout Grid, _ placed: Set<Int>) {
    let w = g[0].count, h = g.count
    for idx in placed {
        let x = idx % w, y = idx / w
        for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
            let nx = x + dx, ny = y + dy
            guard nx >= 0, ny >= 0, nx < w, ny < h, !placed.contains(ny * w + nx) else { continue }
            if !".CGOYyzg".contains(g[ny][nx]) { g[ny][nx] = "O" }
        }
    }
}

func stamp(_ g: inout Grid, _ part: [String], x: Int, y: Int, occluding: Bool = false) {
    let w = g[0].count, h = g.count
    var placed = Set<Int>()
    for (py, row) in part.enumerated() {
        for (px, ch) in row.enumerated() where ch != "." {
            let gx = x + px, gy = y + py
            guard gx >= 0, gy >= 0, gx < w, gy < h else { continue }
            g[gy][gx] = ch
            placed.insert(gy * w + gx)
        }
    }
    if occluding { occlude(&g, placed) }
}

func put(_ g: inout Grid, _ cells: [(Int, Int, Character)], occluding: Bool = false) {
    let w = g[0].count, h = g.count
    var placed = Set<Int>()
    for (x, y, ch) in cells where x >= 0 && y >= 0 && x < w && y < h {
        g[y][x] = ch
        placed.insert(y * w + x)
    }
    if occluding { occlude(&g, placed) }
}

func putTail(_ g: inout Grid, _ look: Look, _ pts: [(Int, Int)], stripes: Set<Int>, bobKeep: Int, occluding: Bool = false) {
    let use = look.bob ? Array(pts.prefix(bobKeep)) : pts
    put(&g, use.enumerated().map { i, p in (p.0, p.1, stripes.contains(i) ? "Z" : "T") }, occluding: occluding)
}

let headBase = [
    ".A..........X.",
    ".AI........IX.",
    ".AIIA....XIIX.",
    ".PPPPBSSBQQQQ.",
    "PPPPBBBBBBBQQQ",
    "BBBHEBWWBHEBBB",
    "SBBEEWWWWEEBBS",
    "BBKWWWNNWWWKBB",
    ".BJJJJMMJJJJB.",
    "..BJJMJJMJJB..",
]

// The head: 16 wide, with one spare column on each side for the cheek tufts of long fur.
func makeHead(_ look: Look, eyes: Eyes? = nil, mouth: Mouth = .normal) -> [String] {
    var g: Grid = headBase.map { ["."] + Array($0) + ["."] }
    func set(_ x: Int, _ y: Int, _ ch: Character) { g[y][x + 1] = ch }
    func get(_ x: Int, _ y: Int) -> Character { g[y][x + 1] }
    func setRow(_ y: Int, _ s: String) { for (i, ch) in s.enumerated() { set(i, y, ch) } }

    if look.ears == .fold {
        setRow(0, "..............")
        setRow(1, "..............")
        setRow(2, "..AA......XX..")
    }
    let style = eyes ?? look.eyes
    let left: [String]
    switch style {
    case .round: left = ["HE", "EE"]
    case .dot: left = ["fE", "fE"]
    case .sleepy: left = ["VV", "EE"]
    case .sharp: left = ["Ef", "EE"]
    case .closed: left = ["ff", "VV"]
    }
    let right = style == .round ? left : left.map { String($0.reversed()) }
    for (r, row) in left.enumerated() {
        for (c, ch) in row.enumerated() { set(3 + c, 5 + r, ch == "f" ? "B" : ch) }
    }
    for (r, row) in right.enumerated() {
        for (c, ch) in row.enumerated() { set(9 + c, 5 + r, ch == "f" ? "B" : (ch == "E" ? "e" : ch)) }
    }
    switch mouth {
    case .normal: break
    case .meow:
        setRow(8, ".BJJJMMMMJJJB.")
        setRow(9, "..BJJMUUMJJB..")
    case .tongue:
        setRow(9, "..BJJMUUMJJB..")
    case .yawn:
        setRow(8, ".BJJMMMMMMJJB.")
        setRow(9, "..BJMUUUUMJB..")
    }
    if look.maro { set(4, 4, "m"); set(9, 4, "m") }
    if look.longFur {
        for y in [5, 7] {
            set(-1, y, get(0, y) == "S" ? "S" : get(0, y))
            set(14, y, get(13, y) == "S" ? "S" : get(13, y))
        }
        set(0, 8, "B"); set(13, 8, "B"); set(1, 9, "B"); set(12, 9, "B")
    }
    switch look.acc {
    case .glasses:
        for (x, y) in [(2, 5), (2, 6), (5, 5), (5, 6), (3, 4), (4, 4), (3, 7), (4, 7),
                       (8, 5), (8, 6), (11, 5), (11, 6), (9, 4), (10, 4), (9, 7), (10, 7), (6, 5), (7, 5)] {
            set(x, y, "g")
        }
    case .ribbon:
        for (x, y) in [(2, 2), (4, 2), (2, 3), (4, 3), (2, 4), (4, 4)] { set(x, y, "Y") }
        set(3, 3, "y")
    default: break
    }
    return g.map { String($0) }
}

func legCells(x: Int, slant: Int, top: Int, bottom: Int, near: Bool) -> [(Int, Int, Character)] {
    var cells: [(Int, Int, Character)] = []
    for y in top...bottom {
        let last = y == bottom
        let lx = x + (last ? slant : 0)
        let ch: Character = near ? (last ? "F" : "B") : (last ? "f" : "D")
        cells.append((lx, y, ch)); cells.append((lx + 1, y, ch))
    }
    return cells
}

// MARK: - Poses

enum Pose: Hashable { case sit, blink, meow, walk(Int), sleep(Int), stretch, groom(Int), bristle, typing(Int), hairball(Int) }

// The column of the face's center. Sprites are placed by this column, so the face stays put when the pose changes.
func headCenter(_ pose: Pose) -> CGFloat {
    switch pose {
    case .sit, .blink, .meow, .groom, .stretch: return 9
    case .walk: return 17
    case .sleep: return 15
    case .bristle: return 20
    case .typing: return 12
    case .hairball: return 13
    }
}

func sitBody(raisedPaw: Bool) -> [String] {
    [
        ".....CCCCCCCC.....",
        "....BBLLLLLLqB....",
        "....BBLLLLLLqB....",
        "...ppBLLLLLLBqq...",
        "...SBBLLLLLLBBS...",
        raisedPaw ? "...BBLLLLOFFFB...." : "...BBFFFOOFFFB....",
    ]
}

func neckwear(_ g: inout Grid, _ look: Look, collarCells: [(Int, Int)], bell: [(Int, Int)], bandana: [(Int, Int)]) {
    switch look.acc {
    case .bell: put(&g, bell.map { ($0.0, $0.1, "G") })
    case .bandana: put(&g, bandana.map { ($0.0, $0.1, "Y") })
    case .collar: break
    default:
        // Long fur gets a ruff around the neck.
        if look.longFur { put(&g, collarCells.map { ($0.0, $0.1, "L") }) }
    }
}

let walkBody = [
    "....BBSBSqqq...",
    "...ppBSBSqqBB..",
    "...ppBSBSBBBBB.",
    "...pBBBBBBBBCCC",
    "...BBLLLLLLLLLB",
]

let sleepBody = [
    "....BBBB.......",
    "....BSBSB......",
    "...pBSBSBB.....",
    "..ppBBBBBBB....",
    "..pBBBBBBBBq...",
    ".BBBBBBBBBqq...",
    ".BBBBBBBBBBB...",
    ".BBBBBBBBBBBB..",
    ".BBBBBBBBBBBBB.",
]

// Stretch: the cat sits up tall and yawns wide.
let stretchBody = [
    ".....CCCCCCCC.....",
    "....BBLLLLLLqB....",
    "....BBLLLLLLqB....",
    "....BBLLLLLLqB....",
    "...ppBLLLLLLBqq...",
    "...SBBLLLLLLBBS...",
    "...BBFFFOOFFFB....",
]

let bristleBody = [
    ".....B.B.B.....",
    "....BBBBBBB....",
    "...BBSBSBSBB...",
    "..pBSBSBSBBBB..",
    "..ppBBBBBBBBBq.",
    "..pBBBBBBBBBqq.",
    "..BBB.....BBBB.",
    "..BBB......BBB.",
    "..BBB......BBB.",
    "..BBB..........",
    "..BBB..........",
    "..BBB..........",
    "..BBB..........",
    "..FFF..........",
]

// The hairball: a small wet lump of the cat's own fur, a little darker than the coat so that it shows next to the cat.
let hairballRows = [
    "hjh",
    "jhh",
]

// The laptop that a cat types on while its session works. It stands on the cat's left, with the screen toward the viewer.
// The stage draws it apart from the cat. The lines of code scroll: `screen` is the number of the top line.
let codeLines = ["aa...", ".bbb.", ".c.a.", "aaa..", ".bb..", ".cc.b", "a....", ".aab."]

func laptopPixels(_ look: Look, screen: Int) -> Pixels {
    var g: Grid = [
        "............",
        ".ttttttt....",
        ".tssssst....",
        ".tssssst....",
        ".tssssst....",
        ".tssssst....",
        ".ttttttt....",
        ".dddddddddd.",
        "............",
    ].map { Array($0) }
    for row in 0..<4 {
        for (i, ch) in codeLines[(screen + row) % codeLines.count].enumerated() where ch != "." { g[2 + row][2 + i] = ch }
    }
    return render(g, look)
}

func sitCollar() -> [(Int, Int)] { (4...13).map { ($0, 11) } }
func sitBandana() -> [(Int, Int)] {
    (5...12).map { ($0, 11) } + (6...11).map { ($0, 12) } + (7...10).map { ($0, 13) } + (8...9).map { ($0, 14) }
}

// `mirrored` says that the sprite will be drawn flipped, for a cat that faces the other way.
// What must read the same either way, the "z" of a sleeping cat, is then built the other way round.
func build(_ look: Look, _ pose: Pose, mirrored: Bool = false) -> Grid {
    switch pose {
    case .sit, .blink, .meow:
        var g = blank(18, 18)
        stamp(&g, sitBody(raisedPaw: false), x: 0, y: 11)
        putTail(&g, look, [(14, 16), (15, 16), (16, 16), (16, 15), (16, 14)], stripes: [4], bobKeep: 2)
        stamp(&g, makeHead(look, eyes: pose == .blink ? .closed : nil, mouth: pose == .meow ? .meow : .normal),
              x: 1, y: 1, occluding: true)
        neckwear(&g, look, collarCells: sitCollar(), bell: [(8, 12), (9, 12)], bandana: sitBandana())
        return g

    case .groom(let f):
        var g = blank(18, 18)
        stamp(&g, sitBody(raisedPaw: true), x: 0, y: 11)
        putTail(&g, look, [(14, 16), (15, 16), (16, 16), (16, 15), (16, 14)], stripes: [4], bobKeep: 2)
        stamp(&g, makeHead(look, eyes: .closed, mouth: f == 0 ? .tongue : .normal), x: 1, y: 1, occluding: true)
        neckwear(&g, look, collarCells: sitCollar(), bell: [(8, 12), (9, 12)], bandana: sitBandana())
        var paw: [(Int, Int, Character)] = []
        for y in (f == 0 ? 9 : 8)...11 { paw.append((6, y, "F")); paw.append((7, y, "F")) }
        put(&g, paw, occluding: true)
        return g

    case .walk(let f):
        var g = blank(25, 16)
        let bob = f % 2 == 1 ? -1 : 0
        let y0 = 8 + bob
        stamp(&g, walkBody, x: 0, y: y0)
        let tail = (f / 2) % 2 == 0
            ? [(3, 0), (2, -1), (2, -2), (1, -3), (1, -4), (2, -5)]
            : [(3, 0), (3, -1), (2, -2), (2, -3), (2, -4), (3, -5)]
        putTail(&g, look, tail.map { ($0.0, y0 + $0.1) }, stripes: [2, 4], bobKeep: 2)
        let legs: [(Int, Int, Bool)]
        switch f % 4 {
        case 0: legs = [(5, 1, false), (10, -1, false), (3, -1, true), (12, 1, true)]
        case 1: legs = [(5, 0, false), (12, 0, false), (4, 0, true), (11, 0, true)]
        case 2: legs = [(3, -1, false), (12, 1, false), (5, 1, true), (10, -1, true)]
        default: legs = [(4, 0, false), (11, 0, false), (5, 0, true), (12, 0, true)]
        }
        for (x, s, near) in legs { put(&g, legCells(x: x, slant: s, top: y0 + 5, bottom: 14, near: near)) }
        stamp(&g, makeHead(look), x: 9, y: 1 + bob, occluding: true)
        neckwear(&g, look, collarCells: [(12, y0 + 3), (13, y0 + 3), (14, y0 + 3)], bell: [(13, y0 + 4)],
                 bandana: [(12, y0 + 3), (13, y0 + 3), (14, y0 + 3), (15, y0 + 3), (13, y0 + 4), (14, y0 + 4), (15, y0 + 4)])
        return g

    case .sleep(let f):
        var g = blank(26, 14)
        stamp(&g, f == 1 ? sleepBody : Array(sleepBody.dropFirst()), x: 0, y: f == 1 ? 3 : 4)
        stamp(&g, makeHead(look, eyes: .closed), x: 7, y: 2, occluding: true)
        let tail = (2...16).map { ($0, 12) }
        putTail(&g, look, tail, stripes: Set(stride(from: 2, to: 15, by: 3)), bobKeep: 3, occluding: true)
        stamp(&g, mirrored ? ["zzzz", ".z..", "..z.", "zzzz"] : ["zzzz", "..z.", ".z..", "zzzz"], x: f == 0 ? 21 : 22, y: f == 0 ? 1 : 0)
        return g

    case .stretch:
        var g = blank(18, 19)
        stamp(&g, stretchBody, x: 0, y: 11)
        putTail(&g, look, [(14, 17), (15, 17), (16, 17), (16, 16), (16, 15)], stripes: [4], bobKeep: 2)
        stamp(&g, makeHead(look, eyes: .closed, mouth: .yawn), x: 1, y: 1, occluding: true)
        neckwear(&g, look, collarCells: sitCollar(), bell: [(8, 12), (9, 12)], bandana: sitBandana())
        return g

    case .typing(let f):
        // The cat at its laptop, which stands on its left. Frame 0: it looks up, with a flick of the tail.
        // 1: the paw is up. 2: the paw is down on the keys.
        var g = blank(21, 18)
        let ox = 3
        func at(_ p: [(Int, Int)]) -> [(Int, Int)] { p.map { ($0.0 + ox, $0.1) } }
        stamp(&g, sitBody(raisedPaw: f != 0), x: ox, y: 11)
        let tail = f == 2 ? [(14, 16), (15, 16), (16, 16), (16, 15), (16, 14)] : [(14, 16), (15, 16), (16, 16), (17, 15), (17, 14)]
        putTail(&g, look, at(tail), stripes: [4], bobKeep: 2)
        stamp(&g, makeHead(look), x: ox + 1, y: 1, occluding: true)
        neckwear(&g, look, collarCells: at(sitCollar()), bell: at([(8, 12), (9, 12)]), bandana: at(sitBandana()))
        if f == 1 {
            put(&g, at([(1, 11), (2, 11), (1, 12), (2, 12), (3, 12), (3, 13)]).map { ($0.0, $0.1, "F") }, occluding: true)
        } else if f == 2 {
            put(&g, at([(0, 14), (1, 14), (2, 14), (0, 15), (1, 15), (2, 15)]).map { ($0.0, $0.1, "F") }, occluding: true)
        }
        return g

    case .hairball(let f):
        // The cat coughs up a hairball, after its session has compacted its context.
        // 0: it gulps. 1: it heaves, with the head down and the mouth open. 2: the hairball comes out, in front of its chest.
        // 3: the hairball flies off to the left. 4: the cat sits, with the hairball on the ground at its left.
        // 5: the same, with a blink.
        var g = blank(22, 18)
        let ox = 4
        func at(_ p: [(Int, Int)]) -> [(Int, Int)] { p.map { ($0.0 + ox, $0.1) } }
        func neck() { neckwear(&g, look, collarCells: at(sitCollar()), bell: at([(8, 12), (9, 12)]), bandana: at(sitBandana())) }
        stamp(&g, sitBody(raisedPaw: false), x: ox, y: 11)
        putTail(&g, look, at([(14, 16), (15, 16), (16, 16), (16, 15), (16, 14)]), stripes: [4], bobKeep: 2)
        let head: [String]
        switch f {
        case 0, 5: head = makeHead(look, eyes: .closed)
        case 1, 3: head = makeHead(look, eyes: .closed, mouth: .meow)
        case 2: head = makeHead(look, eyes: .closed, mouth: .yawn)
        default: head = makeHead(look)
        }
        // In a heave the head drops by two pixels, onto the chest, and covers the collar.
        let low = f == 1 || f == 2
        if low { neck() }
        stamp(&g, head, x: ox + 1, y: low ? 3 : 1, occluding: true)
        if !low { neck() }
        switch f {
        case 2: stamp(&g, hairballRows, x: ox + 7, y: 13, occluding: true)
        case 3: stamp(&g, hairballRows, x: 2, y: 12, occluding: true)
        case 4, 5: stamp(&g, hairballRows, x: 1, y: 15, occluding: true)
        default: break
        }
        return g

    case .bristle:
        var g = blank(28, 17)
        stamp(&g, bristleBody, x: 2, y: 2)
        putTail(&g, look, [(3, 6), (3, 5), (2, 5), (3, 4), (2, 4), (1, 4), (3, 3), (2, 3), (1, 2), (2, 2), (3, 2), (2, 1)],
                stripes: [4, 8], bobKeep: 3)
        put(&g, legCells(x: 18, slant: 0, top: 13, bottom: 15, near: false))
        put(&g, legCells(x: 15, slant: 0, top: 13, bottom: 15, near: true))
        stamp(&g, makeHead(look, eyes: .round, mouth: .meow), x: 12, y: 3, occluding: true)
        return g
    }
}

// MARK: - Painting

let gold: UInt32 = 0xF5C842

func paint(_ ch: Character, _ look: Look) -> UInt32 {
    let c = look.coat
    let paw = c.socks ?? c.point ?? c.light
    let tail = c.point ?? c.tail ?? c.base
    switch ch {
    case "O": return c.outline
    case "M": return c.darkFur ? c.outline : mix(c.outline, c.light, 0.3)
    case "V": return c.darkFur ? mix(c.base, 0xFFFFFF, 0.45) : c.outline
    case "B": return c.base
    case "D": return c.shade
    case "L": return c.light
    case "J": return c.point ?? c.light
    case "W": return c.blaze ?? c.point ?? c.base
    case "S": return c.stripe ?? c.base
    case "A": return c.point ?? c.patchA ?? c.base
    case "X": return c.point ?? c.patchB ?? c.base
    case "P", "p": return c.patchA ?? c.base
    case "Q", "q": return c.patchB ?? c.base
    case "F": return paw
    case "f": return mix(paw, c.outline, 0.22)
    case "T": return tail
    case "Z": return c.stripe ?? tail
    case "E": return c.eye
    case "e": return look.odd ?? c.eye
    case "H": return 0xFFFFFF
    case "N": return c.nose
    case "I": return c.inner
    case "K": return c.blush ?? c.base
    case "U": return 0xF07A8C
    case "m": return c.darkFur ? mix(c.base, 0xFFFFFF, 0.55) : mix(c.outline, c.base, 0.3)
    case "C": return look.accColor ?? c.outline
    case "G": return gold
    case "Y": return look.accColor ?? c.outline
    case "y": return mix(look.accColor ?? c.outline, 0x000000, 0.3)
    case "g": return c.darkFur ? 0xE0C060 : 0x2E2A36
    case "z": return 0x8E93B4
    case "t": return 0xC4CAD4
    case "d": return 0x9BA3B1
    case "s": return 0x222A3A
    case "a": return 0x7BD88F
    case "b": return 0x6FB3F2
    case "c": return 0xF2C96B
    case "h": return c.darkFur ? mix(c.base, 0xFFFFFF, 0.32) : mix(c.base, c.outline, 0.35)
    case "j": return c.darkFur ? mix(c.base, 0xFFFFFF, 0.16) : mix(c.base, c.outline, 0.6)
    default: return 0xFF00FF
    }
}

typealias Pixels = [[UInt32?]]

func render(_ g: Grid, _ look: Look) -> Pixels {
    let h = g.count, w = g[0].count
    func solid(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < w && y < h && g[y][x] != "." && g[y][x] != "z"
    }
    var out = Pixels(repeating: [UInt32?](repeating: nil, count: w), count: h)
    for y in 0..<h {
        for x in 0..<w {
            let ch = g[y][x]
            if ch == "." {
                if solid(x - 1, y) || solid(x + 1, y) || solid(x, y - 1) || solid(x, y + 1) {
                    out[y][x] = look.coat.outline
                }
            } else {
                out[y][x] = paint(ch, look)
            }
        }
    }
    return out
}

// Draws with the bottom edge at bottom and the column anchorCol at centerX. y grows downward.
func drawSprite(_ ctx: CGContext, _ px: Pixels, centerX: CGFloat, bottom: CGFloat, scale s: CGFloat,
                flip: Bool = false, anchorCol: CGFloat? = nil) {
    let h = px.count, w = px[0].count
    let a = anchorCol.map { flip ? CGFloat(w) - $0 : $0 } ?? CGFloat(w) / 2
    let x0 = (centerX - a * s).rounded()
    let y0 = bottom - CGFloat(h) * s
    ctx.setShouldAntialias(false)
    for y in 0..<h {
        for x in 0..<w {
            guard let v = px[y][flip ? w - 1 - x : x] else { continue }
            ctx.setFillColor(col(v))
            ctx.fill(CGRect(x: x0 + CGFloat(x) * s, y: y0 + CGFloat(y) * s, width: s, height: s))
        }
    }
    ctx.setShouldAntialias(true)
}

// The bubbles over the head of a cat: "!" when its session waits for the user, a check mark when it has finished,
// and an hourglass when it waits for a limit to be over. The number says where the sand of the hourglass is.
enum Bubble { case call, done, limit(Int) }

let bubbleRows = [
    ".kkkkkkk.",
    "kwwwwwwwk",
    "kwwwrwwwk",
    "kwwwrwwwk",
    "kwwwrwwwk",
    "kwwwwwwwk",
    "kwwwrwwwk",
    "kwwwwwwwk",
    ".kkwkkkk.",
    "..kk.....",
    "..k......",
]

let doneBubbleRows = [
    ".kkkkkkk.",
    "kwwwwwwwk",
    "kwwwwwggk",
    "kwwwwggwk",
    "kggwggwwk",
    "kwggggwwk",
    "kwwggwwwk",
    "kwwwwwwwk",
    ".kkwkkkk.",
    "..kk.....",
    "..k......",
]

// The hourglass: 0, the sand is in the upper half. 1, it runs. 2, it is in the lower half.
func limitBubbleRows(_ sand: Int) -> [String] {
    let upper = sand < 2 ? "a" : "w", lower = sand > 0 ? "a" : "w"
    return [
        ".kkkkkkk.",
        "kwwwwwwwk",
        "kwhhhhhwk",
        "kwwh\(upper)hwwk",
        "kwww\(sand == 1 ? "a" : "h")wwwk",
        "kwwh\(lower)hwwk",
        "kwhhhhhwk",
        "kwwwwwwwk",
        ".kkwkkkk.",
        "..kk.....",
        "..k......",
    ]
}

func drawBubble(_ ctx: CGContext, _ kind: Bubble = .call, left: CGFloat, bottom: CGFloat, scale s: CGFloat) {
    let rows: [String]
    switch kind {
    case .call: rows = bubbleRows
    case .done: rows = doneBubbleRows
    case .limit(let sand): rows = limitBubbleRows(sand)
    }
    let y0 = bottom - CGFloat(rows.count) * s
    ctx.setShouldAntialias(false)
    for (y, row) in rows.enumerated() {
        for (x, ch) in row.enumerated() {
            let v: UInt32
            switch ch {
            case "k": v = 0x3A3540
            case "w": v = 0xFFFFFF
            case "r": v = 0xE0533C
            case "g": v = 0x3E9E5F
            case "h": v = 0x3A3540
            case "a": v = 0xE0A030
            default: continue
            }
            ctx.setFillColor(col(v))
            ctx.fill(CGRect(x: left + CGFloat(x) * s, y: y0 + CGFloat(y) * s, width: s, height: s))
        }
    }
    ctx.setShouldAntialias(true)
}
