import Foundation
import Security

struct PremiumTrialRecord: Codable, Equatable {
    let deviceID: String
    let startedAt: Date
    var canceledAt: Date?
}

enum PremiumTrialState: Equatable {
    case notStarted, active(daysRemaining: Int), ended, canceled
}

protocol SecureValueStore {
    func read(_ key: String) throws -> Data?
    func write(_ data: Data, key: String) throws
}

enum KeychainStoreError: LocalizedError {
    case unhandled(OSStatus)
    var errorDescription: String? {
        switch self { case .unhandled(let status): return "Secure storage error (\(status))." }
    }
}

struct KeychainValueStore: SecureValueStore {
    let service: String
    func read(_ key: String) throws -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainStoreError.unhandled(status) }
        guard let data = result as? Data else { throw KeychainStoreError.unhandled(errSecDecode) }
        return data
    }

    func write(_ data: Data, key: String) throws {
        let identity: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: key]
        let updateStatus = SecItemUpdate(identity as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw KeychainStoreError.unhandled(updateStatus) }
        var insert = identity
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(insert as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeychainStoreError.unhandled(addStatus) }
    }
}

final class PremiumTrialStore {
    private let storage: SecureValueStore
    private let calendar: Calendar
    private let now: () -> Date
    private let deviceKey = "premium.device.id"
    private let trialKey = "premium.lifetime.trial"

    init(storage: SecureValueStore = KeychainValueStore(service: "com.babymeter.premium"), calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.storage = storage; self.calendar = calendar; self.now = now
    }

    func record() throws -> PremiumTrialRecord? {
        guard let data = try storage.read(trialKey) else { return nil }
        return try JSONDecoder().decode(PremiumTrialRecord.self, from: data)
    }

    @discardableResult func start() throws -> PremiumTrialRecord {
        if let existing = try record() { return existing }
        let record = PremiumTrialRecord(deviceID: try deviceIdentifier(), startedAt: now(), canceledAt: nil)
        try save(record); return record
    }

    func cancel() throws {
        guard var value = try record(), value.canceledAt == nil else { return }
        value.canceledAt = now(); try save(value)
    }

    func state() throws -> PremiumTrialState {
        guard let value = try record() else { return .notStarted }
        if value.canceledAt != nil { return .canceled }
        let start = calendar.startOfDay(for: value.startedAt)
        let today = calendar.startOfDay(for: now())
        let elapsed = max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
        return elapsed < 3 ? .active(daysRemaining: 3 - elapsed) : .ended
    }

    private func deviceIdentifier() throws -> String {
        if let data = try storage.read(deviceKey), let value = String(data: data, encoding: .utf8), !value.isEmpty { return value }
        let value = UUID().uuidString
        try storage.write(Data(value.utf8), key: deviceKey)
        return value
    }
    private func save(_ value: PremiumTrialRecord) throws { try storage.write(JSONEncoder().encode(value), key: trialKey) }
}
