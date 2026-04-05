import Foundation

@MainActor
final class AuraThermalController: ObservableObject {
    @Published private(set) var thermalState: ProcessInfo.ThermalState

    init() {
        thermalState = ProcessInfo.processInfo.thermalState
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(thermalStateDidChange),
            name: ProcessInfo.thermalStateDidChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    var isThrottled: Bool {
        thermalState == .serious || thermalState == .critical
    }

    func effectiveLighting(for requested: AuraLightingEnvironment) -> AuraLightingEnvironment {
        isThrottled ? .pitchBlack : requested
    }

    @objc private func thermalStateDidChange() {
        thermalState = ProcessInfo.processInfo.thermalState
    }
}
