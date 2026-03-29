import UIKit
import Vision
import ImageIO

enum FaceLandmarkServiceError: Error {
    case invalidImage
    case noFace
    case noLandmarks
}

struct FacePointCloudModel: Hashable {
    struct Point: Identifiable, Hashable {
        let id: Int
        let x: CGFloat
        let y: CGFloat
        let weight: CGFloat

        var normalizedPoint: CGPoint { CGPoint(x: x, y: y) }
    }

    struct Connection: Hashable {
        let from: Int
        let to: Int
        let strength: CGFloat
    }

    let points: [Point]
    let connections: [Connection]
    let isUserDerived: Bool

    var normalizedBounds: CGRect {
        guard let first = points.first else { return .zero }
        var minX = first.x
        var maxX = first.x
        var minY = first.y
        var maxY = first.y

        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }

        return CGRect(
            x: minX,
            y: minY,
            width: max(0.0001, maxX - minX),
            height: max(0.0001, maxY - minY)
        )
    }

    static let procedural: FacePointCloudModel = FaceLandmarkService.shared.proceduralTemplate()
}

final class FaceLandmarkService {
    static let shared = FaceLandmarkService()

    private init() {}

    func pointCloud(from image: UIImage, maxInterpolatedPointsPerSegment: Int = 3) async throws -> FacePointCloudModel {
        let cgImage = try await MainActor.run { () throws -> CGImage in
            guard let cgImage = self.normalizedCGImage(from: image) else {
                throw FaceLandmarkServiceError.invalidImage
            }
            return cgImage
        }

        return try await Task.detached(priority: .userInitiated) {
            try self.makePointCloud(from: cgImage, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment)
        }.value
    }

    func proceduralTemplate() -> FacePointCloudModel {
        var points: [FacePointCloudModel.Point] = []
        var connections: [FacePointCloudModel.Connection] = []

        func appendPolyline(_ polyline: [CGPoint], closed: Bool, weight: CGFloat) {
            let startIndex = points.count
            for (offset, point) in polyline.enumerated() {
                points.append(.init(id: startIndex + offset, x: point.x, y: point.y, weight: weight))
                if offset > 0 {
                    connections.append(.init(from: startIndex + offset - 1, to: startIndex + offset, strength: weight))
                }
            }

            if closed, polyline.count > 2 {
                connections.append(.init(from: startIndex + polyline.count - 1, to: startIndex, strength: weight))
            }
        }

        appendPolyline(ellipse(center: CGPoint(x: 0.5, y: 0.44), radiusX: 0.18, radiusY: 0.27, count: 34), closed: true, weight: 0.9)
        appendPolyline(arc(center: CGPoint(x: 0.415, y: 0.345), radiusX: 0.07, radiusY: 0.03, start: .pi * 0.15, end: .pi * 0.92, count: 10), closed: false, weight: 0.8)
        appendPolyline(arc(center: CGPoint(x: 0.585, y: 0.345), radiusX: 0.07, radiusY: 0.03, start: .pi * 0.08, end: .pi * 0.85, count: 10), closed: false, weight: 0.8)
        appendPolyline(ellipse(center: CGPoint(x: 0.42, y: 0.405), radiusX: 0.05, radiusY: 0.024, count: 14), closed: true, weight: 0.82)
        appendPolyline(ellipse(center: CGPoint(x: 0.58, y: 0.405), radiusX: 0.05, radiusY: 0.024, count: 14), closed: true, weight: 0.82)
        appendPolyline([
            CGPoint(x: 0.50, y: 0.37),
            CGPoint(x: 0.495, y: 0.43),
            CGPoint(x: 0.49, y: 0.49),
            CGPoint(x: 0.50, y: 0.55)
        ], closed: false, weight: 0.8)
        appendPolyline(arc(center: CGPoint(x: 0.50, y: 0.55), radiusX: 0.055, radiusY: 0.032, start: .pi * 0.15, end: .pi * 0.85, count: 9), closed: false, weight: 0.75)
        appendPolyline(arc(center: CGPoint(x: 0.50, y: 0.63), radiusX: 0.09, radiusY: 0.04, start: 0, end: .pi, count: 14), closed: false, weight: 0.92)
        appendPolyline(arc(center: CGPoint(x: 0.50, y: 0.62), radiusX: 0.06, radiusY: 0.018, start: 0.1, end: .pi - 0.1, count: 10), closed: false, weight: 0.52)

        let grid = interiorGrid(in: CGRect(x: 0.34, y: 0.24, width: 0.32, height: 0.44), columns: 7, rows: 8)
        for gridPoint in grid {
            points.append(.init(id: points.count, x: gridPoint.x, y: gridPoint.y, weight: 0.2))
        }

        return FacePointCloudModel(points: points, connections: connections, isUserDerived: false)
    }

    private func makePointCloud(from cgImage: CGImage, maxInterpolatedPointsPerSegment: Int) throws -> FacePointCloudModel {
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])

        guard let observations = request.results, !observations.isEmpty else {
            throw FaceLandmarkServiceError.noFace
        }

        guard let face = observations.max(by: { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }),
              let landmarks = face.landmarks else {
            throw FaceLandmarkServiceError.noLandmarks
        }

        var points: [FacePointCloudModel.Point] = []
        var connections: [FacePointCloudModel.Connection] = []

        let contour = normalizedPoints(from: landmarks.faceContour, in: face)
        appendRegion(contour, closed: true, weight: 0.95, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)

        appendRegion(normalizedPoints(from: landmarks.leftEyebrow, in: face), closed: false, weight: 0.8, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.rightEyebrow, in: face), closed: false, weight: 0.8, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.leftEye, in: face), closed: true, weight: 0.85, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.rightEye, in: face), closed: true, weight: 0.85, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.noseCrest, in: face), closed: false, weight: 0.74, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.nose, in: face), closed: false, weight: 0.72, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.outerLips, in: face), closed: true, weight: 0.9, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.innerLips, in: face), closed: true, weight: 0.54, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)
        appendRegion(normalizedPoints(from: landmarks.medianLine, in: face), closed: false, weight: 0.42, maxInterpolatedPointsPerSegment: maxInterpolatedPointsPerSegment, into: &points, connections: &connections)

        if let leftPupil = landmarks.leftPupil {
            appendPupil(normalizedPoints(from: leftPupil, in: face), into: &points)
        }
        if let rightPupil = landmarks.rightPupil {
            appendPupil(normalizedPoints(from: rightPupil, in: face), into: &points)
        }

        let interior = interiorFillPoints(contour: contour)
        appendInteriorPoints(interior, into: &points, connections: &connections)

        guard !points.isEmpty else {
            throw FaceLandmarkServiceError.noLandmarks
        }

        return FacePointCloudModel(points: points, connections: connections, isUserDerived: true)
    }

    private func appendRegion(
        _ inputPoints: [CGPoint],
        closed: Bool,
        weight: CGFloat,
        maxInterpolatedPointsPerSegment: Int,
        into points: inout [FacePointCloudModel.Point],
        connections: inout [FacePointCloudModel.Connection]
    ) {
        guard inputPoints.count >= 2 else { return }
        let dense = densify(inputPoints, closed: closed, interpolation: maxInterpolatedPointsPerSegment)
        let startIndex = points.count

        for (offset, point) in dense.enumerated() {
            points.append(.init(id: startIndex + offset, x: point.x, y: point.y, weight: weight))
            if offset > 0 {
                connections.append(.init(from: startIndex + offset - 1, to: startIndex + offset, strength: weight))
            }
        }

        if closed, dense.count > 2 {
            connections.append(.init(from: startIndex + dense.count - 1, to: startIndex, strength: weight))
        }
    }

    private func appendPupil(_ pupilPoints: [CGPoint], into points: inout [FacePointCloudModel.Point]) {
        guard let point = pupilPoints.first else { return }
        points.append(.init(id: points.count, x: point.x, y: point.y, weight: 1.0))
    }

    private func appendInteriorPoints(
        _ interior: [[CGPoint]],
        into points: inout [FacePointCloudModel.Point],
        connections: inout [FacePointCloudModel.Connection]
    ) {
        var previousRowIndices: [Int] = []

        for row in interior {
            var rowIndices: [Int] = []
            for point in row {
                let index = points.count
                points.append(.init(id: index, x: point.x, y: point.y, weight: 0.18))
                rowIndices.append(index)
                if rowIndices.count > 1 {
                    connections.append(.init(from: rowIndices[rowIndices.count - 2], to: rowIndices[rowIndices.count - 1], strength: 0.12))
                }
            }

            for (column, index) in rowIndices.enumerated() where column < previousRowIndices.count {
                connections.append(.init(from: previousRowIndices[column], to: index, strength: 0.10))
            }

            previousRowIndices = rowIndices
        }
    }

    private func normalizedPoints(from region: VNFaceLandmarkRegion2D?, in observation: VNFaceObservation) -> [CGPoint] {
        guard let region else { return [] }

        let box = observation.boundingBox
        return region.normalizedPoints.map { rawPoint in
            let x = box.origin.x + CGFloat(rawPoint.x) * box.width
            let y = box.origin.y + CGFloat(rawPoint.y) * box.height
            return CGPoint(x: x, y: 1 - y)
        }
    }

    private func densify(_ input: [CGPoint], closed: Bool, interpolation: Int) -> [CGPoint] {
        guard input.count >= 2 else { return input }

        let segments = closed ? input.count : input.count - 1
        var dense: [CGPoint] = []

        for segment in 0..<segments {
            let start = input[segment]
            let end = input[(segment + 1) % input.count]
            dense.append(start)

            guard interpolation > 0 else { continue }
            for step in 1...interpolation {
                let t = CGFloat(step) / CGFloat(interpolation + 1)
                dense.append(.init(
                    x: CGFloat.lerp(start.x, end.x, t),
                    y: CGFloat.lerp(start.y, end.y, t)
                ))
            }
        }

        if !closed, let last = input.last {
            dense.append(last)
        }

        return dense
    }

    private func interiorFillPoints(contour: [CGPoint]) -> [[CGPoint]] {
        guard contour.count >= 6 else { return [] }
        let bounds = contour.boundingBox
        let columns = 6
        let rows = 8
        var grid: [[CGPoint]] = []

        for row in 0..<rows {
            var rowPoints: [CGPoint] = []
            for column in 0..<columns {
                let u = CGFloat(column) / CGFloat(max(columns - 1, 1))
                let v = CGFloat(row) / CGFloat(max(rows - 1, 1))
                let x = bounds.minX + bounds.width * u
                let y = bounds.minY + bounds.height * v

                let nx = (x - bounds.midX) / (bounds.width * 0.48)
                let ny = (y - bounds.midY) / (bounds.height * 0.52)
                let ellipseValue = nx * nx + ny * ny

                if ellipseValue < 1 {
                    let jitterX = sin(CGFloat(row * 17 + column * 9)) * 0.004
                    let jitterY = cos(CGFloat(row * 13 + column * 11)) * 0.004
                    rowPoints.append(CGPoint(x: x + jitterX, y: y + jitterY))
                }
            }

            if rowPoints.count >= 2 {
                grid.append(rowPoints)
            }
        }

        return grid
    }

    private func interiorGrid(in rect: CGRect, columns: Int, rows: Int) -> [CGPoint] {
        guard columns > 1, rows > 1 else { return [] }
        var points: [CGPoint] = []

        for row in 0..<rows {
            for column in 0..<columns {
                let u = CGFloat(column) / CGFloat(columns - 1)
                let v = CGFloat(row) / CGFloat(rows - 1)

                let x = rect.minX + rect.width * u
                let y = rect.minY + rect.height * v

                let nx = (x - rect.midX) / (rect.width * 0.5)
                let ny = (y - rect.midY) / (rect.height * 0.5)

                if nx * nx + ny * ny < 1 {
                    points.append(CGPoint(
                        x: x + sin(CGFloat(row * 3 + column * 7)) * 0.004,
                        y: y + cos(CGFloat(row * 5 + column * 11)) * 0.004
                    ))
                }
            }
        }

        return points
    }

    private func ellipse(center: CGPoint, radiusX: CGFloat, radiusY: CGFloat, count: Int) -> [CGPoint] {
        guard count > 0 else { return [] }
        return (0..<count).map { index in
            let angle = CGFloat(index) / CGFloat(count) * .pi * 2
            return CGPoint(
                x: center.x + cos(angle) * radiusX,
                y: center.y + sin(angle) * radiusY
            )
        }
    }

    private func arc(center: CGPoint, radiusX: CGFloat, radiusY: CGFloat, start: CGFloat, end: CGFloat, count: Int) -> [CGPoint] {
        guard count > 1 else { return [] }
        return (0..<count).map { index in
            let t = CGFloat(index) / CGFloat(count - 1)
            let angle = CGFloat.lerp(start, end, t)
            return CGPoint(
                x: center.x + cos(angle) * radiusX,
                y: center.y + sin(angle) * radiusY
            )
        }
    }

    private func normalizedCGImage(from image: UIImage) -> CGImage? {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let normalized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return normalized.cgImage
    }
}

private extension Array where Element == CGPoint {
    var boundingBox: CGRect {
        guard let first = first else { return .zero }
        var minX = first.x
        var maxX = first.x
        var minY = first.y
        var maxY = first.y

        for point in dropFirst() {
            minX = Swift.min(minX, point.x)
            maxX = Swift.max(maxX, point.x)
            minY = Swift.min(minY, point.y)
            maxY = Swift.max(maxY, point.y)
        }

        return CGRect(
            x: minX,
            y: minY,
            width: Swift.max(0.0001, maxX - minX),
            height: Swift.max(0.0001, maxY - minY)
        )
    }
}
