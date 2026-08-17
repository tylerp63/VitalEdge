import Foundation

enum KeyLoader {
    private static let userKeyDefaultsKey = "vitaledge.presage.userKey"

    static func presageAPIKey() -> String {
        if let user = userProvidedKey(), !user.isEmpty { return user }
        return bundledKey()
    }

    static func userProvidedKey() -> String? {
        UserDefaults.standard.string(forKey: userKeyDefaultsKey)
    }

    static func setUserProvidedKey(_ key: String?) {
        if let key, !key.isEmpty {
            UserDefaults.standard.set(key, forKey: userKeyDefaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: userKeyDefaultsKey)
        }
    }

    static func bundledKey() -> String {
        guard
            let url = Bundle.main.url(forResource: "PresageService-Info", withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
            let key = dict["API_KEY"] as? String,
            !key.isEmpty
        else { return "" }
        return key
    }
}
