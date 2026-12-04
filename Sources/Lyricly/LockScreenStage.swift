import SwiftUI
import AppKit

/// Puts a window where the lock screen is. macOS keeps every ordinary window underneath the lock screen.
/// The one place above it is a space the system itself uses there, and it is reached through an
/// interface Apple does not document. It is looked up at run time: if a future macOS takes it away,
/// nothing is called and Lyricly simply stays off the lock screen.
enum LockScreenSpace {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> UInt64
    private typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Int32
    private typealias Add = @convention(c) (Int32, UInt64, CFArray, Int32) -> Void

    @MainActor private static var space: UInt64?

    /// True when the interface is there at all.
    static var isAvailable: Bool { symbols() != nil }

    private static func symbols() -> (Connection, Create, SetLevel, Show, Add)? {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight", RTLD_NOW),
              let connection = dlsym(handle, "SLSMainConnectionID"), let create = dlsym(handle, "SLSSpaceCreate"),
              let level = dlsym(handle, "SLSSpaceSetAbsoluteLevel"), let show = dlsym(handle, "SLSShowSpaces"),
              let add = dlsym(handle, "SLSSpaceAddWindowsAndRemoveFromSpaces") else { return nil }
        return (unsafeBitCast(connection, to: Connection.self), unsafeBitCast(create, to: Create.self), unsafeBitCast(level, to: SetLevel.self),
                unsafeBitCast(show, to: Show.self), unsafeBitCast(add, to: Add.self))
    }

    /// Moves a window into the space above the lock screen. False if it could not be done.
    @MainActor static func lift(_ window: NSWindow) -> Bool {
        guard let (connection, create, setLevel, show, add) = symbols() else { return false }
        let link = connection()
        let id: UInt64
        if let space { id = space } else {
            id = create(link, 1, 0)
            guard id != 0 else { return false }
            // 400 is where the system puts what it shows over a locked screen.
            _ = setLevel(link, id, 400)
            _ = show(link, [NSNumber(value: id)] as CFArray)
            space = id
        }
        add(link, id, [NSNumber(value: window.windowNumber)] as CFArray, 7)
        return true
    }
}

/// A window that takes clicks without Lyricly having to be the active app, which it cannot be while locked.
private final class LockPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Lyrics on the lock screen. When the Mac locks with music on, a window is raised over the lock screen
/// with what is playing; clicking the cover opens the lyric animation and clicking it again puts it
/// away. The first key pressed, the Unlock button, or the Mac unlocking takes the window away, so the
/// password field is never out of reach.
@MainActor final class LockScreenController {
    static let shared = LockScreenController()
    static let settingKey = "lockScreenLyrics"

    private weak var player: LyricPlayer?
    private var panel: NSPanel?
    private var watch: Timer?
    private var raisedAt = Date()
    private var isPreview = false
    /// Whether the main window was showing the Now Playing card before the lock view borrowed that setting.
    private var stageWasMinimised: Bool?

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: Self.settingKey) }

    func start(player: LyricPlayer) {
        guard self.player == nil else { return }
        self.player = player
        let centre = DistributedNotificationCenter.default()
        centre.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.screenLocked() }
        }
        centre.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.dismiss() }
        }
    }

    private func screenLocked() {
        guard isEnabled, let player, player.isPlaying else { return }
        raise(over: true)
    }

    /// The same window without locking anything, to see it and try its buttons.
    func preview() { raise(over: false) }

    private func raise(over lockScreen: Bool) {
        guard panel == nil, let player, let screen = NSScreen.main else { return }
        // It opens as the card: the animation is one click on the cover away. The main window shares this
        // setting, so what it was is kept and put back when the lock view goes.
        let wasMinimised = UserDefaults.standard.bool(forKey: "stageMinimised")
        UserDefaults.standard.set(true, forKey: "stageMinimised")
        let panel = LockPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = lockScreen ? NSWindow.Level(rawValue: Int(CGShieldingWindowLevel())) : .floating
        panel.canBecomeVisibleWithoutLogin = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = true
        panel.backgroundColor = .black
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = NSHostingView(rootView: LockScreenView(isPreview: !lockScreen, dismiss: { [weak self] in self?.dismiss() }).environmentObject(player))
        panel.setFrame(screen.frame, display: true)
        panel.orderFrontRegardless()
        if lockScreen, !LockScreenSpace.lift(panel) {
            panel.close()
            UserDefaults.standard.set(wasMinimised, forKey: "stageMinimised")
            return
        }
        stageWasMinimised = wasMinimised
        self.panel = panel
        isPreview = !lockScreen
        raisedAt = Date()
        // Typing means the listener wants the password field. A key pressed after the window went up
        // takes it straight down; the key itself still goes to the lock screen.
        watch = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
            Task { @MainActor in
                guard let self, self.panel != nil else { return }
                if sinceKey < Date().timeIntervalSince(self.raisedAt) - 0.4 { self.dismiss() }
            }
        }
    }

    func dismiss() {
        watch?.invalidate()
        watch = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
        if let stageWasMinimised {
            UserDefaults.standard.set(stageWasMinimised, forKey: "stageMinimised")
            self.stageWasMinimised = nil
        }
    }
}

/// What the lock screen shows: the stage, a clock, and a way out.
struct LockScreenView: View {
    let isPreview: Bool
    let dismiss: () -> Void
    @State private var hovered = false

    var body: some View {
        ZStack {
            PerformanceStage(showsTrackIdentity: false, showsCornerButton: true, showsClock: true)
            Button(action: dismiss) {
                HStack(spacing: 7) {
                    Image(systemName: isPreview ? "xmark" : "lock.open.fill").font(.system(size: 11, weight: .semibold))
                    Text(isPreview ? "Close Preview" : "Unlock").font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).frame(height: 34)
                .background(Color.black.opacity(hovered ? 0.55 : 0.36), in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { hovered = $0 }
            .help(isPreview ? "Close this preview (or press any key)" : "Show the Mac's own lock screen to sign in (or press any key)")
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}

/// The date and the time as the Mac itself shows them on its lock screen: the system's own typeface, and
/// the listener's own settings. The order of day and month follows their region, and the hour follows
/// their choice of a 12 or 24-hour clock, with no AM or PM, as the system's lock screen has it.
struct LockClock: View {
    let height: CGFloat
    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { timeline in
            VStack(spacing: -height * 0.006) {
                Text(timeline.date, format: Date.FormatStyle(locale: .autoupdatingCurrent).weekday(.abbreviated).day().month(.abbreviated))
                    .font(.system(size: max(13, height * 0.027), weight: .semibold))
                    .foregroundStyle(.white.opacity(0.86))
                Text(timeline.date, format: Date.FormatStyle(locale: .autoupdatingCurrent).hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: max(36, height * 0.108), weight: .semibold))
                    .foregroundStyle(.white.opacity(0.94))
            }
            .shadow(color: .black.opacity(0.30), radius: 10, y: 2)
        }
        .accessibilityElement(children: .combine)
    }
}
