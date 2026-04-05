//
//  SpeechRecognizer.swift
//  app
//
//  Created by Work on 07/02/2025.
//

import Foundation
import Speech
import AVFoundation

final class SpeechRecognizer: NSObject, ObservableObject {
    // MARK: Public publishers
    @Published var transcript        = ""
    @Published var isListening       = false      // expose to UI
    @Published var lastPartial       = ""         // for silence logic
    
    // MARK: Private speech state
    private let recognizer           = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))!
    private var audioEngine          = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task:    SFSpeechRecognitionTask?
    
    // MARK: Silence detection
    private var silenceTimer: Timer?
    private let silenceWindow: TimeInterval = 1.5
    
    // MARK: Lifecycle
    override init() {
        super.init()
        recognizer.delegate = self
    }
}

// MARK: - Public API
extension SpeechRecognizer {
    func start() {
        guard !audioEngine.isRunning else { 
            print("SpeechRecognizer: Engine already running, ignoring start() call.")
            return 
        }
        
        // Permission check is done by CallManager before calling this.
        // Assume session is already configured and active by CallManager.
        print("Speech Recognizer starting session (expecting active audio session)...")
        beginSession()
    }
    
    func stop() {
        print("Speech Recognizer stopping session...")
        endSession()
        transcript      = ""
        lastPartial     = ""
        silenceTimer?.invalidate()
    }
}

// MARK: - Private helpers
private extension SpeechRecognizer {
    func beginSession() {
        // Ensure audio engine is stopped before starting
        if audioEngine.isRunning { audioEngine.stop() }
        
        request                     = SFSpeechAudioBufferRecognitionRequest()
        guard let request = request else {
            print("Failed to create recognition request")
            return
        }
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true // Force on-device if possible
        
        let inputNode               = audioEngine.inputNode
        
        // Check if input node is available
        guard inputNode.inputFormat(forBus: 0).channelCount > 0 else {
            print("Error: Input node not available or has 0 channels. Ensure microphone permission is granted and session is active.")
            isListening = false
            return
        }
        
        let format                  = inputNode.outputFormat(forBus: 0)
        
        // Attempt to install tap
        inputNode.removeTap(onBus: 0) // Ensure no previous tap exists
        inputNode.installTap(onBus: 0,
                             bufferSize: 1024,
                             format: format) { [weak self] buf, _ in
            self?.request?.append(buf)
        }
        
        audioEngine.prepare()
        
        do {
            try audioEngine.start()
            isListening = true
            print("AudioEngine started successfully.")
        } catch {
            print("Error starting audioEngine: \(error.localizedDescription)")
            isListening = false
            // Clean up if engine fails to start
            inputNode.removeTap(onBus: 0)
            self.request = nil
            return
        }
        
        // Start recognition task
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            var isFinal = false
            
            if let res = result {
                self.lastPartial = res.bestTranscription.formattedString
                isFinal = res.isFinal
                if isFinal { 
                    print("Final transcript received: \(self.lastPartial)")
                    self.finalize(self.lastPartial) 
                } else {
                     self.resetSilenceTimer() // Reset timer only on partial results
                }
            }
            
            // Handle errors or end of task
            if error != nil || isFinal {
                print("Recognition task ended. Error: \(error?.localizedDescription ?? "None"), IsFinal: \(isFinal)")
                // Don't restart immediately on error, let CallManager decide to retry?
                // self.restart() 
                 if let error = error {
                    print("Recognition task error details: \(error)") // Log the specific error
                    // Potentially signal error to CallManager here
                 }
                 // If it finished normally (isFinal), the finalize->restart loop handles it.
                 // If it errored, stopping might be safer than restarting immediately.
                 // Consider adding error reporting back to CallManager.
            }
        }
        
        resetSilenceTimer()
        print("Speech recognition session started.")
    }
    
    func endSession() {
        if audioEngine.isRunning {
            audioEngine.stop()
            print("AudioEngine stopped.")
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil // Release request
        task?.cancel()
        task = nil // Release task
        isListening = false
        print("Speech recognition session ended.")
    }
    
    // Restart might be too aggressive, especially if called from delegate
    // func restart() { endSession(); beginSession() }
    func restart() { 
        print("Restarting speech recognition session...")
        endSession()
        // Add a small delay before starting again to allow resources to release?
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.beginSession()
        }
    }

    
    func finalize(_ text: String) { 
        print("Finalizing transcript: \(text)")
        transcript = text // Publish the final transcript
        // Don't immediately restart here. Let the onChange handler in CallView process the text.
        // CallManager's logic might decide to stop/start recording based on this.
        // restart() 
    }
    
    func resetSilenceTimer() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: silenceWindow, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if !self.lastPartial.isEmpty {
                 print("Silence detected. Finalizing with last partial: \(self.lastPartial)")
                 self.finalize(self.lastPartial) 
                 // After finalizing due to silence, we should probably stop the current STT session
                 // and let CallManager decide if it needs to start a new one.
                 self.stop() // Stop the STT session fully after silence finalization
            }
        }
    }
}

// MARK: - Conform
extension SpeechRecognizer: SFSpeechRecognizerDelegate {
    func speechRecognizer(_ s: SFSpeechRecognizer, availabilityDidChange available: Bool) {
        print("Speech Recognizer availability changed: \(available)")
        if !available { 
             print("Speech recognizer became unavailable. Attempting to end session.")
            // If recognizer becomes unavailable, stop the current session cleanly.
             endSession()
             // Maybe notify CallManager about this state?
        }
    }
}
