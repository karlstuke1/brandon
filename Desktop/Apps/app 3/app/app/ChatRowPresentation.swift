import Foundation

struct ChatRowPresentation: Equatable {
    let id: UUID
    let showsTimestamp: Bool
    let formattedTimestamp: String
    let shouldAnimateInsertion: Bool

    static func makeMap(
        for messages: [ChatMessage],
        previousCount: Int,
        formatter: DateFormatter = .chatTimestamp
    ) -> [UUID: ChatRowPresentation] {
        var map: [UUID: ChatRowPresentation] = [:]
        map.reserveCapacity(messages.count)

        let wasInitialLoad = previousCount == 0
        for (index, message) in messages.enumerated() {
            let isNewest = index == messages.count - 1
            let showsTimestamp = (index % 5 == 4) || isNewest
            let shouldAnimateInsertion = !wasInitialLoad && index >= previousCount
            map[message.id] = ChatRowPresentation(
                id: message.id,
                showsTimestamp: showsTimestamp,
                formattedTimestamp: formatter.string(from: message.createdAt),
                shouldAnimateInsertion: shouldAnimateInsertion
            )
        }

        return map
    }
}

private extension DateFormatter {
    static let chatTimestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()
}
