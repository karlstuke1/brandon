import Foundation

struct CalibrationProfileSnapshot: Codable, Hashable {
    let signalStrength: Int
    let emotionalBandwidth: Int
    let strategicReserve: Int

    static func load() -> CalibrationProfileSnapshot {
        CalibrationProfileSnapshot(signalStrength: 78, emotionalBandwidth: 71, strategicReserve: 83)
    }
}
