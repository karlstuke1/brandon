import Foundation
import Supabase

@MainActor
final class IntroContentService: ObservableObject {
    static let shared = IntroContentService()

    private let supabase = SupabaseManager.shared.client

    @Published private(set) var segments: [IntroSegment] = []
    @Published private(set) var isLoaded = false

    struct IntroSegment: Codable, Identifiable, Equatable {
        let id: String                // UUID from database (as String for tolerance)
        let step: Int                 // 1, 2, or 3
        let videoURL: String          // full URL
        let thumbnailURL: String?
        let captionText: String?
        let ttsCaptionTemplate: String?
        let inputType: String         // 'none' | 'name' | 'location'
        let isActive: Bool
        let version: Int

        enum CodingKeys: String, CodingKey {
            case id
            case step
            case videoURL = "video_url"
            case thumbnailURL = "thumbnail_url"
            case captionText = "caption_text"
            case ttsCaptionTemplate = "tts_caption_template"
            case inputType = "input_type"
            case isActive = "is_active"
            case version
        }
    }

    func fetchRemote() async {
        do {
            // Fetch only active rows; order by step to get 1,2,3
            let result: [IntroSegment] = try await supabase
                .from("intro_videos")
                .select()
                .eq("is_active", value: true)
                .order("step", ascending: true)
                .execute()
                .value

            self.segments = result
            self.isLoaded = true
            print("IntroContentService: loaded \(result.count) remote intro segment(s).")
        } catch {
            print("IntroContentService: failed to fetch remote config: \(error)")
            self.segments = []
            self.isLoaded = false
        }
    }

    func urlForStep(_ step: Int) -> URL? {
        guard let s = segments.first(where: { $0.step == step }),
              let url = URL(string: s.videoURL) else { return nil }
        return url
    }

    func captionForStep(_ step: Int) -> String? {
        segments.first(where: { $0.step == step })?.captionText
    }

    /// Apply a simple template replacement for {name}
    func ttsTextForStep(_ step: Int, name: String) -> String? {
        guard let tmpl = segments.first(where: { $0.step == step })?.ttsCaptionTemplate
        else { return nil }
        return tmpl.replacingOccurrences(of: "{name}", with: name)
    }
}