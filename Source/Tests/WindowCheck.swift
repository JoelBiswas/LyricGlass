import AppKit
import SwiftUI
@main struct WindowCheck {
 @MainActor static func main() {
    _ = NSApplication.shared
    let ref = PlayerWindowReference()
    func window() -> NSWindow {
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:200,height:120),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        w.isReleasedWhenClosed = false
        w.title = "LyricGlass"
        return w
    }
    let main = window()
    let probe = PlayerWindowProbe.Probe()
    probe.reference = ref
    main.contentView!.addSubview(probe)
    precondition(ref.window === main)
    for _ in 0..<25 {
        let settings = window()
        settings.close()
        for name in [NSWindow.didChangeOcclusionStateNotification,NSWindow.didEnterFullScreenNotification,NSWindow.didExitFullScreenNotification] {
            precondition(ref.source(of:Notification(name:name,object:settings)) == nil)
            precondition(ref.source(of:Notification(name:name,object:main)) === main)
        }
    }
    print("25 same-title close cycles passed")
 }
}
