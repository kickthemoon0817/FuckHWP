import SwiftUI
import AppKit

enum WindowSizing {
    static let defaultSize = CGSize(width: 1024, height: 720)
    static let minimumSize = CGSize(width: 860, height: 640)
    static let nudgeAmount: CGFloat = 140
}

final class WindowController: NSObject, ObservableObject {
    private weak var window: NSWindow?
    private var appliedInitialSize = false
    private let widthKey = "viewer.window.width"
    private let heightKey = "viewer.window.height"

    private lazy var delegate = WindowTrackingDelegate { [weak self] window in
        self?.store(size: window.frame.size)
    }

    func attach(window: NSWindow) {
        self.window = window
        window.delegate = delegate
        window.minSize = NSSize(width: WindowSizing.minimumSize.width, height: WindowSizing.minimumSize.height)
        window.isMovableByWindowBackground = true

        if !appliedInitialSize {
            applyStoredSize(to: window)
            appliedInitialSize = true
        }
    }

    func resetSize() {
        guard let window else { return }
        setSize(WindowSizing.defaultSize, for: window, animate: true)
    }

    func adjust(by delta: CGFloat) {
        guard let window else { return }
        let target = CGSize(width: window.frame.width + delta, height: window.frame.height + delta)
        setSize(target, for: window, animate: true)
    }

    private func applyStoredSize(to window: NSWindow) {
        setSize(storedSize(), for: window, animate: false)
    }

    private func storedSize() -> CGSize {
        let width = UserDefaults.standard.double(forKey: widthKey)
        let height = UserDefaults.standard.double(forKey: heightKey)

        if width > 0 && height > 0 {
            return CGSize(width: width, height: height)
        }

        return WindowSizing.defaultSize
    }

    private func store(size: CGSize) {
        UserDefaults.standard.set(size.width, forKey: widthKey)
        UserDefaults.standard.set(size.height, forKey: heightKey)
    }

    private func setSize(_ size: CGSize, for window: NSWindow, animate: Bool) {
        let clamped = clamp(size: size, for: window)
        var frame = window.frame
        frame.size = NSSize(width: clamped.width, height: clamped.height)
        window.setFrame(frame, display: true, animate: animate)
        store(size: clamped)
    }

    private func clamp(size: CGSize, for window: NSWindow) -> CGSize {
        let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        let maxWidth = visibleFrame?.width ?? max(size.width, WindowSizing.minimumSize.width)
        let maxHeight = visibleFrame?.height ?? max(size.height, WindowSizing.minimumSize.height)

        let width = min(max(size.width, WindowSizing.minimumSize.width), maxWidth)
        let height = min(max(size.height, WindowSizing.minimumSize.height), maxHeight)

        return CGSize(width: width, height: height)
    }
}

private final class WindowTrackingDelegate: NSObject, NSWindowDelegate {
    private let onChange: (NSWindow) -> Void

    init(onChange: @escaping (NSWindow) -> Void) {
        self.onChange = onChange
    }

    func windowDidResize(_ notification: Notification) {
        handle(notification)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        handle(notification)
    }

    private func handle(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        onChange(window)
    }
}

struct WindowResolver: NSViewRepresentable {
    var onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            guard let window = view?.window else { return }
            onResolve(window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { [weak nsView] in
            guard let window = nsView?.window else { return }
            onResolve(window)
        }
    }
}
