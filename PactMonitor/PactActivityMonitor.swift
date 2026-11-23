import DeviceActivity
import ManagedSettings

/// Ends a timed Block Now session. The store name matches Blocking.swift.
public final class PactActivityMonitor: DeviceActivityMonitor {
    public override init() { super.init() }
    public override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard activity.rawValue == "pact.session" else { return }
        ManagedSettingsStore(named: .init("Pact")).clearAllSettings()
    }
}
