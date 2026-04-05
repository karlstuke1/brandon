import Foundation
import Supabase

class SupabaseManager {
    static let shared = SupabaseManager()
    
    let client: SupabaseClient
    let supabaseURL = "https://hzcocclczouhoapkrwzb.supabase.co"
    let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh6Y29jY2xjem91aG9hcGtyd3piIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDc1OTI3NDYsImV4cCI6MjA2MzE2ODc0Nn0.4o1htTSAMqW85PkVAgzjeFoEp5mkNtRkTmi2G_Tcsy8"
    
    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: supabaseURL)!,
            supabaseKey: supabaseAnonKey
        )
    }
}

// MARK: - Data Models
struct APIConfig: Codable {
    let id: UUID
    let serviceName: String
    let apiKey: String
    let apiEndpoint: String?
    let modelName: String?
    let additionalConfig: [String: AnyCodable]?
    let createdAt: Date
    let updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case serviceName = "service_name"
        case apiKey = "api_key"
        case apiEndpoint = "api_endpoint"
        case modelName = "model_name"
        case additionalConfig = "additional_config"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct Prompt: Codable {
    let id: UUID
    let promptName: String
    let promptText: String
    let modelReference: String?
    let parameters: [String: AnyCodable]?
    let createdAt: Date
    let updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case promptName = "prompt_name"
        case promptText = "prompt_text"
        case modelReference = "model_reference"
        case parameters
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// Helper for handling JSON Any types
struct AnyCodable: Codable {
    let value: Any
    
    init(_ value: Any) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dictionary = try? container.decode([String: AnyCodable].self) {
            value = dictionary.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode value")
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues { AnyCodable($0) })
        default:
            throw EncodingError.invalidValue(value, EncodingError.Context(codingPath: encoder.codingPath, debugDescription: "Cannot encode value"))
        }
    }
}