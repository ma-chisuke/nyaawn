// A transparent window in a strip along the bottom of the screen, above other windows, where the cats are drawn.
// Clicks pass through to the windows below.
import AppKit

final class StageView: NSView {
    let stage: Stage
    init(stage: Stage) {
        self.stage = stage
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        stage.draw(ctx)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let stage = Stage(width: 800)
    var window: NSPanel!
    var view: StageView!
    var timer: Timer?
    var frames = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .statusBar
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = StageView(stage: stage)
        window.contentView = view
        layout()
        window.orderFrontRegardless()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.layout() }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.frame() }
    }

    func layout() {
        guard let screen = NSScreen.main else { return }
        let vf = screen.visibleFrame
        window.setFrame(NSRect(x: vf.minX, y: vf.minY, width: vf.width, height: Stage.height), display: true)
        stage.width = Double(vf.width)
    }

    func frame() {
        frames += 1
        if frames % 5 == 0 { poll() }
        let m = NSEvent.mouseLocation, f = window.frame
        stage.pointer = f.contains(m) ? CGPoint(x: m.x - f.minX, y: f.maxY - m.y) : nil
        stage.tick()
        view.needsDisplay = true
    }

    func poll() { stage.sync(loadSessions(cleanup: true)) }
}

var lockFD: Int32 = -1
let appDelegate = AppDelegate()

func runApp() -> Never {
    try? FileManager.default.createDirectory(at: Paths.sessions, withIntermediateDirectories: true)
    lockFD = open(Paths.base.appendingPathComponent("app.lock").path, O_CREAT | O_RDWR, 0o644)
    if lockFD < 0 || flock(lockFD, LOCK_EX | LOCK_NB) != 0 {
        print("nyaawn is already running.")
        exit(0)
    }
    // The lock file holds the ID of the app, so that `install` can stop it.
    let pid = "\(getpid())\n"
    ftruncate(lockFD, 0)
    _ = pid.withCString { pwrite(lockFD, $0, strlen($0), 0) }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.delegate = appDelegate
    app.run()
    exit(0)
}
