import AVFoundation
import UIKit
import SwiftUI

final class CameraService: NSObject, ObservableObject {
    // MARK: Session & IO
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoQueue = DispatchQueue(label: "camera.video.queue")
    
    // MARK: State
    @Published var isAuthorized = false
    @Published var isSessionRunning = false
    
    // MARK: Capture retention
    private var retainedPhotoDelegate: AVCapturePhotoCaptureDelegate?
    
    // MARK: Session notifications
    private var startObs: NSObjectProtocol?
    private var stopObs: NSObjectProtocol?
    
    // MARK: Configure
    func configure() async throws -> AVCaptureSession {
        // 1) Permission
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            let authorized = await AVCaptureDevice.requestAccess(for: .video)
            await MainActor.run { isAuthorized = authorized }
        } else {
            await MainActor.run { isAuthorized = status == .authorized }
        }
        guard isAuthorized else { throw NSError(domain: "Camera", code: 1) }
        
        // 2) Build pipeline
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        
        // Reset if reconfiguring
        for input in session.inputs { session.removeInput(input) }
        for output in session.outputs { session.removeOutput(output) }
        
        // Input: Front Camera
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        
        guard let cameraDevice = device,
              let input = try? AVCaptureDeviceInput(device: cameraDevice),
              session.canAddInput(input) else {
            throw NSError(domain: "Camera", code: 2)
        }
        session.addInput(input)
        
        // Photo output
        guard session.canAddOutput(photoOutput) else { throw NSError(domain: "Camera", code: 3) }
        session.addOutput(photoOutput)
        
        session.sessionPreset = .photo
        observeSessionRunning()
        
        return session
    }
    
    // MARK: Start/Stop
    func start() {
        guard !session.isRunning else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }
    
    func stop() {
        guard session.isRunning else { return }
        session.stopRunning()
        isSessionRunning = false
    }
    
    // MARK: Photo capture
    func capturePhoto() async throws -> UIImage {
        try await withCheckedThrowingContinuation { continuation in
            let settings = AVCapturePhotoSettings()
            if #available(iOS 16.0, *) {
                settings.maxPhotoDimensions = photoOutput.maxPhotoDimensions
            } else {
                settings.isHighResolutionPhotoEnabled = true
            }
            
            let delegate = PhotoDelegate { [weak self] data in
                defer { self?.retainedPhotoDelegate = nil }
                if let d = data, let img = UIImage(data: d) {
                    // Flip image for selfie mirror effect if needed, or just return as is
                    // Usually front camera images come out mirrored or need orientation fixing.
                    // We'll just return it; UI can handle mirroring if needed.
                    continuation.resume(returning: img)
                } else {
                    continuation.resume(throwing: NSError(domain: "Camera", code: 4))
                }
            }
            self.retainedPhotoDelegate = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }
    
    private final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
        let completion: (Data?) -> Void
        init(_ completion: @escaping (Data?) -> Void) { self.completion = completion }
        func photoOutput(_ output: AVCapturePhotoOutput,
                         didFinishProcessingPhoto photo: AVCapturePhoto,
                         error: Error?) {
            completion(photo.fileDataRepresentation())
        }
    }
    
    // MARK: Session running observation
    private func observeSessionRunning() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.isSessionRunning = self.session.isRunning
        }
        
        if let o = startObs { NotificationCenter.default.removeObserver(o) }
        if let o = stopObs { NotificationCenter.default.removeObserver(o) }
        
        startObs = NotificationCenter.default.addObserver(
            forName: .AVCaptureSessionDidStartRunning,
            object: session,
            queue: .main
        ) { [weak self] _ in
            self?.isSessionRunning = true
        }
        
        stopObs = NotificationCenter.default.addObserver(
            forName: .AVCaptureSessionDidStopRunning,
            object: session,
            queue: .main
        ) { [weak self] _ in
            self?.isSessionRunning = false
        }
    }
    
    deinit {
        if let o = startObs { NotificationCenter.default.removeObserver(o) }
        if let o = stopObs { NotificationCenter.default.removeObserver(o) }
    }
}

