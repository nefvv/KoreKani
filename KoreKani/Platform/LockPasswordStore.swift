import CryptoKit
import Foundation
import Security

/// Where the emergency password of the Lern-Sperre lives (R21.1, design §15). The password is
/// never stored as text: only a salted SHA-256 record, in the Keychain (`KeychainLockPasswordStore`)
/// or, for tests and previews, in memory (`InMemoryLockPasswordStore`).
@MainActor protocol LockPasswordStore: AnyObject {
    var hasPassword: Bool { get }

    /// Replaces the stored password. False when it could not be stored.
    func setPassword(_ password: String) -> Bool

    /// True when `password` is the stored one. False without a stored password.
    func verify(_ password: String) -> Bool

    func deletePassword()
}

/// The hash record: 16 bytes of salt followed by SHA-256(salt + password).
enum LockPasswordHash {
    static let saltLength = 16

    static func record(password: String, salt: Data) -> Data {
        salt + Data(SHA256.hash(data: salt + Data(password.utf8)))
    }

    /// Compares in constant time, so the answer does not reveal how many bytes matched.
    static func matches(password: String, record: Data) -> Bool {
        guard record.count == saltLength + SHA256.byteCount else { return false }
        let expected = Self.record(password: password, salt: record.prefix(saltLength))
        var difference: UInt8 = 0
        for (a, b) in zip(expected, record) { difference |= a ^ b }
        return difference == 0
    }

    /// Random bytes from the system's secure generator (the one place randomness is not seeded:
    /// a predictable salt would be pointless).
    static func randomSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: saltLength)
        guard SecRandomCopyBytes(kSecRandomDefault, saltLength, &bytes) == errSecSuccess else {
            return Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0) })
        }
        return Data(bytes)
    }
}

/// The record in the Keychain as a generic password of this app. Free signing is enough; the
/// item stays on this device and is readable after the first unlock, so the Shortcuts action
/// can run in the background.
@MainActor final class KeychainLockPasswordStore: LockPasswordStore {
    private let service: String
    private let account: String
    private let makeSalt: () -> Data

    init(
        service: String = "de.steven.KoreKani.lock",
        account: String = "emergencyPassword",
        makeSalt: @escaping () -> Data = LockPasswordHash.randomSalt
    ) {
        self.service = service
        self.account = account
        self.makeSalt = makeSalt
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    private func record() -> Data? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    var hasPassword: Bool { record() != nil }

    /// Updates the one item in place, or adds it when there is none. Never deletes first: a
    /// failed write must keep the old password, or the lock could no longer be turned off.
    func setPassword(_ password: String) -> Bool {
        let attributes: [String: Any] = [
            kSecValueData as String: LockPasswordHash.record(password: password, salt: makeSalt()),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }
        return SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    func verify(_ password: String) -> Bool {
        record().map { LockPasswordHash.matches(password: password, record: $0) } ?? false
    }

    func deletePassword() {
        SecItemDelete(query as CFDictionary)
    }
}

/// Keeps the record in memory: tests, previews and UI tests (which must not touch the Keychain).
@MainActor final class InMemoryLockPasswordStore: LockPasswordStore {
    private var record: Data?
    private let makeSalt: () -> Data

    init(makeSalt: @escaping () -> Data = LockPasswordHash.randomSalt) {
        self.makeSalt = makeSalt
    }

    var hasPassword: Bool { record != nil }

    func setPassword(_ password: String) -> Bool {
        record = LockPasswordHash.record(password: password, salt: makeSalt())
        return true
    }

    func verify(_ password: String) -> Bool {
        record.map { LockPasswordHash.matches(password: password, record: $0) } ?? false
    }

    func deletePassword() {
        record = nil
    }
}
