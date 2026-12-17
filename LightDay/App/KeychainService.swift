import Foundation
import Security

enum KeychainService {
    private static let service = "com.chenghao.lightday.apikeys"

    struct AccessError: LocalizedError {
        let status: OSStatus

        var errorDescription: String? {
            "无法访问系统钥匙串（\(status)），请解锁设备后重试。"
        }
    }

    private static func query(for account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    static func save(_ value: String, for account: String) throws {
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let filter = query(for: account)
        if key.isEmpty {
            let status = SecItemDelete(filter as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw AccessError(status: status) }
            return
        }

        let attributes: [String: Any] = [
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        var status = SecItemUpdate(filter as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = filter.merging(attributes) { _, new in new }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw AccessError(status: status) }
    }

    static func contains(_ account: String) throws -> Bool {
        let status = SecItemCopyMatching(query(for: account) as CFDictionary, nil)
        if status == errSecItemNotFound { return false }
        guard status == errSecSuccess else { throw AccessError(status: status) }
        return true
    }

    static func read(for account: String) throws -> String {
        var filter = query(for: account)
        filter[kSecReturnData as String] = true
        filter[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(filter as CFDictionary, &item)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
            throw AccessError(status: status == errSecSuccess ? errSecDecode : status)
        }
        return value
    }
}
