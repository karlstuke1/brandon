import SwiftUI
import AVFoundation

struct SelfieCaptureView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var cameraService = CameraService()

    @State private var capturedImage: UIImage? = nil
    @State private var errorMessage: String? = nil
    @State private var previewPointCloud: FacePointCloudModel? = nil
    @State private var isPreparingPreview = false

    var body: some View {
        GeometryReader { geo in
            let frameWidth = min(geo.size.width * 0.78, 360)
            let frameHeight = frameWidth * 1.25

            ZStack {
                QuestionSceneBackgroundView(
                    descriptor: .onboarding(page: 0),
                    pointCloud: nil,
                    phase: .idle,
                    eventToken: capturedImage == nil ? 0 : 1
                )
                .ignoresSafeArea()

                Color.black.opacity(0.36).ignoresSafeArea()

                VStack(spacing: 0) {
                    topStatus
                        .frame(height: 96)

                    Spacer(minLength: 24)

                    captureFrame(width: frameWidth, height: frameHeight)

                    Spacer(minLength: 24)

                    bottomDock
                        .frame(height: 132)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 8)

                if let error = errorMessage {
                    VStack {
                        Text(error)
                            .foregroundColor(.red)
                            .padding()
                            .background(Color.black.opacity(0.8))
                            .cornerRadius(10)
                        Spacer()
                    }
                    .padding(.top, 60)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            errorMessage = nil
                        }
                    }
                }
            }
        }
        .onAppear {
            configureCamera()
        }
        .onDisappear {
            cameraService.stop()
        }
    }

    private var topStatus: some View {
        VStack(spacing: 10) {
            Text(capturedImage == nil ? "Take one clear selfie" : "Preview your visual profile")
                .style(.headline)
                .foregroundColor(.theme.white)

            Text(capturedImage == nil
                 ? "Center your face in the frame. Used for the visual profile."
                 : (isPreparingPreview ? "Mapping facial landmarks..." : "Your photo and landmarks are ready for the analysis bridge."))
                .style(.caption)
                .foregroundColor(.theme.smoke)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func captureFrame(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            if let image = capturedImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipped()
                    .overlay(Color.black.opacity(0.28))
            } else {
                CameraPreview(session: cameraService.session)
                    .frame(width: width, height: height)
                    .clipped()
                    .overlay(Color.black.opacity(0.14))
            }

            RoundedRectangle(cornerRadius: 28)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)

            RoundedRectangle(cornerRadius: 28)
                .inset(by: 16)
                .stroke(Color.theme.gold.opacity(0.32), style: StrokeStyle(lineWidth: 1.2, dash: [8, 8]))

            AnimatedFacePointCloudView(
                pointCloud: previewPointCloud,
                mode: isPreparingPreview ? .loading : .observe,
                accentColor: .theme.frost,
                secondaryColor: .theme.gold,
                intensity: 1.0
            )
            .frame(width: width * 0.92, height: height * 0.92)
            .opacity(capturedImage == nil ? 0.14 : 0.58)
        }
        .frame(width: width, height: height)
        .background(Color.theme.obsidian.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .shadow(color: Color.black.opacity(0.28), radius: 20, y: 16)
    }

    private var bottomDock: some View {
        VStack(spacing: 16) {
            if capturedImage == nil {
                Button(action: capturePhoto) {
                    ZStack {
                        Circle()
                            .stroke(Color.theme.white, lineWidth: 4)
                            .frame(width: 82, height: 82)

                        Circle()
                            .fill(Color.theme.white.opacity(0.88))
                            .frame(width: 70, height: 70)
                    }
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 18) {
                    Button("Retake") {
                        withAnimation {
                            capturedImage = nil
                            previewPointCloud = nil
                        }
                        cameraService.start()
                    }
                    .font(.headline)
                    .foregroundColor(.theme.white)

                    Button("Continue") {
                        startAnalysis()
                    }
                    .font(.headline)
                    .foregroundColor(.theme.gold)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(Color.theme.white.opacity(0.12))
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.theme.gold, lineWidth: 1)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func configureCamera() {
        Task {
            do {
                _ = try await cameraService.configure()
                cameraService.start()
            } catch {
                print("Camera error: \(error)")
                errorMessage = "Camera access denied or failed."
            }
        }
    }

    private func capturePhoto() {
        Task {
            do {
                let image = try await cameraService.capturePhoto()
                let displayedImage: UIImage
                if let cgImage = image.cgImage {
                    displayedImage = UIImage(cgImage: cgImage, scale: image.scale, orientation: .leftMirrored)
                } else {
                    displayedImage = image
                }

                await MainActor.run {
                    withAnimation {
                        capturedImage = displayedImage
                        previewPointCloud = nil
                        isPreparingPreview = true
                    }
                    cameraService.stop()
                }

                let pointCloud = try? await FaceLandmarkService.shared.pointCloud(from: displayedImage)
                await MainActor.run {
                    previewPointCloud = pointCloud
                    isPreparingPreview = false
                }
            } catch {
                print("Capture error: \(error)")
                errorMessage = "Failed to capture photo."
                isPreparingPreview = false
            }
        }
    }

    private func startAnalysis() {
        guard let image = capturedImage else { return }
        let selfie = image
        let shouldGenerateOverlay = OpenRouterService.shared.isConfigured

        appState.userSelfie = selfie
        appState.generatedArchetypeImage = nil
        appState.facePointCloud = previewPointCloud ?? FacePointCloudModel.procedural
        appState.isGeneratingArchetypeImage = shouldGenerateOverlay

        if !shouldGenerateOverlay {
            appState.generatedArchetypeImage = selfie
        }

        appState.completeSelfieCapture()

        Task {
            async let generatedImageResult: UIImage? = shouldGenerateOverlay
                ? (try? await OpenRouterService.shared.analyzeFace(image: selfie))
                : selfie
            let pointCloud: FacePointCloudModel?
            if let previewPointCloud {
                pointCloud = previewPointCloud
            } else {
                pointCloud = try? await FaceLandmarkService.shared.pointCloud(from: selfie)
            }
            let generatedImage = await generatedImageResult

            await MainActor.run {
                if let pointCloud {
                    appState.facePointCloud = pointCloud
                }

                if let generatedImage {
                    appState.generatedArchetypeImage = generatedImage
                } else {
                    appState.generatedArchetypeImage = selfie
                }

                appState.isGeneratingArchetypeImage = false
            }
        }
    }
}
