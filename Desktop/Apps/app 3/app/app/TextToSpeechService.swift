//
//  TextToSpeechService.swift
//  app
//
//  Created by Work on 07/02/2025.
//


//
//  TextToSpeechService.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import Foundation
import AVFoundation
import OSLog

class TextToSpeechService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = TextToSpeechService()

    private struct TimestampAlignment: Decodable {
        let characters: [String]
        let characterStartTimesSeconds: [Double]
        let characterEndTimesSeconds: [Double]

        private enum CodingKeys: String, CodingKey {
            case characters
            case characterStartTimesSeconds = "character_start_times_seconds"
            case characterEndTimesSeconds = "character_end_times_seconds"
        }
    }

    private struct TimestampSpeechResponse: Decodable {
        let audioBase64: String
        let alignment: TimestampAlignment?
        let normalizedAlignment: TimestampAlignment?

        private enum CodingKeys: String, CodingKey {
            case audioBase64 = "audio_base64"
            case alignment
            case normalizedAlignment = "normalized_alignment"
        }
    }

    private struct CachedSpeechAsset {
        let audioData: Data
        let utterance: AvatarSpeechUtterancePayload?
    }

    @Published private(set) var isSpeakingActive = false
    @Published private(set) var currentAmplitude: Float = 0
    @Published private(set) var playbackProgress: Double = 0
    @Published private(set) var currentCharacterIndex: Int = 0
    @Published private(set) var currentSpokenText: String = ""
    
    private var audioPlayer: AVAudioPlayer?
    private var completionHandler: (() -> Void)?
    private var audioCache: [UUID: CachedSpeechAsset] = [:]
    private var currentMessageId: UUID?
    private var meterTimer: Timer?
    // Configuration service for dynamic API settings
    private let configService = ConfigurationService.shared
    private let voiceID = "aLGJLdvySgQWDnKPd2xQ" // Replace with your desired voice ID
  
    
    private override init() {
        super.init()
    }
    
    func speak(messageId: UUID, text: String, completion: (() -> Void)? = nil) {
        print("TextToSpeechService: Starting speak function for messageID: \(messageId), text length: \(text.count)")
        self.completionHandler = completion
        self.currentMessageId = messageId

        // Global fail-safe: keep remote TTS disabled unless explicitly re-enabled.
        if PreferenceStore.shared.disableRemoteTTS {
            print("TextToSpeechService: [SAFEGUARD_V3] Remote TTS disabled; skipping network call")
            endPlaybackMetrics()
            NotificationCenter.default.post(name: .ttsPlaybackStarted, object: messageId)
            completion?()
            self.completionHandler = nil
            self.currentMessageId = nil
            return
        }

        // Never call remote TTS while intro is active. This prevents quota
        // failures from blocking onboarding progression.
        if !UserDefaults.standard.bool(forKey: "hasSeenIntroVideo") {
            print("TextToSpeechService: Skipping remote TTS because intro is active")
            endPlaybackMetrics()
            NotificationCenter.default.post(name: .ttsPlaybackStarted, object: messageId)
            completion?()
            self.completionHandler = nil
            self.currentMessageId = nil
            return
        }

        if let cachedAsset = audioCache[messageId] {
            print("TextToSpeechService: Cache hit for messageID: \(messageId). Playing cached audio.")
            DispatchQueue.main.async {
                self.configureAudioSessionAndPlay(
                    data: cachedAsset.audioData,
                    for: messageId,
                    spokenText: text,
                    utterance: cachedAsset.utterance,
                    shouldCache: false
                )
            }
            return
        }
        print("TextToSpeechService: Cache miss for messageID: \(messageId). Fetching from API.")
        
        // Extract the text after ">ANS:" if present
        let textToSpeak: String
        if let ansRange = text.range(of: ">ANS:") {
            textToSpeak = String(text[ansRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            print("TextToSpeechService: Extracted text after >ANS: with length: \(textToSpeak.count)")
        } else {
            textToSpeak = text.trimmingCharacters(in: .whitespacesAndNewlines)
            print("TextToSpeechService: No >ANS: found, using full text")
        }
        
        print("TextToSpeechService: Making API request to ElevenLabs")
        let url = URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(voiceID)/with-timestamps")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue(configService.getElevenLabsAPIKey(), forHTTPHeaderField: "xi-api-key")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload = [
            "text": textToSpeak,
            "model_id": "eleven_multilingual_v2",
                "output_format": "mp3_44100_128",
                "voice_settings": [
                    "stability": 0.7,
                    "similarity_boost": 0.75,
                "style": 0.0,
                "use_speaker_boost": true
            ]
        ] as [String: Any]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            print("TextToSpeechService: Successfully prepared API request payload")
            
            // Log the actual request for debugging
            if let requestBody = String(data: request.httpBody!, encoding: .utf8) {
                print("TextToSpeechService: Request payload: \(requestBody)")
            }
            
            // Add required headers
            request.addValue("application/json", forHTTPHeaderField: "Accept")
            request.addValue("application/json", forHTTPHeaderField: "Accept")
            
            // Log all request headers for debugging
            if let headers = request.allHTTPHeaderFields {
                print("TextToSpeechService: Request headers: \(headers)")
            }
        } catch {
            print("TextToSpeechService: Failed to serialize request payload: \(error.localizedDescription)")
            self.finishDueToFailure(messageId: messageId)
            return
        }
        
        print("TextToSpeechService: Full API URL: \(url.absoluteString)")
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else {
                print("TextToSpeechService: Self reference lost in API response")
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse {
                print("TextToSpeechService: API Response Status Code: \(httpResponse.statusCode)")
                print("TextToSpeechService: Response Headers: \(httpResponse.allHeaderFields)")
                
                // Check for non-200 status codes
                guard httpResponse.statusCode == 200 else {
                    print("TextToSpeechService: API request failed with status code: \(httpResponse.statusCode)")
                    if let data = data, let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        print("TextToSpeechService: API error response: \(errorJson)")
                    }
                    if let data = data, let errorText = String(data: data, encoding: .utf8) {
                        print("TextToSpeechService: API error message: \(errorText)")
                    }
                    if let data = data,
                       let errorText = String(data: data, encoding: .utf8),
                       errorText.localizedCaseInsensitiveContains("quota_exceeded") {
                        PreferenceStore.shared.disableRemoteTTS = true
                        print("TextToSpeechService: quota exceeded -> disabling remote TTS")
                    }
                    self.finishDueToFailure(messageId: messageId)
                    return
                }

            }
            
            if let error = error {
                print("TextToSpeechService: API request failed: \(error.localizedDescription)")
                print("TextToSpeechService: Detailed error: \(error)")
                self.finishDueToFailure(messageId: messageId)
                return
            }

            guard let data = data, data.count > 0 else {
                print("TextToSpeechService: No data received from API")
                self.finishDueToFailure(messageId: messageId)
                return
            }
            
            do {
                let response = try JSONDecoder().decode(TimestampSpeechResponse.self, from: data)
                guard let audioData = Data(base64Encoded: response.audioBase64), !audioData.isEmpty else {
                    print("TextToSpeechService: Failed to decode base64 audio for messageID: \(messageId)")
                    self.finishDueToFailure(messageId: messageId)
                    return
                }

                let utterance = self.buildUtterancePayload(
                    from: response.normalizedAlignment ?? response.alignment,
                    messageId: messageId
                )

                DispatchQueue.main.async {
                    print("TextToSpeechService: Attempting to initialize audio player with \(audioData.count) bytes")
                    self.configureAudioSessionAndPlay(
                        data: audioData,
                        for: messageId,
                        spokenText: textToSpeak,
                        utterance: utterance,
                        shouldCache: true
                    )
                }
            } catch {
                print("TextToSpeechService: Failed to decode timestamped TTS response: \(error.localizedDescription)")
                self.finishDueToFailure(messageId: messageId)
            }
        }.resume()
    }
    
    func stopSpeaking() {
        print("TextToSpeechService: Stopping playback")
        if let player = audioPlayer {
            print("TextToSpeechService: Current playback state before stopping - isPlaying: \(player.isPlaying), currentTime: \(player.currentTime)")
        }
        
        if audioPlayer?.isPlaying == true {
            audioPlayer?.stop()
            print("TextToSpeechService: Playback stopped")
            audioPlayer = nil
            UnityAvatarBridge.shared.stopSpeechUtterance()
            endPlaybackMetrics()
            
            // Properly deactivate audio session with options
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                print("TextToSpeechService: Audio session deactivated successfully")
            } catch {
                print("TextToSpeechService: Failed to deactivate audio session: \(error.localizedDescription)")
                print("TextToSpeechService: Audio session deactivation error details: \(error)")
            }
            
            completionHandler?()
            completionHandler = nil
            currentMessageId = nil
        } else {
            print("TextToSpeechService: No active playback to stop")
        }
    }
    
    // MARK: - AVAudioPlayerDelegate
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        print("TextToSpeechService: Playback finished - Success: \(flag)")
        print("TextToSpeechService: Final player state - duration: \(player.duration), currentTime: \(player.currentTime)")
        
        DispatchQueue.main.async {
            // Clean up audio session with proper options
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                print("TextToSpeechService: Audio session deactivated after playback completion")
            } catch {
                print("TextToSpeechService: Failed to deactivate audio session after playback: \(error.localizedDescription)")
                print("TextToSpeechService: Audio session cleanup error details: \(error)")
            }
            
            self.completionHandler?()
            self.completionHandler = nil
            self.currentMessageId = nil
            self.endPlaybackMetrics()
            UnityAvatarBridge.shared.stopSpeechUtterance()
        }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        if let error = error {
            print("TextToSpeechService: Audio player decode error: \(error.localizedDescription)")
            print("TextToSpeechService: Detailed decode error: \(error)")
        } else {
            print("TextToSpeechService: Unknown audio player decode error occurred")
        }
        endPlaybackMetrics()
        self.finishDueToFailure()
    }

    // New private helper method
    private func finishDueToFailure(messageId: UUID? = nil) {
        let resolvedId = messageId ?? currentMessageId
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .ttsPlaybackFailed, object: resolvedId)
            self.completionHandler?()
            self.completionHandler = nil
            self.audioPlayer = nil
            self.currentMessageId = nil
            self.endPlaybackMetrics()
            UnityAvatarBridge.shared.stopSpeechUtterance()
        }
    }

    private func configureAudioSessionAndPlay(
        data: Data,
        for messageId: UUID,
        spokenText: String,
        utterance: AvatarSpeechUtterancePayload?,
        shouldCache: Bool
    ) {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            print("TextToSpeechService: Configuring audio session for messageID: \(messageId)")
            try audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
            print("TextToSpeechService: Successfully set audio session category for messageID: \(messageId)")
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
            print("TextToSpeechService: Successfully activated audio session for messageID: \(messageId)")
        } catch let error as NSError {
            print("TextToSpeechService: Failed to configure audio session for messageID: \(messageId): \(error.localizedDescription)")
            if error.code == -50 { // spezifischer Fehlercode für "Session konnte nicht aktiviert werden"
                do {
                    print("TextToSpeechService: Attempting fallback audio session configuration for messageID: \(messageId)")
                    try audioSession.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
                    try audioSession.setActive(true)
                    print("TextToSpeechService: Fallback audio session configuration successful for messageID: \(messageId)")
                } catch {
                    print("TextToSpeechService: Fallback audio session configuration also failed for messageID: \(messageId): \(error)")
                    self.finishDueToFailure(messageId: messageId)
                    return
                }
            } else {
                self.finishDueToFailure(messageId: messageId)
                return
            }
        }

        do {
            print("TextToSpeechService: Attempting to initialize audio player with \(data.count) bytes for messageID: \(messageId)")
            // Stop any currently playing audio before starting a new one.
            if self.audioPlayer?.isPlaying == true {
                self.audioPlayer?.stop()
            }
            self.audioPlayer = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.mp3.rawValue)
            self.audioPlayer?.delegate = self
            
            guard let player = self.audioPlayer else {
                print("TextToSpeechService: Failed to initialize audio player after data received for messageID: \(messageId)")
                self.finishDueToFailure(messageId: messageId)
                return
            }

            print("TextToSpeechService: Audio player duration: \(player.duration) seconds for messageID: \(messageId)")
            
            guard player.duration > 0 else {
                print("TextToSpeechService: Invalid audio duration for messageID: \(messageId)")
                self.finishDueToFailure(messageId: messageId)
                return
            }
            
            player.prepareToPlay()
            print("TextToSpeechService: Audio player prepared successfully for messageID: \(messageId)")
            
            player.volume = 1.0
            player.isMeteringEnabled = true
            if player.play() {
                print("TextToSpeechService: Audio playback started successfully for messageID: \(messageId)")
                if let utterance {
                    let startedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
                    UnityAvatarBridge.shared.playSpeechUtterance(
                        AvatarSpeechUtterancePayload(
                            baseWallClockMs: startedAtMs,
                            chars: utterance.chars,
                            charStartTimesMs: utterance.charStartTimesMs,
                            charDurationsMs: utterance.charDurationsMs,
                            revision: utterance.revision,
                            averageEnergy: utterance.averageEnergy,
                            leadTimeSeconds: utterance.leadTimeSeconds,
                            valence: utterance.valence
                        )
                    )
                } else {
                    UnityAvatarBridge.shared.stopSpeechUtterance()
                }
                beginPlaybackMetrics(for: player, spokenText: spokenText)
                // Notify observers that TTS playback has started
                NotificationCenter.default.post(name: .ttsPlaybackStarted, object: messageId)
                if shouldCache {
                    self.audioCache[messageId] = CachedSpeechAsset(audioData: data, utterance: utterance)
                    print("TextToSpeechService: Audio data cached for messageID: \(messageId)")
                }
            } else {
                print("TextToSpeechService: Audio playback failed to start for messageID: \(messageId) - isPlaying: \(player.isPlaying)")
                self.finishDueToFailure(messageId: messageId)
            }
        } catch {
            print("TextToSpeechService: Error initializing audio player for messageID: \(messageId): \(error.localizedDescription)")
            // ... (debug save logic if needed) ...
            self.finishDueToFailure(messageId: messageId)
        }
    }
    
    // Light prewarm to reduce first-play latency
    func prewarm() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
            // Do not activate here to avoid audio route changes; just setting category helps.
        } catch {
            print("TextToSpeechService: prewarm failed: \(error.localizedDescription)")
        }
    }

    private func beginPlaybackMetrics(for player: AVAudioPlayer, spokenText: String) {
        endPlaybackMetrics()

        currentSpokenText = spokenText
        currentCharacterIndex = 0
        playbackProgress = 0
        currentAmplitude = 0
        isSpeakingActive = true

        meterTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24.0, repeats: true) { [weak self, weak player] _ in
            guard let self, let player else { return }

            player.updateMeters()
            self.currentAmplitude = self.normalizedAmplitude(from: player.averagePower(forChannel: 0))

            if player.duration > 0 {
                let progress = min(1, max(0, player.currentTime / player.duration))
                self.playbackProgress = progress
                self.currentCharacterIndex = Int((Double(self.currentSpokenText.count) * progress).rounded())
            } else {
                self.playbackProgress = 0
                self.currentCharacterIndex = 0
            }
        }
    }

    private func endPlaybackMetrics() {
        meterTimer?.invalidate()
        meterTimer = nil
        isSpeakingActive = false
        currentAmplitude = 0
        playbackProgress = 0
        currentCharacterIndex = 0
        currentSpokenText = ""
    }

    private func normalizedAmplitude(from averagePower: Float) -> Float {
        guard averagePower > -80 else { return 0 }
        let linear = pow(10, averagePower / 20)
        return min(1, max(0, linear * 1.8))
    }

    private func buildUtterancePayload(
        from alignment: TimestampAlignment?,
        messageId: UUID
    ) -> AvatarSpeechUtterancePayload? {
        guard let alignment else {
            return nil
        }

        let count = min(
            alignment.characters.count,
            alignment.characterStartTimesSeconds.count,
            alignment.characterEndTimesSeconds.count
        )
        guard count > 0 else {
            return nil
        }

        let chars = Array(alignment.characters.prefix(count))
        let startTimesMs = alignment.characterStartTimesSeconds.prefix(count).map { max(0, Int(($0 * 1000).rounded())) }
        let durationsMs = zip(
            alignment.characterStartTimesSeconds.prefix(count),
            alignment.characterEndTimesSeconds.prefix(count)
        ).map { startSeconds, endSeconds in
            max(16, Int(((endSeconds - startSeconds) * 1000).rounded()))
        }

        return AvatarSpeechUtterancePayload(
            baseWallClockMs: 0,
            chars: chars,
            charStartTimesMs: startTimesMs,
            charDurationsMs: durationsMs,
            revision: Int64(messageId.uuidString.hashValue),
            averageEnergy: 0.56,
            leadTimeSeconds: 0,
            valence: 0.18
        )
    }
}
