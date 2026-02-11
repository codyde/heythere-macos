import Foundation

struct ConnectionProfile: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var url: String

    init(id: String = UUID().uuidString, name: String, url: String) {
        self.id = id
        self.name = name
        self.url = url.hasSuffix("/") ? String(url.dropLast()) : url
    }

    /// Full API base URL — appends /api to the server root if needed
    var baseURL: String {
        url.hasSuffix("/api") ? url : "\(url)/api"
    }
}

// MARK: - Profile Store (UserDefaults-backed)

enum ProfileStore {
    private static let profilesKey = "connection_profiles"
    private static let activeKey = "active_profile_id"

    static var profiles: [ConnectionProfile] {
        guard let data = UserDefaults.standard.data(forKey: profilesKey),
              let decoded = try? JSONDecoder().decode([ConnectionProfile].self, from: data),
              !decoded.isEmpty else {
            return seed()
        }
        return decoded
    }

    static func save(_ profiles: [ConnectionProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        UserDefaults.standard.set(data, forKey: profilesKey)
    }

    static var activeId: String? {
        get { UserDefaults.standard.string(forKey: activeKey) }
        set { UserDefaults.standard.set(newValue, forKey: activeKey) }
    }

    static var active: ConnectionProfile? {
        let all = profiles
        if let id = activeId, let match = all.first(where: { $0.id == id }) {
            return match
        }
        return all.first
    }

    static var baseURL: String {
        active?.baseURL ?? fallbackURL
    }

    // MARK: - CRUD

    static func add(_ profile: ConnectionProfile) {
        var all = profiles
        all.append(profile)
        save(all)
        if activeId == nil { activeId = profile.id }
    }

    static func update(_ profile: ConnectionProfile) {
        var all = profiles
        guard let idx = all.firstIndex(where: { $0.id == profile.id }) else { return }
        all[idx] = profile
        save(all)
    }

    static func remove(_ id: String) {
        var all = profiles
        all.removeAll { $0.id == id }
        save(all)
        if activeId == id { activeId = all.first?.id }
    }

    static func setActive(_ id: String) {
        activeId = id
    }

    // MARK: - Defaults

    private static let fallbackURL: String = {
        #if DEBUG
        return "http://localhost:3000/api"
        #else
        return "https://heythere-api.buildwithcode.io/api"
        #endif
    }()

    @discardableResult
    private static func seed() -> [ConnectionProfile] {
        var initial: [ConnectionProfile] = []
        #if DEBUG
        initial.append(ConnectionProfile(name: "Local Development", url: "http://localhost:3000"))
        #endif
        initial.append(
            ConnectionProfile(name: "Production", url: "https://heythere-api.buildwithcode.io"))
        save(initial)
        activeId = initial.first?.id
        return initial
    }
}
