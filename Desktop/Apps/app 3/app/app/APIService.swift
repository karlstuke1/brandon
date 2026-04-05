//
//  APIService.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import Foundation
import Combine

/// Service responsible for handling API communication with OpenPipe
class APIService {
    /// Shared singleton instance
    static let shared = APIService()
    
    // MARK: - Properties
    
    /// Configuration service for dynamic API settings
    private let configService = ConfigurationService.shared
    
    /// Base URL for the OpenPipe API
    private let baseURL = "https://api.openpipe.ai/api/v1"
    
    /// URL session for network requests
    private let session: URLSession
    
    /// Set of cancellables for managing Combine subscriptions
    private var cancellables = Set<AnyCancellable>()
    
    /// Flag to enable/disable OpenPipe logging
    private let enableLogging = true
    
    // MARK: - Custom Error Types
    
    /// Errors that can occur during API operations
    enum APIError: Error, LocalizedError {
        case invalidURL
        case invalidResponse
        case networkError(Error)
        case decodingError(Error)
        case serverError(Int, String)
        case emptyResponse
        
        var errorDescription: String? {
            switch self {
            case .invalidURL:
                return "Invalid URL"
            case .invalidResponse:
                return "Invalid response from server"
            case .networkError(let error):
                return "Network error: \(error.localizedDescription)"
            case .decodingError(let error):
                return "Failed to decode response: \(error.localizedDescription)"
            case .serverError(let code, let message):
                return "Server error (\(code)): \(message)"
            case .emptyResponse:
                return "Server returned an empty response"
            }
        }
    }
    
    // MARK: - Initialization
    
    private init() {
        // Configure URL session with appropriate settings
        let configuration = URLSessionConfiguration.default
        // Increased timeout for AI responses which can take longer
        configuration.timeoutIntervalForRequest = 120.0  // 2 minutes per request
        configuration.timeoutIntervalForResource = 180.0  // 3 minutes total
        configuration.waitsForConnectivity = true
        
        self.session = URLSession(configuration: configuration)
    }
    
    // MARK: - Public Methods
    
    /// Sends a chat completion request to OpenPipe
    ///
    /// - Parameters:
    ///   - systemPrompt: The system ChatMessage that defines the AI's behavior
    ///   - conversationHistory: The ongoing conversation history
    ///   - userInput: The new user message
    ///   - completion: Callback with the result containing the raw response and final answer
    func sendChatCompletion(
        systemPrompt: ChatMessage,
        conversationHistory: [ChatMessage],
        userInput: String,
        completion: @escaping (Result<(String, String), Error>) -> Void
    ) {
        let requestStartedAt = CFAbsoluteTimeGetCurrent()
        let finish: (Result<(String, String), Error>) -> Void = { result in
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - requestStartedAt) * 1000
            Task { @MainActor in
                PerformanceMonitor.shared.recordLatency(.apiRoundTrip, elapsedMs)
            }
            completion(result)
        }

        // Build the messages array
        let userMessage = ChatMessage(role: .user, content: userInput)
        let combinedMessages = [systemPrompt] + conversationHistory + [userMessage]
        
        // Convert messages to API format
        let messagesPayload = combinedMessages.map { ["role": $0.role.rawValue, "content": $0.content] }
        
        // Prepare metadata for identifying this request in logs
        let promptId = "conversation_\(Date().timeIntervalSince1970)"
        
        // Prepare the request payload
        var requestPayload: [String: Any] = [
            "model": configService.getChatModel(),
            "messages": messagesPayload,
            "temperature": 0.5,
            "max_tokens": 4000,
            "presence_penalty": 0.5,
            "frequency_penalty": 0.5
        ]
        
        // Add OpenPipe logging parameters based on latest documentation
        if enableLogging {
            // Add store parameter to indicate we want to log this request
            requestPayload["store"] = true
            
            // Add metadata for searching/filtering logs using the correct format
            // The metadata must be a simple dictionary with string keys and string values
            requestPayload["metadata"] = [
                "prompt_id": promptId,
                "user_input_length": String(userInput.count),
                "conversation_turn": String(conversationHistory.count + 1)
            ]
        }
        
        // Create the request
        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            finish(.failure(APIError.invalidURL))
            return
        }
        
        // Log request details in debug mode
        #if DEBUG
        print("Sending request to URL: \(url.absoluteString)")
        print("Messages payload count: \(messagesPayload.count)")
        print("Logging enabled: \(enableLogging), Prompt ID: \(promptId)")
        if let jsonData = try? JSONSerialization.data(withJSONObject: requestPayload, options: .prettyPrinted),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            print("Request payload: \(jsonString)")
        }
        #endif
        
        // Create and configure the request
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(configService.getOpenPipeAPIKey())", forHTTPHeaderField: "Authorization")
        
        // Serialize the payload to JSON
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestPayload)
        } catch {
            finish(.failure(APIError.networkError(error)))
            return
        }
        
        // Execute the request
        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            // For logging purposes, capture response timestamp
            _ = Date() // capture timestamp for potential future logging
            
            // Handle network errors
            if let error = error {
                finish(.failure(APIError.networkError(error)))
                return
            }
            
            // Validate HTTP response
            guard let httpResponse = response as? HTTPURLResponse else {
                finish(.failure(APIError.invalidResponse))
                return
            }
            
            // Check for successful status code
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorMessage = self.extractErrorMessage(from: data) ?? "Unknown server error"
                finish(.failure(APIError.serverError(httpResponse.statusCode, errorMessage)))
                return
            }
            
            // Ensure we have data
            guard let responseData = data, !responseData.isEmpty else {
                finish(.failure(APIError.emptyResponse))
                return
            }
            
            // Process the response
            self.processResponse(responseData) { result in
                // Note: We don't need to explicitly log the interaction anymore
                // as the 'store: true' parameter handles this automatically
                
                // Pass the result to the original completion handler
                finish(result)
            }
        }
        
        // Start the request
        task.resume()
    }

    private func performAuraCompletionRequest(
        context: AuraCompiledContext,
        useStructuredOutput: Bool,
        completion: @escaping (Result<AuraEnvelope, Error>) -> Void
    ) {
        let requestStartedAt = CFAbsoluteTimeGetCurrent()
        let finish: (Result<AuraEnvelope, Error>) -> Void = { result in
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - requestStartedAt) * 1000
            Task { @MainActor in
                PerformanceMonitor.shared.recordLatency(.apiRoundTrip, elapsedMs)
            }
            completion(result)
        }

        let messagesPayload: [[String: String]] = [
            [
                "role": "system",
                "content": context.combinedSystemPrompt + (useStructuredOutput ? "" : "\n\nReturn strict JSON only. No markdown fences.")
            ],
            [
                "role": "user",
                "content": context.userInput
            ]
        ]

        var requestPayload: [String: Any] = [
            "model": configService.getChatModel(),
            "messages": messagesPayload,
            "temperature": 0.4,
            "max_tokens": 2000
        ]

        if useStructuredOutput {
            requestPayload["response_format"] = [
                "type": "json_schema",
                "json_schema": [
                    "name": "aura_envelope",
                    "strict": true,
                    "schema": AuraEnvelope.jsonSchema
                ]
            ]
        }

        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            finish(.failure(APIError.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(configService.getOpenPipeAPIKey())", forHTTPHeaderField: "Authorization")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestPayload)
        } catch {
            finish(.failure(APIError.networkError(error)))
            return
        }

        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }

            if let error = error {
                finish(.failure(APIError.networkError(error)))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                finish(.failure(APIError.invalidResponse))
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if useStructuredOutput, [400, 404, 415, 422].contains(httpResponse.statusCode) {
                    self.performAuraCompletionRequest(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }
                let message = self.extractErrorMessage(from: data) ?? "Unknown server error"
                finish(.failure(APIError.serverError(httpResponse.statusCode, message)))
                return
            }

            guard let responseData = data, !responseData.isEmpty else {
                finish(.failure(APIError.emptyResponse))
                return
            }

            do {
                let content = try self.extractAssistantContent(from: responseData)
                if let decodedData = content.data(using: .utf8),
                   let envelope = try? JSONDecoder().decode(AuraEnvelope.self, from: decodedData) {
                    finish(.success(envelope))
                    return
                }

                let normalized = AuraPayloadNormalizer.shared.normalize(rawJSON: content)
                if let envelope = normalized.envelope {
                    finish(.success(envelope))
                    return
                }

                if useStructuredOutput {
                    self.performAuraCompletionRequest(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }

                finish(.failure(APIError.invalidResponse))
            } catch {
                if useStructuredOutput {
                    self.performAuraCompletionRequest(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }
                finish(.failure(APIError.decodingError(error)))
            }
        }

        task.resume()
    }

    private func sendAuraCompletionViaProxy(
        context: AuraCompiledContext,
        useStructuredOutput: Bool,
        completion: @escaping (Result<AuraEnvelope, Error>) -> Void
    ) {
        let requestStartedAt = CFAbsoluteTimeGetCurrent()
        let finish: (Result<AuraEnvelope, Error>) -> Void = { result in
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - requestStartedAt) * 1000
            Task { @MainActor in
                PerformanceMonitor.shared.recordLatency(.apiRoundTrip, elapsedMs)
            }
            completion(result)
        }

        guard let proxyURL = URL(string: "\(SupabaseManager.shared.supabaseURL)/functions/v1/aura-chat-proxy") else {
            finish(.failure(APIError.invalidURL))
            return
        }

        var payload: [String: Any] = [
            "model": configService.getChatModel(),
            "messages": [
                [
                    "role": "system",
                    "content": context.combinedSystemPrompt + (useStructuredOutput ? "" : "\n\nReturn strict JSON only. No markdown fences.")
                ],
                ["role": "user", "content": context.userInput]
            ],
            "temperature": 0.4,
            "max_tokens": 2000,
            "store": true
        ]

        if useStructuredOutput {
            payload["response_format"] = [
                "type": "json_schema",
                "json_schema": [
                    "name": "aura_envelope",
                    "strict": true,
                    "schema": AuraEnvelope.jsonSchema
                ]
            ]
        }

        var request = URLRequest(url: proxyURL)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(SupabaseManager.shared.supabaseAnonKey)", forHTTPHeaderField: "Authorization")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            finish(.failure(APIError.networkError(error)))
            return
        }

        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            if let error = error {
                finish(.failure(APIError.networkError(error)))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                finish(.failure(APIError.invalidResponse))
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if useStructuredOutput, [400, 404, 415, 422].contains(httpResponse.statusCode) {
                    self.sendAuraCompletionViaProxy(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }
                let message = self.extractErrorMessage(from: data) ?? "AURA proxy request failed"
                finish(.failure(APIError.serverError(httpResponse.statusCode, message)))
                return
            }

            guard let responseData = data, !responseData.isEmpty else {
                finish(.failure(APIError.emptyResponse))
                return
            }

            do {
                let content = try self.extractAssistantContent(from: responseData)
                if let decodedData = content.data(using: .utf8),
                   let envelope = try? JSONDecoder().decode(AuraEnvelope.self, from: decodedData) {
                    finish(.success(envelope))
                    return
                }

                let normalized = AuraPayloadNormalizer.shared.normalize(rawJSON: content)
                if let envelope = normalized.envelope {
                    finish(.success(envelope))
                    return
                }

                if useStructuredOutput {
                    self.sendAuraCompletionViaProxy(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }

                finish(.failure(APIError.invalidResponse))
            } catch {
                if useStructuredOutput {
                    self.sendAuraCompletionViaProxy(
                        context: context,
                        useStructuredOutput: false,
                        completion: completion
                    )
                    return
                }
                finish(.failure(APIError.decodingError(error)))
            }
        }

        task.resume()
    }

    /// Sends a structured AURA completion request. Attempts structured output first,
    /// then falls back to strict JSON prompting if schema mode is unsupported.
    func sendAuraCompletion(
        context: AuraCompiledContext,
        completion: @escaping (Result<AuraEnvelope, Error>) -> Void
    ) {
        sendAuraCompletionViaProxy(
            context: context,
            useStructuredOutput: true,
            completion: completion
        )
    }
    
    /// Sends a conversation summary request to Grok-3 model
    ///
    /// - Parameters:
    ///   - conversationHistory: The conversation history to summarize
    ///   - fanProfile: The fan profile data to update
    ///   - completion: Callback with the result containing the summary
    func sendConversationSummary(
        conversationHistory: [ChatMessage],
        fanProfile: [String: String],
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        // Skip if there are no messages to summarize
        guard !conversationHistory.isEmpty else {
            completion(.failure(APIError.invalidResponse))
            return
        }
        
        // Convert messages to a readable format for summarization
        let formattedConversation = conversationHistory.map { message -> String in
            let rolePrefix = message.role == .user ? "Fan" : "Kirstie"
            return "\(rolePrefix): \(message.content)"
        }.joined(separator: "\n\n")
        
        // Extract previous summary from fan profile if available
        let previousSummary = fanProfile["Notes"] ?? ""
        
        // Create the system prompt for summarization
        let systemPrompt = [
            "role": "system",
            "content": configService.getSummaryPrompt()
        ]
        
        // Create the user prompt with the conversation history and previous summary
        let userPrompt = [
            "role": "user",
            "content": """
            You will now receive the fan messages and the previous summary (if available) to update the fan's profile.
            #Previous Summary#
            \(previousSummary)
            ###
            
            #Fan Messages#
            \(formattedConversation)
            ###
            
            New Summary:
            """
        ]
        
        // Combine messages for the API request
        let messagesPayload = [systemPrompt, userPrompt]
        
        // Prepare the request payload for Grok-3 model
        let requestPayload: [String: Any] = [
            "model": configService.getSummaryModel(),
            "messages": messagesPayload,
            "temperature": 0.3,
            "max_tokens": 10000
        ]
        
        // Create the request
        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        // Create and configure the request
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(configService.getOpenPipeAPIKey())", forHTTPHeaderField: "Authorization")
        
        // Serialize the payload to JSON
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestPayload)
        } catch {
            completion(.failure(APIError.networkError(error)))
            return
        }
        
        // Execute the request
        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            // Handle network errors
            if let error = error {
                completion(.failure(APIError.networkError(error)))
                return
            }
            
            // Validate HTTP response
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            
            // Check for successful status code
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorMessage = self.extractErrorMessage(from: data) ?? "Unknown server error"
                completion(.failure(APIError.serverError(httpResponse.statusCode, errorMessage)))
                return
            }
            
            // Ensure we have data
            guard let responseData = data, !responseData.isEmpty else {
                completion(.failure(APIError.emptyResponse))
                return
            }
            
            // Parse the summary response
            do {
                // Parse the JSON response
                guard let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let firstChoice = choices.first,
                      let message = firstChoice["message"] as? [String: Any],
                      let content = message["content"] as? String else {
                    completion(.failure(APIError.invalidResponse))
                    return
                }
                
                // Return the summarized content
                completion(.success(content))
            } catch {
                completion(.failure(APIError.decodingError(error)))
            }
        }
        
        // Start the request
        task.resume()
    }
    
    // The explicit logging endpoint is no longer needed as we're using the 'store: true' parameter
    
    // MARK: - Psychological profile
    func generatePsychProfile(from context: String) async throws -> String {
        struct Msg: Codable { let role: String; let content: String }
        struct Choice: Decodable { let message: Msg }
        struct Root: Decodable { let choices: [Choice] }

        let systemMsg = Msg(role: "system", content: configService.getProfilePrompt())
        let userMsg   = Msg(role: "user",   content: context)
        
        // Convert to simple dictionaries for JSONSerialization
        let messagesPayload: [[String: String]] = [
            ["role": systemMsg.role, "content": systemMsg.content],
            ["role": userMsg.role,   "content": userMsg.content]
        ]

        let body: [String: Any] = [
            "model": configService.getProfileModel(),
            "temperature": 0.4,
            "max_tokens": 10000,
            "messages": messagesPayload
        ]

        guard let url = URL(string: "\(baseURL)/chat/completions") else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.addValue("Bearer \(configService.getOpenPipeAPIKey())", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        guard let httpResponse = resp as? HTTPURLResponse else {
             throw APIError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.serverError(httpResponse.statusCode,
                                       String(data: data, encoding: .utf8) ?? "no-body")
        }

        let decoded = try JSONDecoder().decode(Root.self, from: data)
        return decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
    
    // MARK: - Private Helper Methods
    
    /// Processes the API response data
    /// - Parameters:
    ///   - data: The response data
    ///   - completion: The completion handler to call with the result
    private func processResponse(_ data: Data, completion: @escaping (Result<(String, String), Error>) -> Void) {
        do {
            // Parse the JSON response
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let firstChoice = choices.first,
                  let message = firstChoice["message"] as? [String: Any],
                  let content = message["content"] as? String else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            
            // Extract the final answer (after >ANS: tag if present)
            let finalAnswer = extractFinalAnswer(from: content)
            
            // Return both the raw response and the extracted answer
            completion(.success((content, finalAnswer)))
        } catch {
            completion(.failure(APIError.decodingError(error)))
        }
    }

    private func extractAssistantContent(from data: Data) throws -> String {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw APIError.invalidResponse
        }

        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Extracts the final answer from the model's response
    /// - Parameter content: The raw content from the model
    /// - Returns: The extracted answer (after >ANS: tag if present)
    private func extractFinalAnswer(from content: String) -> String {
        // Split by the >ANS: tag
        let components = content.components(separatedBy: ">ANS:")
        
        // If we found the tag, return everything after it
        if components.count > 1 {
            return components[1].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        // Otherwise return the whole content
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Extracts an error message from error response data
    /// - Parameter data: The error response data
    /// - Returns: A human-readable error message
    private func extractErrorMessage(from data: Data?) -> String? {
        guard let data = data else { return nil }
        
        do {
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                // Try to extract error message from different possible formats
                if let error = json["error"] as? [String: Any], let message = error["message"] as? String {
                    return message
                } else if let message = json["message"] as? String {
                    return message
                } else if let error = json["error"] as? String {
                    return error
                }
            }
            
            // If we couldn't parse a specific error format, return the raw data as string
            return String(data: data, encoding: .utf8)
        } catch {
            return "Could not parse error response: \(error.localizedDescription)"
        }
    }
    
    /// Sends an intent detection request to OpenPipe
    /// - Parameters:
    ///   - systemPrompt: The system prompt for intent detection
    ///   - userInput: The user's message to analyze
    ///   - completion: Callback with the detected intent
    func sendIntentDetection(
        systemPrompt: ChatMessage,
        userInput: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        // Create messages array for intent detection
        let messagesPayload = [
            ["role": systemPrompt.role.rawValue, "content": systemPrompt.content],
            ["role": "user", "content": userInput]
        ]
        
        // Prepare the request payload
        var requestPayload: [String: Any] = [
            "model": configService.getIntentModel(), // Use specialized intent model
            "messages": messagesPayload,
            "temperature": 0.1, // Low temperature for consistent intent detection
            "max_tokens": 10, // We only need one word response
            "store": true // Store intent detection in logs for tracking
        ]
        
        // Add metadata for better tracking in OpenPipe
        requestPayload["metadata"] = [
            "type": "intent_detection",
            "user_input": userInput,
            "timestamp": String(Date().timeIntervalSince1970)
        ]
        
        // Create the request
        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(configService.getOpenPipeAPIKey())", forHTTPHeaderField: "Authorization")
        
        // Serialize the payload
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestPayload)
        } catch {
            completion(.failure(APIError.networkError(error)))
            return
        }
        
        // Execute the request
        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            // Handle network errors
            if let error = error {
                completion(.failure(APIError.networkError(error)))
                return
            }
            
            // Validate HTTP response
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            
            // Check for successful status code
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorMessage = self.extractErrorMessage(from: data) ?? "Unknown server error"
                completion(.failure(APIError.serverError(httpResponse.statusCode, errorMessage)))
                return
            }
            
            // Ensure we have data
            guard let responseData = data, !responseData.isEmpty else {
                completion(.failure(APIError.emptyResponse))
                return
            }
            
            // Parse the response
            do {
                guard let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let firstChoice = choices.first,
                      let message = firstChoice["message"] as? [String: Any],
                      let content = message["content"] as? String else {
                    completion(.failure(APIError.invalidResponse))
                    return
                }
                
                completion(.success(content.trimmingCharacters(in: .whitespacesAndNewlines)))
            } catch {
                completion(.failure(APIError.decodingError(error)))
            }
        }
        
        task.resume()
    }
}
