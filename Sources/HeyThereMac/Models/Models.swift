import Foundation

// MARK: - Auth

struct AuthResponse: Codable {
    let user: UserDTO
    let accessToken: String
    let refreshToken: String
    let isNewUser: Bool?
}

struct UserDTO: Codable {
    let id: String
    let email: String
}

struct InviteCodeResponse: Codable {
    let valid: Bool
}

struct TokenRefreshRequest: Codable {
    let refreshToken: String
}

struct TokenRefreshResponse: Codable {
    let accessToken: String
    let refreshToken: String
}

// MARK: - Sessions

struct Session: Codable, Identifiable, Hashable {
    let id: String
    let userId: String
    let title: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case title
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct CreateSessionRequest: Codable {
    let title: String
}

// MARK: - Messages

struct Message: Codable, Identifiable {
    let id: String
    let sessionId: String
    let role: String
    let content: JSONValue
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case role
        case content
        case createdAt = "created_at"
    }

    var textContent: String {
        content.textValue
    }
}

struct SendMessageRequest: Codable {
    let content: String
    let images: [ImagePayload]?
}

struct ImagePayload: Codable {
    let data: String
    let mediaType: String
}

// MARK: - Settings

struct UserSettings: Codable {
    var preferredModel: String
    var soulMd: String

    enum CodingKeys: String, CodingKey {
        case preferredModel = "preferred_model"
        case soulMd = "soul_md"
    }
}

// MARK: - Session Status

struct SessionStatus: Codable {
    let sessionId: String
    let hasPendingResponse: Bool
    let lastMessageAt: String?

    enum CodingKeys: String, CodingKey {
        case sessionId = "sessionId"
        case hasPendingResponse = "hasPendingResponse"
        case lastMessageAt = "lastMessageAt"
    }
}

// MARK: - SSE

struct SSEEvent: Codable {
    let type: String
    let content: String
}

// MARK: - JSON Value (handles JSONB content field)

enum JSONValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            self = .string(str)
        } else if let num = try? container.decode(Double.self) {
            self = .number(num)
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let arr = try? container.decode([JSONValue].self) {
            self = .array(arr)
        } else if let obj = try? container.decode([String: JSONValue].self) {
            self = .object(obj)
        } else if container.decodeNil() {
            self = .null
        } else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Cannot decode JSONValue"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let s): try container.encode(s)
        case .number(let n): try container.encode(n)
        case .bool(let b): try container.encode(b)
        case .array(let a): try container.encode(a)
        case .object(let o): try container.encode(o)
        case .null: try container.encodeNil()
        }
    }

    /// Server stores content as JSON.stringify(text) or {text, images} object
    var textValue: String {
        switch self {
        case .string(let s): return s
        case .object(let obj):
            if case .string(let text) = obj["text"] { return text }
            return ""
        default: return ""
        }
    }
}

// MARK: - Tool Call Info

struct ToolCallInfo: Identifiable {
    let id = UUID()
    let name: String
}

// MARK: - Display Message (local view model)

struct DisplayMessage: Identifiable {
    let id: String
    var role: String
    var content: String
    var isThinking: Bool = false
    var activeToolCalls: [ToolCallInfo] = []

    static func fromMessage(_ msg: Message) -> DisplayMessage {
        DisplayMessage(id: msg.id, role: msg.role, content: msg.textContent)
    }
}
