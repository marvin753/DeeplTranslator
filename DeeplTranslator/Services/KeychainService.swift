//
//  KeychainService.swift
//  DeepLTranslator
//
//  Created on 2025-12-03.
//  Secure API key storage service using macOS Keychain
//

import Foundation
import Security

/// Thread-safe service for securely storing, retrieving, and managing API keys in the macOS Keychain.
///
/// Security Architecture:
/// - Keys are stored using kSecClassGenericPassword with maximum security attributes
/// - Access restricted to kSecAttrAccessibleWhenUnlockedThisDeviceOnly (no iCloud sync, device-locked protection)
/// - All operations are atomic and properly handle race conditions
/// - No key values are ever logged or included in error messages
///
/// Usage:
/// ```swift
/// let keychain = KeychainService.shared
/// try keychain.saveKey("deepl-auth-key-xxx", forID: apiKeyUUID)
/// let key = try keychain.retrieveKey(forID: apiKeyUUID)
/// ```
final class KeychainService {

    // MARK: - Singleton

    /// Shared singleton instance for application-wide keychain access
    static let shared = KeychainService()

    // MARK: - Properties

    /// Service identifier used to namespace keychain items for this application
    /// This prevents conflicts with other applications' keychain data
    private let serviceIdentifier = "com.deepltranslator.app"

    /// Serial queue to ensure thread-safe keychain operations
    /// While Security framework is thread-safe, this ensures atomic compound operations
    private let queue = DispatchQueue(label: "com.deepltranslator.keychain", qos: .userInitiated)

    // MARK: - Initialization

    /// Private initializer to enforce singleton pattern
    private init() {}

    // MARK: - Public API

    /// Saves an API key securely to the macOS Keychain.
    ///
    /// Security Implementation:
    /// - Deletes any existing key with the same ID to prevent duplicates
    /// - Uses kSecAttrAccessibleWhenUnlockedThisDeviceOnly for maximum security
    /// - Key is only accessible when device is unlocked
    /// - Key is NOT synced to iCloud or other devices
    /// - Stores key data encrypted by the Keychain infrastructure
    ///
    /// - Parameters:
    ///   - key: The API key string to store securely (will be UTF-8 encoded)
    ///   - id: The UUID identifying this key (used as the keychain account name)
    /// - Throws: KeychainError.unableToSave if the save operation fails
    ///
    /// - Note: This method is thread-safe and can be called from any queue
    func saveKey(_ key: String, forID id: UUID) throws {
        try queue.sync {
            // Convert key string to Data using UTF-8 encoding
            // Force unwrap is safe here as UTF-8 encoding never fails for valid strings
            guard let keyData = key.data(using: .utf8) else {
                throw KeychainError.unableToSave(status: errSecParam)
            }

            // First, attempt to delete any existing item with this ID
            // This prevents errSecDuplicateItem errors and ensures we have the latest value
            // We ignore errors here because the item might not exist (which is fine)
            try? deleteKeyInternal(forID: id)

            // Construct the keychain query dictionary
            // This defines what we're saving and how it should be protected
            let query: [String: Any] = [
                // Item class: Generic password (vs. internet password, certificate, etc.)
                kSecClass as String: kSecClassGenericPassword,

                // Service identifier: Namespaces this item to our app
                kSecAttrService as String: serviceIdentifier,

                // Account identifier: The unique ID for this specific key
                kSecAttrAccount as String: id.uuidString,

                // The actual encrypted data to store
                kSecValueData as String: keyData,

                // CRITICAL SECURITY ATTRIBUTE:
                // kSecAttrAccessibleWhenUnlockedThisDeviceOnly provides maximum security:
                // 1. Key is only accessible when the device is unlocked (not after first unlock)
                // 2. Key is bound to this device only (no iCloud Keychain sync)
                // 3. Key is not included in backups
                // 4. Key is protected by the device's hardware encryption
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            ]

            // Attempt to add the item to the keychain
            let status = SecItemAdd(query as CFDictionary, nil)

            // Check if the operation succeeded
            guard status == errSecSuccess else {
                // Map duplicate item errors explicitly (shouldn't happen due to delete above)
                if status == errSecDuplicateItem {
                    throw KeychainError.duplicateItem
                }
                throw KeychainError.unableToSave(status: status)
            }
        }
    }

    /// Retrieves an API key from the macOS Keychain.
    ///
    /// Security Implementation:
    /// - Uses kSecMatchLimitOne to retrieve exactly one item
    /// - Returns decrypted data from the keychain
    /// - Key value is never logged or exposed in error messages
    ///
    /// - Parameter id: The UUID of the key to retrieve
    /// - Returns: The decrypted API key string
    /// - Throws:
    ///   - KeychainError.itemNotFound if no key exists for this ID
    ///   - KeychainError.unexpectedData if the stored data is corrupted or invalid
    ///
    /// - Note: This method is thread-safe and can be called from any queue
    func retrieveKey(forID id: UUID) throws -> String {
        try queue.sync {
            // Construct the search query
            let query: [String: Any] = [
                // Item class: Must match what we used when saving
                kSecClass as String: kSecClassGenericPassword,

                // Service identifier: Scope to our app's items
                kSecAttrService as String: serviceIdentifier,

                // Account identifier: The specific key we're looking for
                kSecAttrAccount as String: id.uuidString,

                // Request the actual data be returned (not just attributes)
                kSecReturnData as String: true,

                // Only return one item (there should only be one anyway)
                kSecMatchLimit as String: kSecMatchLimitOne
            ]

            // Variable to hold the returned data
            var result: AnyObject?

            // Attempt to retrieve the item from the keychain
            let status = SecItemCopyMatching(query as CFDictionary, &result)

            // Handle the result status
            switch status {
            case errSecSuccess:
                // Successfully retrieved the item
                // Safely cast the result to Data
                guard let keyData = result as? Data else {
                    throw KeychainError.unexpectedData
                }

                // Decode the Data back to a String using UTF-8
                guard let keyString = String(data: keyData, encoding: .utf8) else {
                    throw KeychainError.unexpectedData
                }

                return keyString

            case errSecItemNotFound:
                // No item exists with this ID
                throw KeychainError.itemNotFound

            default:
                // Some other error occurred
                throw KeychainError.unexpectedData
            }
        }
    }

    /// Deletes an API key from the macOS Keychain.
    ///
    /// Security Implementation:
    /// - Permanently removes the encrypted key from the keychain
    /// - Cannot be undone - key is irrecoverably deleted
    ///
    /// - Parameter id: The UUID of the key to delete
    /// - Throws: KeychainError.unableToDelete if the deletion fails (except for itemNotFound)
    ///
    /// - Note: This method does NOT throw if the item doesn't exist (idempotent operation)
    /// - Note: This method is thread-safe and can be called from any queue
    func deleteKey(forID id: UUID) throws {
        try queue.sync {
            try deleteKeyInternal(forID: id)
        }
    }

    /// Updates an existing API key with a new value.
    ///
    /// Security Implementation:
    /// - Uses SecItemUpdate for atomic update operation
    /// - Falls back to save if item doesn't exist
    /// - Maintains the same security attributes (kSecAttrAccessibleWhenUnlockedThisDeviceOnly)
    ///
    /// - Parameters:
    ///   - newKey: The new API key value to store
    ///   - id: The UUID of the key to update
    /// - Throws: KeychainError.unableToUpdate if the update operation fails
    ///
    /// - Note: This method is thread-safe and can be called from any queue
    func updateKey(_ newKey: String, forID id: UUID) throws {
        try queue.sync {
            // Convert new key string to Data
            guard let keyData = newKey.data(using: .utf8) else {
                throw KeychainError.unableToUpdate(status: errSecParam)
            }

            // Construct the search query to find the existing item
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: serviceIdentifier,
                kSecAttrAccount as String: id.uuidString
            ]

            // Construct the update dictionary with the new data
            let attributesToUpdate: [String: Any] = [
                kSecValueData as String: keyData
            ]

            // Attempt to update the item
            let status = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)

            // Handle the result
            switch status {
            case errSecSuccess:
                // Update successful
                return

            case errSecItemNotFound:
                // Item doesn't exist, so create it instead
                try saveKey(newKey, forID: id)

            default:
                // Update failed with some other error
                throw KeychainError.unableToUpdate(status: status)
            }
        }
    }

    /// Checks if an API key exists in the keychain without retrieving its value.
    ///
    /// Security Implementation:
    /// - Does not retrieve the actual key data (more efficient and secure)
    /// - Only checks for existence of the item
    ///
    /// - Parameter id: The UUID to check for
    /// - Returns: `true` if a key exists for this ID, `false` otherwise
    ///
    /// - Note: This method is thread-safe and can be called from any queue
    /// - Note: This method never throws - returns false on any error
    func keyExists(forID id: UUID) -> Bool {
        queue.sync {
            // Construct the search query
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: serviceIdentifier,
                kSecAttrAccount as String: id.uuidString,

                // Don't return any data, we just want to know if it exists
                kSecReturnData as String: false,

                // Only check for one item
                kSecMatchLimit as String: kSecMatchLimitOne
            ]

            // Attempt to find the item
            let status = SecItemCopyMatching(query as CFDictionary, nil)

            // Return true only if the item was found
            return status == errSecSuccess
        }
    }

    // MARK: - Private Helpers

    /// Internal delete implementation without thread synchronization.
    /// Must only be called from within queue.sync blocks.
    ///
    /// - Parameter id: The UUID of the key to delete
    /// - Throws: KeychainError.unableToDelete if deletion fails
    private func deleteKeyInternal(forID id: UUID) throws {
        // Construct the deletion query
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: id.uuidString
        ]

        // Attempt to delete the item
        let status = SecItemDelete(query as CFDictionary)

        // Handle the result
        // Note: We don't throw for errSecItemNotFound because deletion is idempotent
        // (deleting a non-existent item is a successful no-op)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unableToDelete(status: status)
        }
    }
}

// MARK: - Error Handling

/// Comprehensive error types for keychain operations.
///
/// Security Note: Error descriptions never include actual key values or sensitive data.
/// They provide enough information for debugging without compromising security.
enum KeychainError: Error, LocalizedError {

    /// Unable to save a key to the keychain
    /// - Parameter status: The OSStatus error code from Security framework
    case unableToSave(status: OSStatus)

    /// Unable to update an existing key
    /// - Parameter status: The OSStatus error code from Security framework
    case unableToUpdate(status: OSStatus)

    /// Unable to delete a key from the keychain
    /// - Parameter status: The OSStatus error code from Security framework
    case unableToDelete(status: OSStatus)

    /// The requested keychain item was not found
    case itemNotFound

    /// The data retrieved from the keychain was in an unexpected format or corrupted
    case unexpectedData

    /// Attempted to save a key that already exists
    case duplicateItem

    /// User-friendly error descriptions for display in UI
    ///
    /// CRITICAL SECURITY REQUIREMENT:
    /// These descriptions NEVER include the actual key value or any sensitive data.
    /// They provide actionable information for users without compromising security.
    var errorDescription: String? {
        switch self {
        case .unableToSave(let status):
            return "Unable to save API key to secure storage. Error code: \(status). Please ensure your device is unlocked and try again."

        case .unableToUpdate(let status):
            return "Unable to update API key in secure storage. Error code: \(status). Please try removing and re-adding the key."

        case .unableToDelete(let status):
            return "Unable to remove API key from secure storage. Error code: \(status). Please try again or restart the application."

        case .itemNotFound:
            return "The requested API key was not found in secure storage. Please add a valid API key in Settings."

        case .unexpectedData:
            return "The stored API key data is corrupted or invalid. Please remove and re-add your API key."

        case .duplicateItem:
            return "This API key already exists in secure storage. Please use update instead of save, or delete the existing key first."
        }
    }

    /// Technical failure reason for logging and debugging
    ///
    /// SECURITY: These should only be used in internal logs, never displayed to users
    /// and never in situations where logs might be exposed
    var failureReason: String? {
        switch self {
        case .unableToSave(let status):
            return "SecItemAdd failed with status: \(status) (\(securityErrorMessage(for: status)))"

        case .unableToUpdate(let status):
            return "SecItemUpdate failed with status: \(status) (\(securityErrorMessage(for: status)))"

        case .unableToDelete(let status):
            return "SecItemDelete failed with status: \(status) (\(securityErrorMessage(for: status)))"

        case .itemNotFound:
            return "SecItemCopyMatching returned errSecItemNotFound"

        case .unexpectedData:
            return "Retrieved data could not be converted to String or was nil"

        case .duplicateItem:
            return "SecItemAdd returned errSecDuplicateItem"
        }
    }

    /// Converts OSStatus error codes to human-readable messages
    ///
    /// - Parameter status: The OSStatus error code from Security framework
    /// - Returns: A string describing the error
    private func securityErrorMessage(for status: OSStatus) -> String {
        // Get the error message from the Security framework if available
        if let errorMessage = SecCopyErrorMessageString(status, nil) as String? {
            return errorMessage
        }

        // Fallback to common error codes
        switch status {
        case errSecParam:
            return "Invalid parameter"
        case errSecAllocate:
            return "Memory allocation failure"
        case errSecNotAvailable:
            return "Keychain not available"
        case errSecAuthFailed:
            return "Authentication failed"
        case errSecDuplicateItem:
            return "Duplicate item"
        case errSecItemNotFound:
            return "Item not found"
        case errSecInteractionNotAllowed:
            return "User interaction not allowed"
        case errSecDecode:
            return "Decode error"
        default:
            return "Unknown error"
        }
    }
}
