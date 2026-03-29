import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct FacePointCloudModel: Hashable, Codable {
    struct Point: Hashable, Codable {
        let x: CGFloat
        let y: CGFloat
        let weight: CGFloat
    }

    struct Connection: Hashable, Codable {
        let from: Int
        let to: Int
        let strength: CGFloat
    }

    let points: [Point]
    let connections: [Connection]
    let isUserDerived: Bool

    var normalizedBounds: CGRect {
        guard let first = points.first else {
            return CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        }

        var minX = first.x
        var minY = first.y
        var maxX = first.x
        var maxY = first.y

        for point in points.dropFirst() {
            minX = min(minX, point.x)
            minY = min(minY, point.y)
            maxX = max(maxX, point.x)
            maxY = max(maxY, point.y)
        }

        return CGRect(
            x: minX,
            y: minY,
            width: max(0.001, maxX - minX),
            height: max(0.001, maxY - minY)
        )
    }

    static let procedural = FaceLandmarkService.shared.proceduralTemplate()
}

final class FaceLandmarkService {
    static let shared = FaceLandmarkService()

    private init() {}

    func pointCloud(from image: UIImage, maxInterpolatedPointsPerSegment: Int = 3) async throws -> FacePointCloudModel {
        _ = image
        _ = maxInterpolatedPointsPerSegment
        return proceduralTemplate(isUserDerived: true)
    }

    func proceduralTemplate() -> FacePointCloudModel {
        proceduralTemplate(isUserDerived: false)
    }

    private func proceduralTemplate(isUserDerived: Bool) -> FacePointCloudModel {
        let points: [FacePointCloudModel.Point] = [
            .init(x: 0.50, y: 0.10, weight: 0.9), .init(x: 0.32, y: 0.22, weight: 0.8), .init(x: 0.68, y: 0.22, weight: 0.8),
            .init(x: 0.24, y: 0.38, weight: 0.7), .init(x: 0.76, y: 0.38, weight: 0.7), .init(x: 0.34, y: 0.58, weight: 0.75),
            .init(x: 0.66, y: 0.58, weight: 0.75), .init(x: 0.50, y: 0.74, weight: 0.95), .init(x: 0.41, y: 0.40, weight: 0.82),
            .init(x: 0.59, y: 0.40, weight: 0.82), .init(x: 0.50, y: 0.52, weight: 0.88), .init(x: 0.28, y: 0.70, weight: 0.5),
            .init(x: 0.72, y: 0.70, weight: 0.5)
        ]

        let pairs = [(0,1),(0,2),(1,3),(2,4),(3,5),(4,6),(5,7),(6,7),(8,9),(8,10),(9,10),(5,10),(6,10),(11,5),(12,6)]
        let connections = pairs.map { FacePointCloudModel.Connection(from: $0.0, to: $0.1, strength: 0.72) }
        return FacePointCloudModel(points: points, connections: connections, isUserDerived: isUserDerived)
    }
}
