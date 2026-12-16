import SwiftUI
import AppKit

// Settings can have the same title. Only the actual lyrics window owns playback.
@MainActor final class PlayerWindowReference {
    weak var window: NSWindow?
    func source(of notification: Notification) -> NSWindow? {
        guard let sender = notification.object as? NSWindow, sender === window else { return nil }
        return sender
    }
}

struct PlayerWindowProbe: NSViewRepresentable {
    let reference: PlayerWindowReference
    final class Probe: NSView {
        weak var reference: PlayerWindowReference?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { reference?.window = window }
        }
    }
    func makeNSView(context: Context) -> Probe {
        let view = Probe()
        view.reference = reference
        return view
    }
    func updateNSView(_ view: Probe, context: Context) {
        view.reference = reference
        if let window = view.window { reference.window = window }
    }
}
