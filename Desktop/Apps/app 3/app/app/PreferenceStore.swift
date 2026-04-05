//
//  PreferenceStore.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import Foundation
import SwiftUI

enum FanRelationshipType: String, Codable, CaseIterable, Identifiable {
    case friend
    case girlfriend
    case wife
    case classmate

    var id: String { rawValue }

    var requiresSubscription: Bool {
        self != .friend
    }

    var promptValue: String {
        switch self {
        case .friend:
            return "Friend"
        case .girlfriend:
            return "Girlfriend"
        case .wife:
            return "Wife"
        case .classmate:
            return "Classmate"
        }
    }
}

enum AppPrimaryLanguage: String, Codable, CaseIterable, Identifiable {
    case english
    case korean
    case japanese

    var id: String { rawValue }

    static var currentResolved: AppPrimaryLanguage {
        PreferenceStore.shared.primaryLanguage ?? .english
    }

    private func localized(_ english: String, _ korean: String, _ japanese: String) -> String {
        switch self {
        case .english:
            return english
        case .korean:
            return korean
        case .japanese:
            return japanese
        }
    }

    var displayName: String {
        switch self {
        case .english:
            return "English"
        case .korean:
            return "Korean"
        case .japanese:
            return "Japanese"
        }
    }

    var nativeLabel: String {
        switch self {
        case .english:
            return "English"
        case .korean:
            return "한국어"
        case .japanese:
            return "日本語"
        }
    }

    var moodHappyText: String {
        localized("Happy", "기분 좋아요", "ごきげん")
    }

    var moodThinkingText: String {
        localized("Thinking", "생각 중", "考え中")
    }

    var moodMissingText: String {
        localized("Misses you", "보고 싶어요", "恋しい")
    }

    var callLioraLabel: String {
        localized("Call Liora", "리오라에게 전화", "リオラに電話")
    }

    var editProfileLabel: String {
        localized("Edit Profile", "프로필 수정", "プロフィールを編集")
    }

    var deleteProfileLabel: String {
        localized("Delete Profile", "프로필 삭제", "プロフィールを削除")
    }

    var deleteProfileTitle: String {
        localized("Delete Profile?", "프로필을 삭제할까요?", "プロフィールを削除しますか？")
    }

    var deleteProfileMessage: String {
        localized(
            "Are you sure you want to delete the fan profile? This cannot be undone.",
            "팬 프로필을 삭제하시겠어요? 이 작업은 되돌릴 수 없어요.",
            "ファンプロフィールを削除しますか？この操作は元に戻せません。"
        )
    }

    var cancelLabel: String {
        localized("Cancel", "취소", "キャンセル")
    }

    var saveLabel: String {
        localized("Save", "저장", "保存")
    }

    var deleteLabel: String {
        localized("Delete", "삭제", "削除")
    }

    var doneLabel: String {
        localized("Done", "완료", "完了")
    }

    var chatLabel: String {
        localized("Chat", "채팅", "チャット")
    }

    var sceneLabel: String {
        localized("Scene", "장면", "シーン")
    }

    var showChatMessagesAccessibilityLabel: String {
        localized("Show chat messages", "채팅 보기", "チャットを表示")
    }

    var hideChatShowSceneAccessibilityLabel: String {
        localized("Hide chat messages and show scene", "채팅을 숨기고 장면 보기", "チャットを隠してシーンを表示")
    }

    var turnOnVoicePlaybackLabel: String {
        localized("Turn on voice playback", "음성 재생 켜기", "音声再生をオン")
    }

    var turnOffVoicePlaybackLabel: String {
        localized("Turn off voice playback", "음성 재생 끄기", "音声再生をオフ")
    }

    var personalizingLabel: String {
        localized("Personalizing…", "개인화 중…", "パーソナライズ中…")
    }

    var voiceCallsUnavailableLabel: String {
        localized(
            "Voice calls are unavailable right now. You can keep chatting in text.",
            "지금은 음성 통화를 사용할 수 없어요. 텍스트 채팅은 계속할 수 있어요.",
            "現在は音声通話を利用できません。テキストチャットはそのまま続けられます。"
        )
    }

    var microphoneAccessRequiredForCallsLabel: String {
        localized(
            "Microphone access is required for calls.",
            "통화를 하려면 마이크 권한이 필요해요.",
            "通話にはマイクの許可が必要です。"
        )
    }

    var yourFanProfileTitle: String {
        localized("Your Fan Profile", "내 팬 프로필", "あなたのファンプロフィール")
    }

    var fanProfileSubtitle: String {
        localized(
            "Tell us about yourself to personalize your experience",
            "더 개인화된 경험을 위해 자신에 대해 알려주세요",
            "体験をよりパーソナルにするために、あなたのことを教えてください"
        )
    }

    var nameTitle: String { localized("Name", "이름", "名前") }
    var namePlaceholder: String { localized("Enter your name", "이름을 입력하세요", "名前を入力") }
    var ageTitle: String { localized("Age", "나이", "年齢") }
    var agePlaceholder: String { localized("Enter your age", "나이를 입력하세요", "年齢を入力") }
    var locationTitle: String { localized("Location", "지역", "居住地") }
    var locationPlaceholder: String { localized("Where do you live?", "어디에 살고 있나요?", "どこに住んでいますか？") }
    var jobTitle: String { localized("Job", "직업", "仕事") }
    var jobPlaceholder: String { localized("What do you do?", "무슨 일을 하나요?", "どんな仕事をしていますか？") }
    var saveProfileLabel: String { localized("Save Profile", "프로필 저장", "プロフィールを保存") }
    var incompleteProfileTitle: String { localized("Incomplete Profile", "프로필이 완전하지 않아요", "プロフィールが未完成です") }
    var okLabel: String { localized("OK", "확인", "OK") }

    var editProfileTitle: String { localized("Edit Profile", "프로필 수정", "プロフィールを編集") }
    var profileSettingsTitle: String { localized("Profile Settings", "프로필 설정", "プロフィール設定") }
    var profileSettingsSubtitle: String {
        localized(
            "Update personal details, notes, and the language the app should use.",
            "개인 정보, 메모, 그리고 앱이 사용할 언어를 변경하세요.",
            "個人情報、メモ、アプリが使用する言語を変更できます。"
        )
    }
    var personalDetailsSectionTitle: String { localized("Personal Details", "개인 정보", "個人情報") }
    var personalDetailsSectionSubtitle: String {
        localized(
            "These help the assistant keep the conversation personal.",
            "이 정보는 대화를 더 개인적으로 만드는 데 사용돼요.",
            "この情報で会話をよりパーソナルにできます。"
        )
    }
    var preferredLanguageSectionTitle: String { localized("Preferred Language", "선호 언어", "優先言語") }
    var preferredLanguageSectionSubtitle: String {
        localized(
            "This controls the default language for chat, calls, and the starter message.",
            "채팅, 통화, 첫 인사말의 기본 언어를 설정해요.",
            "チャット、通話、最初のメッセージの既定言語を設定します。"
        )
    }
    var relationshipSectionTitle: String { localized("Relationship", "관계", "関係") }
    var relationshipSectionSubtitle: String {
        localized(
            "Friend is the default. Other relationship modes unlock with premium.",
            "친구가 기본값이고, 다른 관계 모드는 프리미엄에서 열려요.",
            "友だちが初期設定で、他の関係モードはプレミアムで解放されます。"
        )
    }
    var relationshipCurrentSelectionLabel: String { localized("Current", "현재", "現在") }
    var premiumLockedLabel: String { localized("Premium", "프리미엄", "プレミアム") }
    var notesSectionTitle: String { localized("Notes", "메모", "メモ") }
    var notesSectionSubtitle: String {
        localized(
            "Anything worth remembering for more tailored chats later.",
            "나중에 더 맞춤형 대화를 위해 기억해두고 싶은 내용이에요.",
            "今後もっと合わせた会話のために覚えておきたい内容です。"
        )
    }
    var notesPlaceholder: String {
        localized(
            "Add any context you want the app to remember...",
            "앱이 기억했으면 하는 내용을 적어주세요...",
            "アプリに覚えておいてほしいことを書いてください…"
        )
    }

    var promptInstruction: String {
        switch self {
        case .english:
            return "The user's preferred primary language is English. Reply in English by default unless the user clearly asks to switch languages."
        case .korean:
            return "The user's preferred primary language is Korean. Reply in natural Korean by default unless the user clearly asks to switch languages. Use Hangul rather than romanization unless the user explicitly asks for romanized Korean."
        case .japanese:
            return "The user's preferred primary language is Japanese. Reply in natural Japanese by default unless the user clearly asks to switch languages. Use normal Japanese script rather than romanization unless the user explicitly asks for romaji."
        }
    }

    var voiceContextInstruction: String {
        switch self {
        case .english:
            return "The user's preferred primary language is English. Speak in English by default unless the user clearly asks to switch languages."
        case .korean:
            return "The user's preferred primary language is Korean. Speak in natural Korean by default unless the user clearly asks to switch languages."
        case .japanese:
            return "The user's preferred primary language is Japanese. Speak in natural Japanese by default unless the user clearly asks to switch languages."
        }
    }

    func initialGreeting(for fanName: String?) -> String {
        let trimmedName = fanName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        switch self {
        case .english:
            if trimmedName.isEmpty {
                return "Hey... so what are you doing now?"
            }
            return "Hey \(trimmedName)... so what are you doing now?"
        case .korean:
            if trimmedName.isEmpty {
                return "헤이... 지금 뭐 하고 있어?"
            }
            return "\(trimmedName)... 지금 뭐 하고 있어?"
        case .japanese:
            if trimmedName.isEmpty {
                return "ねえ…今何してるの？"
            }
            return "\(trimmedName)…今何してるの？"
        }
    }

    func relationshipOptionLabel(_ relationship: FanRelationshipType) -> String {
        switch relationship {
        case .friend:
            return localized("Friend", "친구", "友だち")
        case .girlfriend:
            return localized("Girlfriend", "여자친구", "彼女")
        case .wife:
            return localized("Wife", "아내", "妻")
        case .classmate:
            return localized("Classmate", "같은 반 친구", "クラスメイト")
        }
    }
}

/// Represents a user's fan profile
struct FanProfile: Codable, Equatable {
    var id: UUID = .init()
    var name: String
    var age: Int
    var location: String
    var job: String
    var notes: String = ""
    var psychProfile: String = ""
    var relationship: FanRelationshipType = .friend

    init(
        id: UUID = .init(),
        name: String,
        age: Int,
        location: String,
        job: String,
        notes: String = "",
        psychProfile: String = "",
        relationship: FanRelationshipType = .friend
    ) {
        self.id = id
        self.name = name
        self.age = age
        self.location = location
        self.job = job
        self.notes = notes
        self.psychProfile = psychProfile
        self.relationship = relationship
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case age
        case location
        case job
        case notes
        case psychProfile
        case relationship
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        age = try container.decodeIfPresent(Int.self, forKey: .age) ?? 0
        location = try container.decodeIfPresent(String.self, forKey: .location) ?? ""
        job = try container.decodeIfPresent(String.self, forKey: .job) ?? ""
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        psychProfile = try container.decodeIfPresent(String.self, forKey: .psychProfile) ?? ""
        relationship = try container.decodeIfPresent(FanRelationshipType.self, forKey: .relationship) ?? .friend
    }
    
    // Default empty profile
    static let empty = FanProfile(name: "", age: 0, location: "", job: "")
}

class PreferenceStore {
    static let shared = PreferenceStore()
    
    /// The file URL where we store the edited responses (JSON Lines format).
    var exportFileURL: URL?
    
    /// The file URL where we store chat messages
    private var messagesFileURL: URL?
    
    /// The file URL where we store the fan profile
    private var profileFileURL: URL?
    
    /// Flag to check if this is the first launch
    private let firstLaunchKey = "HasLaunchedBefore"

    /// Key for storing the voice-only preference
    private let prefersVoiceOnlyKey = "PrefersVoiceOnly"
    /// Key for disabling remote TTS network calls (fallback-safe mode).
    private let disableRemoteTTSKey = "DisableRemoteTTS"
    /// Key for the user's primary conversation language.
    private let primaryLanguageKey = "PrimaryConversationLanguage"
    
    /// Key for storing the last user message timestamp
    private let lastUserMessageTimestampKey = "LastUserMessageTimestamp"

    /// Check if this is the first launch of the app
    var isFirstLaunch: Bool {
        get {
            !UserDefaults.standard.bool(forKey: firstLaunchKey)
        }
    }
    
    /// Whether the user prefers voice-only messages from the assistant (defaults to true).
    var prefersVoiceOnly: Bool {
        get {
            UserDefaults.standard.bool(forKey: prefersVoiceOnlyKey) // Now defaults to true if not set, due to registration
        }
        set {
            UserDefaults.standard.set(newValue, forKey: prefersVoiceOnlyKey)
        }
    }

    /// Whether remote ElevenLabs TTS calls are disabled.
    var disableRemoteTTS: Bool {
        get {
            UserDefaults.standard.bool(forKey: disableRemoteTTSKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: disableRemoteTTSKey)
        }
    }

    var primaryLanguage: AppPrimaryLanguage? {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: primaryLanguageKey) else {
                return nil
            }
            return AppPrimaryLanguage(rawValue: rawValue)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.rawValue, forKey: primaryLanguageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: primaryLanguageKey)
            }
        }
    }
    
    /// The timestamp of the last user message
    var lastUserMessageTimestamp: Date? {
        get {
            let timestamp = UserDefaults.standard.double(forKey: lastUserMessageTimestampKey)
            return timestamp > 0 ? Date(timeIntervalSince1970: timestamp) : nil
        }
        set {
            if let date = newValue {
                UserDefaults.standard.set(date.timeIntervalSince1970, forKey: lastUserMessageTimestampKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastUserMessageTimestampKey)
            }
        }
    }
    
    /// Calculates the mood state based on the last user message timestamp
    enum MoodState {
        case happy
        case thinking
        case missing
        
        var displayText: String {
            switch self {
            case .happy: return AppPrimaryLanguage.currentResolved.moodHappyText
            case .thinking: return AppPrimaryLanguage.currentResolved.moodThinkingText
            case .missing: return AppPrimaryLanguage.currentResolved.moodMissingText
            }
        }
        
        var indicatorColor: Color {
            switch self {
            case .happy: return .green
            case .thinking: return Color(hex: "FFA500") // Orange
            case .missing: return Color(hex: "FFD700") // Gold/Yellow
            }
        }
    }
    
    /// Get the current mood state based on user activity
    func getCurrentMoodState() -> MoodState {
        guard let lastMessageDate = lastUserMessageTimestamp else {
            return .happy // Default to happy if no messages yet
        }
        
        let timeElapsed = Date().timeIntervalSince(lastMessageDate)
        let hoursElapsed = timeElapsed / 3600
        
        if hoursElapsed < 24 {
            return .happy
        } else if hoursElapsed < 48 {
            return .thinking
        } else {
            return .missing
        }
    }
    
    /// Update the last user message timestamp to now
    func updateLastUserMessageTimestamp() {
        lastUserMessageTimestamp = Date()
    }

    /// Mark the app as launched
    func markAppAsLaunched() {
        UserDefaults.standard.set(true, forKey: firstLaunchKey)
    }
    
    private init() {
        // Register default values
        UserDefaults.standard.register(defaults: [
            prefersVoiceOnlyKey: true,
            disableRemoteTTSKey: false
        ])
        
        let fileManager = FileManager.default
        if let docsDir = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            // Setup export file URL
            let exportURL = docsDir.appendingPathComponent("EditedResponses.jsonl")
            exportFileURL = exportURL
            
            // Setup messages file URL
            let messagesURL = docsDir.appendingPathComponent("ChatMessages.json")
            messagesFileURL = messagesURL
            
            // Setup profile file URL
            let profileURL = docsDir.appendingPathComponent("FanProfile.json")
            profileFileURL = profileURL
            
            // Create the export file if it does not exist
            if !fileManager.fileExists(atPath: exportURL.path) {
                // Create file with proper type for JSONL
                fileManager.createFile(atPath: exportURL.path, contents: nil, attributes: [
                    FileAttributeKey.type: "public.text",
                    FileAttributeKey.hfsTypeCode: "TEXT"
                ])
                
                // Set file type
                do {
                    try (exportURL as NSURL).setResourceValue("public.text", forKey: .typeIdentifierKey)
                } catch {
                    print("Failed to set file type attributes: \(error.localizedDescription)")
                }
            }
        }
    }
    
    /// Save the original vs. edited AI response as a training record in JSONL format.
    /// - Parameters:
    ///   - conversation: The entire chat so far (system/user/assistant). We will only include messages
    ///                   up to and including the edited assistant message.
    ///   - originalResponse: The AI's first response (the "rejected" answer).
    ///   - newResponse: The user's corrected text (the "preferred" answer).
    func saveEditedResponse(conversation: [ChatMessage], originalResponse: String, newResponse: String) {
        guard let fileURL = exportFileURL else { return }
        
        // Build the "messages" array for this training example
        var messagesArray = [[String: String]]()
        
        // First, find the system message (should be first in ChatViewModel.allMessages)
        if let systemMessage = conversation.first(where: { $0.role == .system }) {
            messagesArray.append([
                "role": systemMessage.role.rawValue,
                "content": systemMessage.content
            ])
        }
        
        // Include each message until we reach the *edited assistant message*
        for msg in conversation {
            // Skip system messages as we've already handled them
            if msg.role == .system { continue }
            
            messagesArray.append([
                "role": msg.role.rawValue,
                "content": msg.content
            ])
            
            // Stop once we've included the newly edited assistant message
            if msg.role == .assistant && msg.content == newResponse {
                break
            }
        }
        
        // Create the final JSON object with "messages" + "rejected_message"
        let record: [String: Any] = [
            "messages": messagesArray,
            "rejected_message": [
                "role": "assistant",
                "content": originalResponse
            ]
        ]
        
        // Encode to JSON, then append as one line in the .jsonl file
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
            if var jsonLine = String(data: jsonData, encoding: .utf8) {
                // Remove any newlines within the JSON to ensure it's a single line
                jsonLine = jsonLine.replacingOccurrences(of: "\n", with: " ")
                jsonLine.append("\n")  // Add the newline delimiter
                
                if let handle = try? FileHandle(forWritingTo: fileURL) {
                    handle.seekToEndOfFile()
                    if let dataToWrite = jsonLine.data(using: .utf8) {
                        handle.write(dataToWrite)
                        
                        // Ensure file type is set
                        try (fileURL as NSURL).setResourceValue("public.text", forKey: .typeIdentifierKey)
                    }
                    handle.closeFile()
                }
            }
        } catch {
            print("Failed to save edited response: \(error.localizedDescription)")
        }
    }
    
    /// Saves chat messages to persistent storage
    /// - Parameter messages: The array of chat messages to save
    func saveMessages(_ messages: [ChatMessage]) {
        saveConversation(messages, sceneReferences: [:])
    }

    /// Saves chat messages with optional AURA scene references.
    func saveConversation(_ messages: [ChatMessage], sceneReferences: [UUID: Bool]) {
        guard let fileURL = messagesFileURL else {
            print("Error: Messages file URL is nil")
            return
        }
        Task.detached(priority: .utility) {
            await MessagePersistence.shared.saveMessages(messages, sceneReferences: sceneReferences, to: fileURL)
        }
    }

    /// Loads chat messages from persistent storage
    /// - Returns: An array of chat messages
    @available(*, deprecated, message: "Use loadMessagesAsync() to avoid blocking startup/UI.")
    func loadMessages() -> [ChatMessage] {
        print("PreferenceStore.loadMessages() is deprecated; use loadMessagesAsync().")
        return []
    }

    /// Loads chat messages asynchronously from persistent storage.
    func loadMessagesAsync() async -> [ChatMessage] {
        let payload = await loadConversationAsync()
        return payload.messages
    }

    /// Loads chat messages and scene references asynchronously from persistent storage.
    func loadConversationAsync() async -> (messages: [ChatMessage], sceneReferences: [UUID: Bool]) {
        guard let fileURL = messagesFileURL else {
            print("Error: Messages file URL is nil")
            return ([], [:])
        }

        return await MessagePersistence.shared.loadConversation(from: fileURL)
    }
    
    /// Saves the fan profile to persistent storage
    /// - Parameter profile: The fan profile to save
    func saveFanProfile(_ profile: FanProfile) {
        guard let fileURL = profileFileURL else {
            print("Error: Profile file URL is nil")
            return
        }
        
        // Ensure the directory exists
        if let directory = fileURL.deletingLastPathComponent().path as String? {
            if !FileManager.default.fileExists(atPath: directory) {
                do {
                    try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true, attributes: nil)
                } catch {
                    print("Failed to create directory for fan profile: \(error.localizedDescription)")
                }
            }
        }
        
        do {
            // Convert profile to JSON data
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(profile)
            
            // Write to file
            try data.write(to: fileURL, options: .atomic)
            
            print("Successfully saved fan profile")
        } catch {
            print("Failed to save fan profile: \(error.localizedDescription)")
        }
    }
    
    /// Loads the fan profile from persistent storage
    /// - Returns: The fan profile, or an empty profile if none exists
    func loadFanProfile() -> FanProfile? {
        guard let fileURL = profileFileURL else {
            print("Error: Profile file URL is nil")
            return nil
        }
        
        do {
            // Check if file exists
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                print("Profile file does not exist yet - returning nil")
                return nil
            }
            
            // Read data from file
            let data = try Data(contentsOf: fileURL)
            
            // Parse JSON
            let decoder = JSONDecoder()
            let profile = try decoder.decode(FanProfile.self, from: data)
            
            print("Successfully loaded fan profile")
            return profile
        } catch {
            print("Failed to load fan profile: \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Deletes the fan profile file from persistent storage
    func deleteFanProfile() {
        guard let fileURL = profileFileURL else {
            print("Error: Profile file URL is nil, cannot delete.")
            return
        }
        
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: fileURL.path) {
            do {
                try fileManager.removeItem(at: fileURL)
                print("Successfully deleted fan profile file.")
            } catch {
                print("Failed to delete fan profile file: \(error.localizedDescription)")
            }
        } else {
            print("Profile file does not exist, nothing to delete.")
        }
    }

    // ---------- auxiliary blobs (context.json, etc.)
    func saveAuxiliary(data: Data, named name: String) {
        guard let url = fileURL(name) else { 
            print("⚠️ PreferenceStore: Could not get file URL for \(name)")
            return
        }
        do {
            try data.write(to: url, options: .atomic)
            print("PreferenceStore: Successfully saved auxiliary data to \(name)")
        } catch {
            print("⚠️ PreferenceStore: Failed to save auxiliary data \(name): \(error.localizedDescription)")
        }
    }

    func loadAuxiliary(named name: String) -> Data? {
        guard let url = fileURL(name) else { 
             print("⚠️ PreferenceStore: Could not get file URL for \(name)")
            return nil
        }
        do {
            let data = try Data(contentsOf: url)
            print("PreferenceStore: Successfully loaded auxiliary data from \(name)")
            return data
        } catch {
             print("⚠️ PreferenceStore: Failed to load auxiliary data \(name): \(error.localizedDescription)")
            return nil
        }
    }

    // ---------- internal helper
    private func fileURL(_ name: String) -> URL? {
        FileManager.default.urls(for: .documentDirectory,
                                 in: .userDomainMask).first?
        .appendingPathComponent(name)
    }
}

/// Extension to provide safe array subscripting
extension Array {
    /// Safe subscript that returns nil instead of crashing on out-of-bounds access
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Notification helper
extension Notification.Name {
    static let fanProfileDidUpdate = Notification.Name("fanProfileDidUpdate")
    static let psychProfileStarted = Notification.Name("psychProfileStarted")
    static let psychProfileFinished = Notification.Name("psychProfileFinished")
    static let ttsPlaybackStarted   = Notification.Name("ttsPlaybackStarted")
    static let ttsPlaybackFailed    = Notification.Name("ttsPlaybackFailed")
    static let voiceCallUnavailable = Notification.Name("voiceCallUnavailable")
}
