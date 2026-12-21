//
//  SessionStore.swift
//  OAuthSwift
//
//  Keep the tokens, and the DPoP key, to stay signed in when the application is launched again.
//

import Foundation
import Security
import OAuthSwift

/// What is saved for a service.
struct SavedSession: Codable {
    /// The tokens. `OAuthSwiftCredential` is `Codable`, and supports `NSSecureCoding` too.
    var credential: OAuthSwiftCredential
    /// The private key of the DPoP signer, `OAuthSwiftDPoPP256Signer.rawRepresentation`.
    /// The tokens are bound to this key: without it they cannot be used any more.
    var dpopKey: Data?
    /// Values of the token response which are needed by the test request of some services
    var extras: [String: String] = [:]
}

/// The sessions of the services, saved in the Keychain.
///
/// OAuthSwift does not store anything: where the tokens and the key are kept is the choice of the application.
/// The Keychain is used here because it is made for secrets.
/// One item holds all the sessions, as a JSON dictionary with the names of the services as keys.
enum SessionStore {

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "OAuthSwiftDemo",
        kSecAttrAccount as String: "sessions"
    ]

    static func loadAll() -> [String: SavedSession] {
        var query = self.query
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            if status != errSecItemNotFound {
                print("SessionStore: cannot read the sessions, status \(status)")
            }
            return [:]
        }
        do {
            return try JSONDecoder().decode([String: SavedSession].self, from: data)
        } catch {
            print("SessionStore: cannot decode the sessions, \(error)")
            return [:]
        }
    }

    @discardableResult
    static func saveAll(_ sessions: [String: SavedSession]) -> Bool {
        guard !sessions.isEmpty else {
            let status = SecItemDelete(self.query as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        guard let data = try? JSONEncoder().encode(sessions) else {
            print("SessionStore: cannot encode the sessions")
            return false
        }
        var status = SecItemUpdate(self.query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = self.query
            item[kSecValueData as String] = data
            // readable only on this device, once it was unlocked
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        if status != errSecSuccess {
            print("SessionStore: cannot save the sessions, status \(status)")
        }
        return status == errSecSuccess
    }

    @discardableResult
    static func save(_ session: SavedSession, service: String) -> Bool {
        var sessions = self.loadAll()
        sessions[service] = session
        return self.saveAll(sessions)
    }

    @discardableResult
    static func delete(service: String) -> Bool {
        var sessions = self.loadAll()
        guard sessions.removeValue(forKey: service) != nil else {
            return true
        }
        return self.saveAll(sessions)
    }
}
