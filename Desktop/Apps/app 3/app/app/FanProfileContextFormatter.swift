import Foundation

enum FanProfileContextFormatter {
    static func buildSection(from profile: FanProfile?) -> String {
        guard let profile else {
            return ""
        }

        var parts: [String] = []

        let summary = profile.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty {
            parts.append("### Fan Profile Summary (from previous chats) ###\n\(summary)")
        }

        let psych = profile.psychProfile.trimmingCharacters(in: .whitespacesAndNewlines)
        if !psych.isEmpty {
            parts.append(
                """
                ### Psych Profile ###
                \(psych)
                """
            )
        }

        if !profile.name.isEmpty
            || profile.age > 0
            || !profile.job.isEmpty
            || !profile.location.isEmpty
            || profile.relationship != .friend
        {
            parts.append(
                """
                #Fan Provided Details#
                Name: \(profile.name)
                Age: \(profile.age > 0 ? String(profile.age) : "Not Provided")
                Occupation: \(profile.job.isEmpty ? "Not Provided" : profile.job)
                Location: \(profile.location.isEmpty ? "Not Provided" : profile.location)
                Relationship Preference: \(profile.relationship.promptValue)
                ###
                """
            )
        }

        return parts.joined(separator: "\n\n")
    }
}
