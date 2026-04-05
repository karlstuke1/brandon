//
//  CallManager.swift
//  app
//
//  Created by Work on 07/02/2025.
//

import Foundation
import Speech
import AVFoundation
import Combine

class CallManager: ObservableObject {
    static let shared = CallManager()
    
    @Published var isCallActive: Bool = false
    @Published var transcribedText: String = ""
    @Published var isInitializing: Bool = false
    @Published var errorMessage: String? = nil
    
    var isSpeechRecognizerListening: Bool { stt.isListening }
    
    private let stt = SpeechRecognizer()
    private var cancellables: Set<AnyCancellable> = []
    
    public init() {
        print("Initializing CallManager")
        setupBindings()
    }
    
    // Add public methods for speech recognition control
    public func startRecording() {
        print("CallManager: Attempting to start recording...")
        errorMessage = nil
        
        // Ensure the audio session is configured for recording before starting STT
        DispatchQueue.main.async {
            do {
                try self.configureSession() // Re-configure session for playAndRecord
                print("Audio session re-configured for recording.")
                // Now start the speech recognizer
                self.stt.start()
            } catch {
                print("⚠️ Failed to configure audio session for recording: \(error)")
                self.errorMessage = "Failed to prepare for recording."
            }
        }
    }
    
    public func stopRecording() {
        print("CallManager: stopRecording called")
        stt.stop()
        // Optionally, deactivate session here if STT is the *only* reason it was active
        // but since TTS might also use it, deactivating in endCall is likely better.
    }
    
    private func setupBindings() {
        // Bind the speechRecognizer's transcript to our transcribedText
        stt.$transcript
            .filter { !$0.isEmpty }
            .receive(on: RunLoop.main)
            .assign(to: &$transcribedText)
    }
    
    /// Requests microphone permissions.
    func requestPermissions(completion: @escaping (Bool) -> Void) {
        print("Requesting permissions...")
        isInitializing = true
        
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
            DispatchQueue.main.async {
                if granted {
                    print("Microphone permission granted")
                    // Request speech recognition authorization as well
                    SFSpeechRecognizer.requestAuthorization { authStatus in
                        DispatchQueue.main.async {
                            let authorized = (authStatus == .authorized)
                            if !authorized {
                                self.errorMessage = "Speech recognition access is required for calls."
                            }
                            self.isInitializing = false
                            completion(granted && authorized)
                        }
                    }
                } else {
                    print("Microphone permission denied")
                    self.errorMessage = "Microphone permission denied. Please enable microphone access in Settings."
                    self.isInitializing = false
                    completion(false)
                }
            }
        }
    }
    
    private func configureSession() throws {
        let s = AVAudioSession.sharedInstance()
        try s.setCategory(.playAndRecord,
                          mode: .voiceChat,
                          options: [.allowBluetooth, .mixWithOthers, .defaultToSpeaker])
        try s.overrideOutputAudioPort(.speaker)  // Always use speaker
        try s.setActive(true, options: .notifyOthersOnDeactivation)
    }
    
    /// Starts the call by requesting permissions and beginning audio recording.
    func startCall() {
        print("CallManager: startCall called")
        isInitializing = true
        errorMessage = nil
        
        requestPermissions { granted in
            guard granted else {
                print("Permissions not granted")
                self.isInitializing = false
                self.errorMessage = "Microphone and Speech Recognition permissions are required for calls"
                return
            }
            
            DispatchQueue.main.async {
                print("Permissions granted, starting call")
                // Configure the session FIRST - startRecording will also call this, 
                // but doing it here ensures it's ready before setting isCallActive.
                do { 
                    try self.configureSession() 
                    print("Audio session configured initially for playAndRecord.")
                } catch { 
                    print("⚠️ Initial audio session configuration error: \(error)")
                    self.errorMessage = "Failed to configure audio session."
                    self.isInitializing = false
                    return // Don't proceed if session fails initially
                }
                
                self.isCallActive = true
                // Now start speech recognition
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { 
                    print("Initial startRecording call...")
                    self.isInitializing = false // Set initializing false before first recording attempt
                    self.startRecording() // This will configure session again and call stt.start()
                }
            }
        }
    }
    
    /// Stops the call by stopping audio recording.
    func endCall() {
        print("CallManager: endCall called")
        stopRecording()
        isCallActive = false
        isInitializing = false
        errorMessage = nil
        // Clear any pending transcribed text
        transcribedText = ""
        // Properly clean up audio session
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    /// Retry after an error
    func retry() {
        print("CallManager: retry called")
        errorMessage = nil
        startRecording()
    }
}
