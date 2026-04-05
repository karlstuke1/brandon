import Foundation
import QuartzCore
import SwiftUI
import os

enum PerformanceInterval: String, CaseIterable {
    case launchToInteractive
    case sendToRender
    case sendToTypingIndicator
    case transitionToCall
    case transitionToPaywall
    case apiRoundTrip
    case persistenceSave

    var signpostName: StaticString {
        switch self {
        case .launchToInteractive: return "launchToInteractive"
        case .sendToRender: return "sendToRender"
        case .sendToTypingIndicator: return "sendToTypingIndicator"
        case .transitionToCall: return "transitionToCall"
        case .transitionToPaywall: return "transitionToPaywall"
        case .apiRoundTrip: return "apiRoundTrip"
        case .persistenceSave: return "persistenceSave"
        }
    }
}

struct PerformanceTraceToken {
    let event: PerformanceInterval
    let startedAt: CFTimeInterval
    let signpostID: OSSignpostID
}

struct PerformanceSnapshot {
    var approximateFPS: Double = 0
    var droppedFramePercent: Double = 0
    var sendToRenderP95Ms: Double = 0
    var sendToTypingP95Ms: Double = 0
    var transitionP95Ms: Double = 0
    var persistenceQueueDepth: Int = 0
}

@MainActor
final class PerformanceMonitor: NSObject, ObservableObject {
    static let shared = PerformanceMonitor()

    @Published private(set) var snapshot = PerformanceSnapshot()

    private let perfLog = OSLog(subsystem: "liora.app", category: "performance")
    private var samples: [PerformanceInterval: [Double]] = [:]

    private var displayLink: CADisplayLink?
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var sampleWindowStart: CFTimeInterval = 0
    private var sampleFrames: Int = 0
    private var droppedFrames: Int = 0

    private override init() {
        super.init()
        startFrameMonitoringIfNeeded()
    }

    deinit {
        displayLink?.invalidate()
    }

    func begin(_ event: PerformanceInterval) -> PerformanceTraceToken {
        let token = PerformanceTraceToken(
            event: event,
            startedAt: CACurrentMediaTime(),
            signpostID: OSSignpostID(log: perfLog)
        )
        os_signpost(.begin, log: perfLog, name: event.signpostName, signpostID: token.signpostID)
        return token
    }

    func end(_ token: PerformanceTraceToken) {
        let elapsedMs = (CACurrentMediaTime() - token.startedAt) * 1000
        os_signpost(.end, log: perfLog, name: token.event.signpostName, signpostID: token.signpostID, "%{public}.2f ms", elapsedMs)
        recordLatency(token.event, elapsedMs)
    }

    func mark(_ name: StaticString) {
        os_signpost(.event, log: perfLog, name: name)
    }

    func recordLatency(_ event: PerformanceInterval, _ valueMs: Double) {
        guard valueMs.isFinite else { return }
        var arr = samples[event] ?? []
        arr.append(valueMs)
        if arr.count > PerformanceBudget.rollingMetricSampleLimit {
            arr.removeFirst(arr.count - PerformanceBudget.rollingMetricSampleLimit)
        }
        samples[event] = arr
        refreshSnapshotLatencies()
    }

    func setPersistenceQueueDepth(_ depth: Int) {
        snapshot.persistenceQueueDepth = max(depth, 0)
    }

    private func refreshSnapshotLatencies() {
        snapshot.sendToRenderP95Ms = p95(of: samples[.sendToRender] ?? [])
        snapshot.sendToTypingP95Ms = p95(of: samples[.sendToTypingIndicator] ?? [])

        let transitionSamples = (samples[.transitionToCall] ?? []) + (samples[.transitionToPaywall] ?? [])
        snapshot.transitionP95Ms = p95(of: transitionSamples)
    }

    private func p95(of values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let idx = Int((Double(sorted.count - 1) * 0.95).rounded(.up))
        return sorted[min(max(idx, 0), sorted.count - 1)]
    }

    private func startFrameMonitoringIfNeeded() {
        #if DEBUG
        let link = CADisplayLink(target: self, selector: #selector(frameTick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
        #endif
    }

    @objc private func frameTick(_ link: CADisplayLink) {
        let ts = link.timestamp
        if sampleWindowStart == 0 {
            sampleWindowStart = ts
            lastFrameTimestamp = ts
            return
        }

        let idealFrameDuration = link.duration > 0 ? link.duration : (1.0 / 60.0)
        let delta = ts - lastFrameTimestamp
        if delta > idealFrameDuration * 1.5 {
            let estimatedDropped = Int((delta / idealFrameDuration).rounded(.down)) - 1
            droppedFrames += max(estimatedDropped, 1)
        }

        sampleFrames += 1
        lastFrameTimestamp = ts

        let elapsed = ts - sampleWindowStart
        guard elapsed >= 1.0 else { return }

        let fps = Double(sampleFrames) / elapsed
        let totalFrames = sampleFrames + droppedFrames
        let droppedPercent = totalFrames > 0 ? (Double(droppedFrames) / Double(totalFrames)) * 100.0 : 0

        snapshot.approximateFPS = fps
        snapshot.droppedFramePercent = droppedPercent

        sampleWindowStart = ts
        sampleFrames = 0
        droppedFrames = 0
    }
}

struct PerformanceHUDView: View {
    @ObservedObject private var monitor = PerformanceMonitor.shared

    var body: some View {
        #if DEBUG
        VStack(alignment: .leading, spacing: 4) {
            Text(String(format: "FPS %.1f", monitor.snapshot.approximateFPS))
            Text(String(format: "Dropped %.2f%%", monitor.snapshot.droppedFramePercent))
            Text(String(format: "Send→Render p95 %.0fms", monitor.snapshot.sendToRenderP95Ms))
            Text(String(format: "Send→Typing p95 %.0fms", monitor.snapshot.sendToTypingP95Ms))
            Text(String(format: "Transition p95 %.0fms", monitor.snapshot.transitionP95Ms))
            Text("Persistence queue \(monitor.snapshot.persistenceQueueDepth)")
        }
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundColor(.white)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.65)))
        #else
        EmptyView()
        #endif
    }
}
