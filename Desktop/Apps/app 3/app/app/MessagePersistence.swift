import Foundation

actor MessagePersistence {
    static let shared = MessagePersistence()

    private var pendingWrites = 0

    private init() {}

    func queueDepth() -> Int {
        pendingWrites
    }

    func saveMessages(_ messages: [ChatMessage], to fileURL: URL) async {
        await saveMessages(messages, sceneReferences: [:], to: fileURL)
    }

    func saveMessages(
        _ messages: [ChatMessage],
        sceneReferences: [UUID: Bool],
        to fileURL: URL
    ) async {
        let startedAt = CFAbsoluteTimeGetCurrent()
        pendingWrites += 1
        await publishQueueDepth()

        defer {
            pendingWrites -= 1
            Task { await self.publishQueueDepth() }
        }

        do {
            let payloadMessages = messages.map { message -> [String: Any] in
                var dict: [String: Any] = [
                    "id": message.id.uuidString,
                    "role": message.role.rawValue,
                    "content": message.content,
                    "createdAt": message.createdAt.timeIntervalSince1970
                ]

                if let media = message.mediaAttachment {
                    dict["mediaAttachment"] = [
                        "id": media.id,
                        "url": media.url,
                        "type": media.type.rawValue,
                        "thumbnailUrl": media.thumbnailUrl as Any,
                        "caption": media.caption as Any
                    ]
                }

                if let reply = message.replyTo {
                    dict["replyTo"] = [
                        "messageId": reply.messageId.uuidString,
                        "author": reply.author,
                        "excerpt": reply.excerpt
                    ]
                }

                return dict
            }

            let data: Data
            if sceneReferences.isEmpty {
                data = try JSONSerialization.data(withJSONObject: payloadMessages, options: [])
            } else {
                let refs = Dictionary(uniqueKeysWithValues: sceneReferences.map { ($0.key.uuidString, $0.value) })
                let container: [String: Any] = [
                    "messages": payloadMessages,
                    "auraSceneRefs": refs
                ]
                data = try JSONSerialization.data(withJSONObject: container, options: [])
            }
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("MessagePersistence: save failed: \(error.localizedDescription)")
        }

        let durationMs = (CFAbsoluteTimeGetCurrent() - startedAt) * 1000
        await MainActor.run {
            PerformanceMonitor.shared.recordLatency(.persistenceSave, durationMs)
        }
    }

    func loadMessages(from fileURL: URL) async -> [ChatMessage] {
        let payload = await loadConversation(from: fileURL)
        return payload.messages
    }

    func loadConversation(from fileURL: URL) async -> (messages: [ChatMessage], sceneReferences: [UUID: Bool]) {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return ([], [:]) }

        do {
            let data = try Data(contentsOf: fileURL)
            guard !data.isEmpty else { return ([], [:]) }
            return try parseConversation(from: data)
        } catch {
            print("MessagePersistence: load failed: \(error.localizedDescription)")
            return ([], [:])
        }
    }

    private func parseConversation(from data: Data) throws -> (messages: [ChatMessage], sceneReferences: [UUID: Bool]) {
        let object = try JSONSerialization.jsonObject(with: data)
        let rawMessages: [[String: Any]]
        var sceneReferences: [UUID: Bool] = [:]

        if let legacyArray = object as? [[String: Any]] {
            rawMessages = legacyArray
        } else if let container = object as? [String: Any],
                  let messages = container["messages"] as? [[String: Any]] {
            rawMessages = messages
            if let refs = container["auraSceneRefs"] as? [String: Any] {
                for (key, value) in refs {
                    guard let uuid = UUID(uuidString: key), let boolValue = value as? Bool else { continue }
                    sceneReferences[uuid] = boolValue
                }
            }
        } else {
            return ([], [:])
        }

        var result: [ChatMessage] = []
        result.reserveCapacity(rawMessages.count)

        for item in rawMessages {
            guard
                let idString = item["id"] as? String,
                let id = UUID(uuidString: idString),
                let roleRaw = item["role"] as? String,
                let role = ChatMessage.Role(rawValue: roleRaw),
                let content = item["content"] as? String
            else {
                continue
            }

            let createdAt = Date(timeIntervalSince1970: item["createdAt"] as? TimeInterval ?? Date().timeIntervalSince1970)

            var mediaAttachment: ChatMessage.MediaAttachment?
            if let mediaDict = item["mediaAttachment"] as? [String: Any],
               let mediaId = mediaDict["id"] as? String,
               let mediaUrl = mediaDict["url"] as? String,
               let mediaTypeRaw = mediaDict["type"] as? String,
               let mediaType = ChatMessage.MediaAttachment.MediaType(rawValue: mediaTypeRaw) {
                mediaAttachment = ChatMessage.MediaAttachment(
                    id: mediaId,
                    url: mediaUrl,
                    type: mediaType,
                    thumbnailUrl: mediaDict["thumbnailUrl"] as? String,
                    caption: mediaDict["caption"] as? String
                )
            }

            var replyTo: ChatMessage.ReplyReference?
            if let replyDict = item["replyTo"] as? [String: Any],
               let replyIdString = replyDict["messageId"] as? String,
               let replyId = UUID(uuidString: replyIdString),
               let author = replyDict["author"] as? String,
               let excerpt = replyDict["excerpt"] as? String {
                replyTo = ChatMessage.ReplyReference(
                    messageId: replyId,
                    author: author,
                    excerpt: excerpt
                )
            }

            result.append(
                ChatMessage(
                    id: id,
                    role: role,
                    content: content,
                    mediaAttachment: mediaAttachment,
                    createdAt: createdAt,
                    replyTo: replyTo
                )
            )
        }

        return (result, sceneReferences)
    }

    private func publishQueueDepth() async {
        let depth = pendingWrites
        await MainActor.run {
            PerformanceMonitor.shared.setPersistenceQueueDepth(depth)
        }
    }
}
