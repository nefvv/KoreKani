import CryptoKit
import Foundation
import Security
import Testing
@testable import KoreKani

/// R21.1, design §15: the password is a salted hash, compared in constant time.
@MainActor
struct LockPasswordStoreTests {
    private let salt = Data((0..<16).map(UInt8.init))

    @Test func theRecordIsSaltAndHashNeverThePassword() {
        let record = LockPasswordHash.record(password: "geheim", salt: salt)
        #expect(record.count == 16 + 32)
        #expect(record.prefix(16) == salt)
        #expect(record.range(of: Data("geheim".utf8)) == nil)
        #expect(LockPasswordHash.matches(password: "geheim", record: record))
        #expect(!LockPasswordHash.matches(password: "Geheim", record: record))
        #expect(!LockPasswordHash.matches(password: "geheim", record: record.dropLast()))
    }

    @Test func theSaltChangesTheRecord() {
        let other = Data((1...16).map(UInt8.init))
        #expect(LockPasswordHash.record(password: "geheim", salt: salt) != LockPasswordHash.record(password: "geheim", salt: other))
    }

    @Test func inMemoryStoreSetsVerifiesAndDeletes() {
        let store = InMemoryLockPasswordStore { salt }
        #expect(!store.hasPassword)
        #expect(!store.verify("abcd"))
        #expect(store.setPassword("abcd"))
        #expect(store.hasPassword)
        #expect(store.verify("abcd"))
        #expect(!store.verify("abce"))
        #expect(store.setPassword("wxyz"))
        #expect(!store.verify("abcd"))
        #expect(store.verify("wxyz"))
        store.deletePassword()
        #expect(!store.hasPassword)
        #expect(!store.verify("wxyz"))
    }

    /// Attributes of every Keychain item of `service`.
    private func keychainItems(service: String) -> [[String: Any]] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return [] }
        return result as? [[String: Any]] ?? []
    }

    @Test func keychainStoreKeepsOneDeviceOnlyItemAndUpdatesIt() {
        let service = "de.steven.KoreKani.lock.tests.\(UUID().uuidString)"
        let store = KeychainLockPasswordStore(service: service, makeSalt: { salt })
        defer { store.deletePassword() }
        #expect(store.setPassword("abcd"))
        #expect(store.setPassword("efgh"))
        #expect(store.setPassword("ijkl"))
        let items = keychainItems(service: service)
        #expect(items.count == 1)
        #expect(items.first?[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        #expect(store.verify("ijkl"))
        #expect(!store.verify("efgh"))
        store.deletePassword()
        #expect(keychainItems(service: service).isEmpty)
    }

    @Test func keychainStoreRoundTrips() {
        let store = KeychainLockPasswordStore(service: "de.steven.KoreKani.lock.tests.\(UUID().uuidString)", makeSalt: { salt })
        defer { store.deletePassword() }
        #expect(!store.hasPassword)
        #expect(store.setPassword("abcd"))
        #expect(store.hasPassword)
        #expect(store.verify("abcd"))
        #expect(!store.verify("nope"))
        #expect(store.setPassword("wxyz"))
        #expect(!store.verify("abcd"))
        #expect(store.verify("wxyz"))
        store.deletePassword()
        #expect(!store.hasPassword)
    }
}
