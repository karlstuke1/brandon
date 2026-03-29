import Foundation
import AVFoundation

@MainActor
final class QuizAudioDirector: NSObject {
    static let shared = QuizAudioDirector()

    private enum ResourceFolder {
        case ui
        case stingers

        var bundleSubdirectories: [String] {
            switch self {
            case .ui:
                return ["Resources/Audio/UI", "Audio/UI", "UI"]
            case .stingers:
                return ["Resources/Audio/Stingers", "Audio/Stingers", "Stingers"]
            }
        }
    }

    private var activePlayers: [AVAudioPlayer] = []
    private var throttleTimestamps: [String: Date] = [:]

    private override init() {
        super.init()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("QuizAudioDirector session error: \(error)")
        }
    }

    func playOnboardingAdvance() {
        playFirstAvailable(
            named: [
                "2574_software_interface_start.mp3",
                "quiz_intro_cold_01.wav",
                "quiz_intro_warm_01.wav"
            ],
            folder: .ui,
            volume: 0.42
        )
    }

    func playIntentToggle() {
        playFirstAvailable(
            named: [
                "2577_interface_device_click.mp3",
                "quiz_select_glitch_01.wav",
                "quiz_select_warm_01.wav"
            ],
            folder: .ui,
            volume: 0.44
        )
    }

    func playToneScrub() {
        throttle("toneScrub", minimumInterval: 0.07) { [weak self] in
            self?.playFirstAvailable(
                named: [
                    "2568_cool_interface_click_tone.mp3",
                    "quiz_select_cold_01.wav"
                ],
                folder: .ui,
                volume: 0.20
            )
        }
    }

    func playHoldCharge() {
        throttle("holdCharge", minimumInterval: 0.55) { [weak self] in
            self?.playFirstAvailable(
                named: [
                    "1107_page_forward_single_chime.mp3",
                    "quiz_select_slow_shadow_01.wav",
                    "quiz_select_slow_warm_01.wav"
                ],
                folder: .ui,
                volume: 0.28
            )
        }
    }

    func playInspectionLift() {
        throttle("inspectionLift", minimumInterval: 0.14) { [weak self] in
            self?.playFirstAvailable(
                named: [
                    "2946_virtual_quick_glitch.mp3",
                    "2595_small_electric_glitch.mp3",
                    "quiz_intro_glitch_03.wav"
                ],
                folder: .ui,
                volume: 0.34
            )
        }
    }

    func playSelection(
        style: QuizInteractionStyle,
        hesitation: TimeInterval,
        questionIndex: Int
    ) {
        switch style {
        case .duelSwipe:
            playFirstAvailable(
                named: hesitation > 2.2
                    ? ["quiz_select_slow_shadow_01.wav", "quiz_select_shadow_01.wav"]
                    : ["quiz_select_shadow_01.wav", "quiz_select_warm_02.wav"],
                folder: .ui,
                volume: 0.48
            )

        case .spectrum:
            playFirstAvailable(
                named: [
                    "2573_interface_option_select.mp3",
                    "quiz_select_cold_02.wav",
                    "quiz_select_cold_03.wav"
                ],
                folder: .ui,
                volume: 0.46
            )

        case .holdChoice:
            playFirstAvailable(
                named: [
                    "1109_select_click.mp3",
                    "quiz_select_warm_03.wav",
                    "quiz_select_shadow_02.wav"
                ],
                folder: .ui,
                volume: 0.46
            )

        case .timeline:
            playFirstAvailable(
                named: [
                    "166_fast_small_sweep_transition.mp3",
                    "quiz_select_glitch_02.wav",
                    "quiz_select_cold_01.wav"
                ],
                folder: .ui,
                volume: 0.40
            )

        case .mirrorReveal:
            playFirstAvailable(
                named: [
                    "2950_intro_text_glitch.mp3",
                    "quiz_select_glitch_03.wav",
                    "quiz_select_shadow_03.wav"
                ],
                folder: .ui,
                volume: 0.42
            )
        }

        if questionIndex == DataStore.shared.questions.count - 1 {
            playFirstAvailable(
                named: [
                    "679_glitchy_cinematic_suspense_hit.mp3",
                    "quiz_stinger_shadow_03.wav"
                ],
                folder: .stingers,
                volume: 0.40
            )
        }
    }

    func playChapterSeal(for chapter: QuizChapter) {
        switch chapter {
        case .leverage:
            playFirstAvailable(
                named: [
                    "quiz_stinger_shadow_01.wav",
                    "492_cinematic_mystery_heartbeat_transition.mp3"
                ],
                folder: .stingers,
                volume: 0.34
            )

        case .pressure:
            playFirstAvailable(
                named: [
                    "quiz_stinger_shadow_02.wav",
                    "1486_cinematic_tunnel_reverb_woosh.mp3"
                ],
                folder: .stingers,
                volume: 0.36
            )

        case .pattern:
            playFirstAvailable(
                named: [
                    "561_cinematic_horror_trailer_long_sweep.mp3",
                    "quiz_stinger_shadow_02.wav"
                ],
                folder: .stingers,
                volume: 0.34
            )

        case .shadow:
            playFirstAvailable(
                named: [
                    "1143_cinematic_whoosh_deep_impact.mp3",
                    "quiz_stinger_shadow_03.wav"
                ],
                folder: .stingers,
                volume: 0.40
            )
        }
    }

    func playPreviewEntrance() {
        playFirstAvailable(
            named: [
                "2578_opening_software_interface.mp3",
                "quiz_intro_cold_03.wav",
                "quiz_intro_glitch_02.wav"
            ],
            folder: .ui,
            volume: 0.42
        )
    }

    func playPlanSelect() {
        playFirstAvailable(
            named: [
                "click3.wav",
                "2577_interface_device_click.mp3",
                "quiz_select_warm_01.wav"
            ],
            folder: .ui,
            volume: 0.40
        )
    }

    func playPurchaseLift() {
        playFirstAvailable(
            named: [
                "1143_cinematic_whoosh_deep_impact.mp3",
                "1471_cinematic_wind_swoosh.mp3",
                "quiz_stinger_shadow_03.wav"
            ],
            folder: .stingers,
            volume: 0.44
        )
    }

    private func throttle(
        _ token: String,
        minimumInterval: TimeInterval,
        action: () -> Void
    ) {
        let now = Date()
        if let lastPlayed = throttleTimestamps[token],
           now.timeIntervalSince(lastPlayed) < minimumInterval {
            return
        }

        throttleTimestamps[token] = now
        action()
    }

    private func playFirstAvailable(named resources: [String], folder: ResourceFolder, volume: Float) {
        for resource in resources {
            if play(resource: resource, folder: folder, volume: volume) {
                return
            }
        }
    }

    @discardableResult
    private func play(resource: String, folder: ResourceFolder, volume: Float) -> Bool {
        pruneFinishedPlayers()

        let parts = resource.split(separator: ".", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let url = resourceURL(for: parts[0], extension: parts[1], folder: folder) else {
            return false
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = volume
            player.prepareToPlay()
            player.play()
            activePlayers.append(player)
            return true
        } catch {
            print("QuizAudioDirector player error for \(resource): \(error)")
            return false
        }
    }

    private func resourceURL(for name: String, extension ext: String, folder: ResourceFolder) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            return url
        }

        for subdirectory in folder.bundleSubdirectories {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory) {
                return url
            }
        }

        return nil
    }

    private func pruneFinishedPlayers() {
        activePlayers.removeAll { !$0.isPlaying }
    }
}
