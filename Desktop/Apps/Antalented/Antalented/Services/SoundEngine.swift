import AVFoundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private enum ResourceFolder {
        case ui
        case stingers
        case ambient

        var bundleSubdirectories: [String] {
            switch self {
            case .ui:
                return ["Resources/Audio/UI", "Audio/UI", "UI"]
            case .stingers:
                return ["Resources/Audio/Stingers", "Audio/Stingers", "Stingers"]
            case .ambient:
                return ["Resources/Audio/Ambient", "Audio/Ambient", "Ambient"]
            }
        }
    }

    private enum CueStyle: String {
        case cold
        case warm
        case glitch
        case shadow
    }

    private let introChance = 0.75
    private let introCooldown: TimeInterval = 0.6
    private let stingerCooldown: TimeInterval = 5.0
    private let milestoneStingerChance = 0.35
    private let lateIntroStingerChance = 0.08
    private let lateSelectionStingerChance = 0.12
    private let oneShotPoolSize = 3
    private let ambientTargetVolume: Float = 0.22

    private(set) var missingAssetsLogged = Set<String>()

    private var isConfigured = false
    private var playerPools: [String: [AVAudioPlayer]] = [:]
    private var ambientPlayer: AVAudioPlayer?
    private var ambientFadeTimer: Timer?
    private var lastVariantByFamily: [String: String] = [:]
    private var lastCuePlayedAt: [String: Date] = [:]

    private let introBanks: [CueStyle: [String]] = [
        .cold: [
            "quiz_intro_cold_01.wav",
            "quiz_intro_cold_02.wav",
            "quiz_intro_cold_03.wav"
        ],
        .warm: [
            "quiz_intro_warm_01.wav",
            "quiz_intro_warm_02.wav",
            "quiz_intro_warm_03.wav"
        ],
        .glitch: [
            "quiz_intro_glitch_01.wav",
            "quiz_intro_glitch_02.wav",
            "quiz_intro_glitch_03.wav"
        ],
        .shadow: [
            "quiz_intro_shadow_01.wav",
            "quiz_intro_shadow_02.wav",
            "quiz_intro_shadow_03.wav"
        ]
    ]

    private let selectionBanks: [CueStyle: [String]] = [
        .cold: [
            "quiz_select_cold_01.wav",
            "quiz_select_cold_02.wav",
            "quiz_select_cold_03.wav"
        ],
        .warm: [
            "quiz_select_warm_01.wav",
            "quiz_select_warm_02.wav",
            "quiz_select_warm_03.wav"
        ],
        .glitch: [
            "quiz_select_glitch_01.wav",
            "quiz_select_glitch_02.wav",
            "quiz_select_glitch_03.wav"
        ],
        .shadow: [
            "quiz_select_shadow_01.wav",
            "quiz_select_shadow_02.wav",
            "quiz_select_shadow_03.wav"
        ]
    ]

    private let slowSelectionBanks: [CueStyle: [String]] = [
        .cold: ["quiz_select_slow_cold_01.wav"],
        .warm: ["quiz_select_slow_warm_01.wav"],
        .glitch: ["quiz_select_slow_glitch_01.wav"],
        .shadow: ["quiz_select_slow_shadow_01.wav"]
    ]

    private let advanceBank = [
        "quiz_advance_01.wav",
        "quiz_advance_02.wav"
    ]

    private let stingerBank = [
        "quiz_stinger_shadow_01.wav",
        "quiz_stinger_shadow_02.wav",
        "quiz_stinger_shadow_03.wav"
    ]

    private let ambientFilename = "quiz_bed_01.m4a"

    private init() {}

    func configure() {
        guard !isConfigured else { return }

        let session = AVAudioSession.sharedInstance()

        do {
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("SoundEngine session configuration failed: \(error.localizedDescription)")
        }

        preloadPlayers()
        isConfigured = true
    }

    func startQuizAmbient() {
        if !isConfigured {
            configure()
        }

        guard let ambientPlayer else { return }

        ambientFadeTimer?.invalidate()
        ambientFadeTimer = nil

        if !ambientPlayer.isPlaying {
            ambientPlayer.currentTime = 0
            ambientPlayer.volume = 0
            ambientPlayer.numberOfLoops = -1
            ambientPlayer.play()
        }

        fadeAmbient(to: ambientTargetVolume, duration: 1.0)
    }

    func stopQuizAmbient() {
        guard let ambientPlayer, ambientPlayer.isPlaying || ambientPlayer.volume > 0 else { return }
        fadeAmbient(to: 0, duration: 0.65, stopWhenDone: true)
    }

    func playQuestionIntro(category: QuestionCategory, questionIndex: Int) {
        if !isConfigured {
            configure()
        }

        let shouldPlayIntro = questionIndex == 0 || Double.random(in: 0...1) < introChance
        let style = cueStyle(for: category)

        if shouldPlayIntro, cooldownElapsed(for: "intro_global", cooldown: introCooldown) {
            if playOneShot(
                from: introBanks[style] ?? [],
                family: "intro_\(style.rawValue)",
                folder: .ui,
                baseVolume: 0.5,
                rateRange: 0.985...1.02
            ) {
                markCuePlayed("intro_global")
            }
        }

        maybeScheduleQuestionStinger(questionIndex: questionIndex)
    }

    func playSelection(category: QuestionCategory, hesitation: TimeInterval, questionIndex: Int) {
        if !isConfigured {
            configure()
        }

        let style = cueStyle(for: category)
        let family = hesitation > 3.5 ? "select_slow_\(style.rawValue)" : "select_\(style.rawValue)"
        let bank = hesitation > 3.5 ? (slowSelectionBanks[style] ?? []) : (selectionBanks[style] ?? [])

        _ = playOneShot(
            from: bank,
            family: family,
            folder: .ui,
            baseVolume: hesitation > 3.5 ? 0.44 : 0.48,
            rateRange: hesitation > 3.5 ? 0.97...1.0 : 0.99...1.03
        )

        if questionIndex >= 10, Double.random(in: 0...1) < lateSelectionStingerChance {
            scheduleShadowStinger(after: 0.08)
        }
    }

    func playAdvance() {
        if !isConfigured {
            configure()
        }

        _ = playOneShot(
            from: advanceBank,
            family: "advance",
            folder: .ui,
            baseVolume: 0.4,
            rateRange: 0.99...1.02
        )
    }

    func stopAllIfNeeded() {
        ambientFadeTimer?.invalidate()
        ambientFadeTimer = nil

        ambientPlayer?.stop()
        ambientPlayer?.currentTime = 0
        ambientPlayer?.volume = 0

        for players in playerPools.values {
            for player in players where player.isPlaying {
                player.stop()
                player.currentTime = 0
            }
        }
    }

    private func preloadPlayers() {
        let oneShotAssets = Set(
            introBanks.values.flatMap { $0 } +
            selectionBanks.values.flatMap { $0 } +
            slowSelectionBanks.values.flatMap { $0 } +
            advanceBank +
            stingerBank
        )

        for filename in oneShotAssets {
            let folder: ResourceFolder = filename.hasPrefix("quiz_stinger_") ? .stingers : .ui
            preloadPlayerPool(filename: filename, folder: folder)
        }

        preloadAmbientPlayer()
    }

    private func preloadPlayerPool(filename: String, folder: ResourceFolder) {
        guard playerPools[filename] == nil else { return }
        guard let url = resourceURL(for: filename, folder: folder) else { return }

        var players: [AVAudioPlayer] = []

        for _ in 0..<oneShotPoolSize {
            guard let player = makeOneShotPlayer(url: url) else { continue }
            players.append(player)
        }

        if !players.isEmpty {
            playerPools[filename] = players
        }
    }

    private func preloadAmbientPlayer() {
        guard ambientPlayer == nil else { return }
        guard let url = resourceURL(for: ambientFilename, folder: .ambient) else { return }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            ambientPlayer = player
        } catch {
            logAssetIssue(key: ambientFilename, message: "SoundEngine failed to load asset: \(ambientFilename)")
        }
    }

    private func makeOneShotPlayer(url: URL) -> AVAudioPlayer? {
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.enableRate = true
            player.prepareToPlay()
            return player
        } catch {
            logAssetIssue(key: url.lastPathComponent, message: "SoundEngine failed to load asset: \(url.lastPathComponent)")
            return nil
        }
    }

    private func cueStyle(for category: QuestionCategory) -> CueStyle {
        switch category {
        case .machiavellian:
            return .cold
        case .resilience:
            return .warm
        case .cognition:
            return .glitch
        case .shadow:
            return .shadow
        }
    }

    private func playOneShot(
        from filenames: [String],
        family: String,
        folder: ResourceFolder,
        baseVolume: Float,
        rateRange: ClosedRange<Float>
    ) -> Bool {
        guard let filename = nextFilename(for: family, in: filenames) else { return false }

        if playerPools[filename] == nil {
            preloadPlayerPool(filename: filename, folder: folder)
        }

        guard let player = playerPools[filename]?.first(where: { !$0.isPlaying }) else { return false }

        player.currentTime = 0
        player.volume = jitteredVolume(around: baseVolume)
        player.rate = Float.random(in: rateRange)

        guard player.play() else { return false }

        lastVariantByFamily[family] = filename
        lastCuePlayedAt[family] = Date()
        return true
    }

    private func nextFilename(for family: String, in filenames: [String]) -> String? {
        guard !filenames.isEmpty else { return nil }
        guard filenames.count > 1, let previous = lastVariantByFamily[family] else {
            return filenames.randomElement()
        }

        let filtered = filenames.filter { $0 != previous }
        return filtered.randomElement() ?? filenames.randomElement()
    }

    private func maybeScheduleQuestionStinger(questionIndex: Int) {
        let shouldPlayStinger: Bool

        if [4, 9, 14].contains(questionIndex) {
            shouldPlayStinger = Double.random(in: 0...1) < milestoneStingerChance
        } else if questionIndex >= 10 {
            shouldPlayStinger = Double.random(in: 0...1) < lateIntroStingerChance
        } else {
            shouldPlayStinger = false
        }

        guard shouldPlayStinger else { return }
        scheduleShadowStinger(after: 0.14)
    }

    private func scheduleShadowStinger(after delay: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            guard self.cooldownElapsed(for: "stinger_global", cooldown: self.stingerCooldown) else { return }

            if self.playOneShot(
                from: self.stingerBank,
                family: "stinger_shadow",
                folder: .stingers,
                baseVolume: 0.34,
                rateRange: 0.985...1.01
            ) {
                self.markCuePlayed("stinger_global")
            }
        }
    }

    private func cooldownElapsed(for key: String, cooldown: TimeInterval) -> Bool {
        guard let lastPlayedAt = lastCuePlayedAt[key] else { return true }
        return Date().timeIntervalSince(lastPlayedAt) >= cooldown
    }

    private func markCuePlayed(_ key: String) {
        lastCuePlayedAt[key] = Date()
    }

    private func jitteredVolume(around baseVolume: Float) -> Float {
        let jitter = Float.random(in: -0.04...0.04)
        return min(max(baseVolume + jitter, 0), 1)
    }

    private func fadeAmbient(to targetVolume: Float, duration: TimeInterval, stopWhenDone: Bool = false) {
        ambientFadeTimer?.invalidate()
        ambientFadeTimer = nil

        guard let ambientPlayer else { return }

        let startingVolume = ambientPlayer.volume
        let stepCount = max(Int(duration / 0.05), 1)
        var currentStep = 0

        let timer = Timer(timeInterval: duration / Double(stepCount), repeats: true) { [weak self] timer in
            guard let self, let player = self.ambientPlayer else {
                timer.invalidate()
                return
            }

            currentStep += 1

            let progress = min(Float(currentStep) / Float(stepCount), 1)
            let easedProgress = progress * progress * (3 - (2 * progress))
            player.volume = startingVolume + ((targetVolume - startingVolume) * easedProgress)

            if progress >= 1 {
                timer.invalidate()
                self.ambientFadeTimer = nil

                if stopWhenDone {
                    player.stop()
                    player.currentTime = 0
                }
            }
        }

        ambientFadeTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func resourceURL(for filename: String, folder: ResourceFolder) -> URL? {
        let name = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension

        for subdirectory in folder.bundleSubdirectories {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory) {
                return url
            }

            if let baseURL = Bundle.main.resourceURL {
                let candidate = baseURL.appendingPathComponent(subdirectory).appendingPathComponent(filename)
                if FileManager.default.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
        }

        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            return url
        }

        if let baseURL = Bundle.main.resourceURL,
           let enumerator = FileManager.default.enumerator(at: baseURL, includingPropertiesForKeys: nil) {
            for case let fileURL as URL in enumerator where fileURL.lastPathComponent == filename {
                return fileURL
            }
        }

        logAssetIssue(key: filename, message: "SoundEngine missing asset: \(filename)")
        return nil
    }

    private func logAssetIssue(key: String, message: String) {
        guard missingAssetsLogged.insert(key).inserted else { return }
        print(message)
    }
}
