import Foundation

enum APIError: Error, LocalizedError {
    case invalidURL
    case unauthorized
    case serverError(String)
    case decodingError
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid URL"
        case .unauthorized: return "Unauthorized"
        case .serverError(let msg): return msg
        case .decodingError: return "Failed to decode response"
        case .networkError(let err): return err.localizedDescription
        }
    }
}

actor APIClient {
    static let shared = APIClient()

    private var baseURL: String {
        ProfileStore.baseURL
    }

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        return d
    }()

    // MARK: - Auth

    func signInWithApple(identityToken: String) async throws -> AuthResponse {
        let body = ["identityToken": identityToken]
        let response: AuthResponse = try await post(
            "/auth/apple", body: body, authenticated: false)
        KeychainHelper.save(response.accessToken, for: .accessToken)
        KeychainHelper.save(response.refreshToken, for: .refreshToken)
        return response
    }

    func verifyInviteCode(code: String) async throws -> Bool {
        let body = ["code": code]
        let response: InviteCodeResponse = try await post(
            "/auth/verify-invite", body: body, authenticated: false)
        return response.valid
    }

    func refreshTokens() async throws -> Bool {
        guard let refreshToken = KeychainHelper.read(.refreshToken) else { return false }
        let body = TokenRefreshRequest(refreshToken: refreshToken)

        do {
            let response: TokenRefreshResponse = try await post(
                "/auth/refresh", body: body, authenticated: false)
            KeychainHelper.save(response.accessToken, for: .accessToken)
            KeychainHelper.save(response.refreshToken, for: .refreshToken)
            return true
        } catch {
            return false
        }
    }

    // MARK: - Sessions

    func getSessions() async throws -> [Session] {
        try await get("/sessions")
    }

    func getSession(id: String) async throws -> Session {
        try await get("/sessions/\(id)")
    }

    func createSession(title: String) async throws -> Session {
        let body = CreateSessionRequest(title: title)
        return try await post("/sessions", body: body)
    }

    func updateSessionTitle(id: String, title: String) async throws -> Session {
        let body = CreateSessionRequest(title: title)
        return try await put("/sessions/\(id)", body: body)
    }

    func deleteSession(id: String) async throws {
        try await delete("/sessions/\(id)")
    }

    // MARK: - Settings

    func getSettings() async throws -> UserSettings {
        try await get("/settings")
    }

    func updateSettings(_ settings: UserSettings) async throws -> UserSettings {
        try await put("/settings", body: settings)
    }

    // MARK: - Messages

    func getMessages(sessionId: String) async throws -> [Message] {
        try await get("/sessions/\(sessionId)/messages")
    }

    func getSessionStatus(sessionId: String) async throws -> SessionStatus {
        try await get("/sessions/\(sessionId)/status")
    }

    func summarizeTitle(sessionId: String, text: String? = nil) async throws -> String {
        let body = SummarizeTitleRequest(text: text)
        let response: SummarizeTitleResponse = try await post(
            "/sessions/\(sessionId)/summarize-title", body: body)
        return response.title
    }

    func sendMessage(sessionId: String, content: String) -> AsyncThrowingStream<SSEEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let body = SendMessageRequest(content: content, images: nil)

                    let request = try await self.buildRequest(
                        path: "/sessions/\(sessionId)/messages",
                        method: "POST",
                        body: body
                    )

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    if let httpResponse = response as? HTTPURLResponse {
                        if httpResponse.statusCode == 401 {
                            let refreshed = try await self.refreshTokens()
                            if refreshed {
                                let retryRequest = try await self.buildRequest(
                                    path: "/sessions/\(sessionId)/messages",
                                    method: "POST",
                                    body: body
                                )
                                let (retryBytes, _) = try await URLSession.shared.bytes(
                                    for: retryRequest)
                                try await self.consumeSSEStream(
                                    retryBytes, continuation: continuation)
                                return
                            } else {
                                continuation.finish(throwing: APIError.unauthorized)
                                return
                            }
                        }

                        guard (200...299).contains(httpResponse.statusCode) else {
                            continuation.finish(
                                throwing: APIError.serverError(
                                    "Server returned \(httpResponse.statusCode)"))
                            return
                        }
                    }

                    try await self.consumeSSEStream(bytes, continuation: continuation)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func consumeSSEStream(
        _ bytes: URLSession.AsyncBytes,
        continuation: AsyncThrowingStream<SSEEvent, Error>.Continuation
    ) async throws {
        for try await line in bytes.lines {
            guard line.hasPrefix("data: ") else { continue }
            let jsonString = String(line.dropFirst(6))
            guard let data = jsonString.data(using: .utf8),
                let event = try? JSONDecoder().decode(SSEEvent.self, from: data) else { continue }
            continuation.yield(event)
            if event.type == "done" || event.type == "error" {
                break
            }
        }
        continuation.finish()
    }

    // MARK: - HTTP Helpers

    private func get<T: Decodable>(_ path: String) async throws -> T {
        var request = try await buildRequest(path: path, method: "GET")
        return try await execute(&request)
    }

    private func post<T: Decodable, B: Encodable>(
        _ path: String, body: B, authenticated: Bool = true
    ) async throws -> T {
        var request = try await buildRequest(
            path: path, method: "POST", body: body, authenticated: authenticated)
        return try await execute(&request)
    }

    private func put<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        var request = try await buildRequest(path: path, method: "PUT", body: body)
        return try await execute(&request)
    }

    private func delete(_ path: String) async throws {
        var request = try await buildRequest(path: path, method: "DELETE")
        let _: EmptyResponse = try await execute(&request)
    }

    private func buildRequest<B: Encodable>(
        path: String,
        method: String,
        body: B? = nil as String?,
        authenticated: Bool = true
    ) async throws -> URLRequest {
        guard let url = URL(string: baseURL + path) else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if authenticated, let token = KeychainHelper.read(.accessToken) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        if let body = body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        return request
    }

    private func execute<T: Decodable>(_ request: inout URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse {
            if httpResponse.statusCode == 401 {
                let refreshed = try await refreshTokens()
                if refreshed {
                    if let token = KeychainHelper.read(.accessToken) {
                        request.setValue(
                            "Bearer \(token)", forHTTPHeaderField: "Authorization")
                    }
                    let (retryData, retryResponse) = try await URLSession.shared.data(for: request)
                    if let retryHttp = retryResponse as? HTTPURLResponse,
                        !(200...299).contains(retryHttp.statusCode)
                    {
                        throw APIError.unauthorized
                    }
                    if T.self == EmptyResponse.self {
                        return EmptyResponse() as! T
                    }
                    return try decoder.decode(T.self, from: retryData)
                } else {
                    throw APIError.unauthorized
                }
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorBody = try? JSONDecoder().decode([String: String].self, from: data),
                    let message = errorBody["error"]
                {
                    throw APIError.serverError(message)
                }
                throw APIError.serverError("Request failed with status \(httpResponse.statusCode)")
            }
        }

        if T.self == EmptyResponse.self {
            return EmptyResponse() as! T
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decodingError
        }
    }
}

private struct EmptyResponse: Decodable {}
private struct EmptyBody: Encodable {}
private struct SummarizeTitleRequest: Encodable {
    let text: String?
}
private struct SummarizeTitleResponse: Decodable {
    let title: String
}
