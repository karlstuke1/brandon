//
//  OpenAIChatResponse.swift
//  app
//
//  Created by Work on 04/02/2025.
//


import Foundation

/// Represents either a successful OpenAI chat response or an error response
enum OpenAIResponse: Codable {
    case success(OpenAIChatResponse)
    case error(OpenAIErrorResponse)
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let errorResponse = try? container.decode(OpenAIErrorResponse.self) {
            self = .error(errorResponse)
        } else if let successResponse = try? container.decode(OpenAIChatResponse.self) {
            self = .success(successResponse)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Data matches neither success nor error response")
        }
    }
}

/// Matches the structure of OpenAI-style chat completion responses
struct OpenAIChatResponse: Codable {
    let choices: [Choice]
    
    struct Choice: Codable {
        let message: Message
        
        struct Message: Codable {
            let role: String
            let content: String
        }
    }
}

/// Matches the structure of OpenAI API error responses
struct OpenAIErrorResponse: Codable {
    let message: String
    let code: String
}