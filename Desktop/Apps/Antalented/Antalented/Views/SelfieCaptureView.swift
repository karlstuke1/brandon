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
        ZStack {
            if let image = capturedImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .ignoresSafeArea()
                    .overlay(Color.black.opacity(0.40))

                AnimatedFacePointCloudView(
                    pointCloud: previewPointCloud,
                    mode: isPreparingPreview ? .loading : .observe,
                    accentColor: .theme.frost,
                    secondaryColor: .theme.gold,
                    intensity: 1.0
                )
                .frame(maxWidth: 420, maxHeight: 520)
                .opacity(0.58)
            } else {
                CameraPreview(session: cameraService.session)
                    .ignoresSafeArea()

                QuestionSceneBackgroundView(
                    descriptor: .onboarding(page: 0),
                    pointCloud: nil,
                    phase: .idle,
                    eventToken: 0
                )
                .opacity(0.18)
            }

            VStack {
                if capturedImage == nil && errorMessage == nil {
                    VStack(spacing: 10) {
                        Text("REVEAL YOUR FACE")
                            .style(.headline)
                            .foregroundColor(.theme.white)
                            .padding(.top, 60)

                        Text("The system will turn your features into live geometry.")
                            .style(.caption)
                            .foregroundColor(.theme.smoke)
                    }

                    Spacer()
                } else {
                    Spacer()
                }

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
                    .padding(.bottom, 50)
                } else {
                    VStack(spacing: 18) {
                        if isPreparingPreview {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .tint(.theme.gold)
                                Text("Mapping facial landmarks...")
                                    .style(.caption)
                                    .foregroundColor(.theme.bone)
                            }
                        }

                        HStack(spacing: 24) {
                            Button("RETAKE") {
                                withAnimation {
                                    capturedImage = nil
                                    previewPointCloud = nil
                                }
                                cameraService.start()
                            }
                            .font(.headline)
                            .foregroundColor(.theme.white)

                            Button("ANALYZE") {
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
                    .padding(.bottom, 50)
                }
            }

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
        .onAppear {
            configureCamera()
        }
        .onDisappear {
            cameraService.stop()
        }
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
