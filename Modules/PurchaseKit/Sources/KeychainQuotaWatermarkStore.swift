import Foundation

#if canImport(Security)
import Security

/// Production anti-rollback storage. The service is fixed and the account is
/// the injected opaque profile scope, so namespaces never use a nickname or an
/// account subject. The Keychain payload carries only a quota trust marker.
public actor KeychainQuotaWatermarkStore: QuotaWatermarkStore {
    private let service: String

    public init(service: String = "io.shaperoom.purchasekit.quota.watermark") {
        self.service = service
    }

    public func load(profile: QuotaProfileScope) async throws -> QuotaTrustedTime? {
        var query: [CFString: Any] = baseQuery(profile: profile)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw QuotaStoreFailure.keychain }
        do { return try JSONDecoder().decode(QuotaTrustedTime.self, from: data) }
        catch { throw QuotaStoreFailure.malformed }
    }

    public func store(_ value: QuotaTrustedTime, profile: QuotaProfileScope) async throws {
        if let existing = try await load(profile: profile), value.marker < existing.marker {
            throw QuotaStoreFailure.malformed
        }
        let data: Data
        do { data = try JSONEncoder().encode(value) }
        catch { throw QuotaStoreFailure.keychain }
        let query = baseQuery(profile: profile)
        let update = [kSecValueData: data] as CFDictionary
        let updateStatus = SecItemUpdate(query as CFDictionary, update)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw QuotaStoreFailure.keychain }

        var add = query
        add[kSecValueData] = data
        add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw QuotaStoreFailure.keychain }
    }

    public func clear(profile: QuotaProfileScope) async throws {
        let status = SecItemDelete(baseQuery(profile: profile) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw QuotaStoreFailure.keychain }
    }

    private func baseQuery(profile: QuotaProfileScope) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: profile.value
        ]
    }
}
#endif
