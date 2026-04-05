//
//  ChatMessage.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import Foundation

/// Model for a chat message
struct ChatMessage: Identifiable, Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable {
        case system
        case user
        case assistant
    }
    
    /// Media attachment for messages
    struct MediaAttachment: Codable, Equatable, Sendable {
        let id: String
        let url: String
        let type: MediaType
        let thumbnailUrl: String?
        let caption: String?

        enum MediaType: String, Codable, Sendable {
            case image
            case video
        }
    }
    
    /// Reply reference metadata for quoted messages
    struct ReplyReference: Codable, Equatable, Sendable {
        let messageId: UUID
        let author: String
        let excerpt: String
    }
    
    let id: UUID
    var role: Role
    var content: String
    var mediaAttachment: MediaAttachment?
    var createdAt: Date
    var replyTo: ReplyReference?
    
    init(role: Role, content: String, mediaAttachment: MediaAttachment? = nil, createdAt: Date = Date(), replyTo: ReplyReference? = nil) {
        self.id = UUID()
        self.role = role
        self.content = content.isEmpty ? "(empty message)" : content
        self.mediaAttachment = mediaAttachment
        self.createdAt = createdAt
        self.replyTo = replyTo
    }
    
    /// Custom initializer that allows setting a specific UUID
    /// Used primarily when loading messages from storage
    init(id: UUID, role: Role, content: String, mediaAttachment: MediaAttachment? = nil, createdAt: Date = Date(), replyTo: ReplyReference? = nil) {
        self.id = id
        self.role = role
        self.content = content.isEmpty ? "(empty message)" : content
        self.mediaAttachment = mediaAttachment
        self.createdAt = createdAt
        self.replyTo = replyTo
    }
    
    /// Helper method to create a safe copy of a message
    static func safeCopy(from message: ChatMessage) -> ChatMessage {
        return ChatMessage(
            id: message.id,
            role: message.role,
            content: message.content.isEmpty ? "(empty message)" : message.content,
            mediaAttachment: message.mediaAttachment,
            createdAt: message.createdAt,
            replyTo: message.replyTo
        )
    }
}
