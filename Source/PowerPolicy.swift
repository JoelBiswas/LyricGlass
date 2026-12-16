import Foundation
import IOKit.ps

enum RenderMode: String, CaseIterable {
    case automatic = "Automatic"
    case saver = "Battery Saver"
    case smooth = "Smooth"

    func frames(battery: Bool, lowPower: Bool) -> Double {
        switch self {
        case .automatic: return lowPower ? 24 : battery ? 30 : 60
        case .saver: return 24
        case .smooth: return 60
        }
    }

    static func currentLimit() -> Double {
        let selected = UserDefaults.standard.string(forKey:"renderMode").flatMap(Self.init(rawValue:)) ?? .automatic
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        return selected.frames(battery: source == kIOPSBatteryPowerValue,
                               lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
}
extension Notification.Name { static let glassPowerChanged = Notification.Name("LyricGlassPowerChanged") }
