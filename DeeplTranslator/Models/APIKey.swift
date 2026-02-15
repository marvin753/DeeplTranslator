//
//  APIKey.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Represents a DeepL API key with its configuration and metadata.
///
/// **Architecture Design**:
/// This model separates the API key value (stored securely in Keychain) from its metadata
/// (stored in UserDefaults/JSON). The actual key string is never persisted here for security.
///
/// **Security Model**:
/// - The actual API key string is stored in macOS Keychain (handled by Services layer)
/// - Only metadata is stored in UserDefaults via the `Metadata` nested struct
/// - The `id` UUID serves as the Keychain lookup key
///
/// **Free vs Pro API**:
/// - Free API: `https://api-free.deepl.com/v2/` (500,000 chars/month)
/// - Pro API: `https://api.deepl.com/v2/` (unlimited based on plan)
///
/// **Usage Example**:
/// ```swift
/// let apiKey = APIKey(
///     label: "Personal Free Account",
///     isFreeAPI: true
/// )
/// print(apiKey.baseURL) // https://api-free.deepl.com/v2/
/// ```
struct APIKey: Identifiable, Codable, Equatable {

    // MARK: - Properties

    /// Unique identifier for this API key
    ///
    /// This UUID serves three purposes:
    /// 1. SwiftUI's `Identifiable` conformance for List/ForEach
    /// 2. Keychain lookup key for the actual API key string
    /// 3. Stable reference when keys are reordered or renamed
    let id: UUID

    /// User-friendly label for this API key
    ///
    /// Examples: "Work Account", "Personal Free", "Client Project - Acme Corp"
    /// This helps users distinguish between multiple API keys in the UI.
    var label: String

    /// Whether this key is for DeepL's free API tier
    ///
    /// **Critical for endpoint routing**:
    /// - `true`: Uses `api-free.deepl.com` (500k char limit)
    /// - `false`: Uses `api.deepl.com` (pro/business tier)
    ///
    /// This affects the `baseURL` computed property and quota limits.
    var isFreeAPI: Bool

    /// Whether this key is currently active for translations
    ///
    /// **Single Active Key Design**:
    /// The app uses only one active key at a time. When setting a key to active,
    /// the ViewModel/Service layer should deactivate all other keys.
    ///
    /// **Use Cases for Multiple Keys**:
    /// - Switch between free/pro accounts
    /// - Rotate keys when quota is exceeded
    /// - Separate personal/work accounts
    var isActive: Bool

    /// When this API key was first added to the app
    ///
    /// Useful for:
    /// - Displaying key age in the UI
    /// - Sorting keys chronologically
    /// - Compliance/audit trails
    let createdAt: Date

    /// When this API key was last used for a translation
    ///
    /// **Tracking Strategy**:
    /// - `nil` = never used since creation
    /// - Updated on every successful API call (translation or usage check)
    /// - Used to identify stale/unused keys
    ///
    /// The Service layer should update this after successful API requests.
    var lastUsedAt: Date?

    // MARK: - Computed Properties

    /// The base URL for DeepL API requests
    ///
    /// **Endpoint Selection**:
    /// - Free tier: `https://api-free.deepl.com/v2/`
    /// - Pro tier: `https://api.deepl.com/v2/`
    ///
    /// All API endpoints (translate, usage, etc.) append to this base URL.
    ///
    /// **Static Initialization**: URLs are validated once at compile time using static lazy initialization.
    private static let freeAPIBaseURL: URL = {
        guard let url = URL(string: "https://api-free.deepl.com/v2/") else {
            fatalError("Invalid DeepL Free API URL - this is a programming error")
        }
        return url
    }()

    private static let proAPIBaseURL: URL = {
        guard let url = URL(string: "https://api.deepl.com/v2/") else {
            fatalError("Invalid DeepL Pro API URL - this is a programming error")
        }
        return url
    }()

    var baseURL: URL {
        isFreeAPI ? Self.freeAPIBaseURL : Self.proAPIBaseURL
    }

    /// Returns a human-readable tier name for UI display
    var tierName: String {
        isFreeAPI ? "Free" : "Pro"
    }

    /// Whether this key has ever been used for a translation
    var hasBeenUsed: Bool {
        lastUsedAt != nil
    }

    // MARK: - Initializers

    /// Creates a new API key with default values
    ///
    /// **Default Behavior**:
    /// - Generates a new UUID for Keychain storage
    /// - Sets `createdAt` to current time
    /// - Initializes `lastUsedAt` as `nil` (never used)
    /// - Defaults to inactive (must be explicitly activated)
    ///
    /// - Parameters:
    ///   - id: Unique identifier (defaults to new UUID)
    ///   - label: User-friendly name for the key
    ///   - isFreeAPI: Whether this is a free-tier key (defaults to true)
    ///   - isActive: Whether this key is currently active (defaults to false)
    ///   - createdAt: Creation timestamp (defaults to now)
    ///   - lastUsedAt: Last usage timestamp (defaults to nil)
    init(
        id: UUID = UUID(),
        label: String,
        isFreeAPI: Bool = true,
        isActive: Bool = false,
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil
    ) {
        self.id = id
        self.label = label
        self.isFreeAPI = isFreeAPI
        self.isActive = isActive
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
    }

    // MARK: - Nested Types

    /// Metadata for storing in UserDefaults/JSON (excludes the actual API key)
    ///
    /// **Security Pattern**:
    /// This struct contains everything EXCEPT the sensitive API key value itself.
    /// The actual key is stored separately in macOS Keychain using the `id` as lookup.
    ///
    /// **Persistence Strategy**:
    /// ```swift
    /// // Service layer example:
    /// // 1. Store metadata in UserDefaults
    /// let metadata = apiKey.metadata
    /// UserDefaults.standard.set(encodedMetadata, forKey: "apiKeyMetadata")
    ///
    /// // 2. Store actual key in Keychain
    /// Keychain.save(actualKeyString, forID: apiKey.id)
    /// ```
    ///
    /// **Reconstruction**:
    /// The `APIKey` can be fully reconstructed from `Metadata` + Keychain lookup,
    /// but the key value never leaves the secure Keychain storage.
    struct Metadata: Codable, Equatable {
        let id: UUID
        var label: String
        var isFreeAPI: Bool
        var isActive: Bool
        let createdAt: Date
        var lastUsedAt: Date?

        /// Converts this metadata back to a full APIKey instance
        ///
        /// **Note**: The actual API key value must still be retrieved
        /// separately from Keychain using the `id` field.
        func toAPIKey() -> APIKey {
            APIKey(
                id: id,
                label: label,
                isFreeAPI: isFreeAPI,
                isActive: isActive,
                createdAt: createdAt,
                lastUsedAt: lastUsedAt
            )
        }
    }

    /// Extract metadata for UserDefaults storage
    ///
    /// Use this when persisting API key configurations without exposing
    /// the actual key value outside of Keychain.
    var metadata: Metadata {
        Metadata(
            id: id,
            label: label,
            isFreeAPI: isFreeAPI,
            isActive: isActive,
            createdAt: createdAt,
            lastUsedAt: lastUsedAt
        )
    }

    // MARK: - Validation

    /// Validates the format of a DeepL API key string
    ///
    /// **DeepL API Key Format** (as of 2025):
    /// - Ends with `:fx` suffix for free-tier keys
    /// - Pro keys typically have no suffix or different patterns
    /// - Keys are UUID-like strings with hyphens
    ///
    /// **Conservative Validation**:
    /// We only check for basic non-empty string and reasonable length.
    /// The actual validation happens server-side when making API calls.
    ///
    /// - Parameter keyString: The API key to validate
    /// - Returns: `true` if the key appears valid, `false` otherwise
    static func isValidKeyFormat(_ keyString: String) -> Bool {
        let trimmed = keyString.trimmingCharacters(in: .whitespacesAndNewlines)

        // Basic checks:
        // 1. Not empty
        // 2. Reasonable length (DeepL keys are typically 36-40 characters)
        // 3. Contains only alphanumeric, hyphens, and colons
        guard !trimmed.isEmpty,
              trimmed.count >= 20,  // Minimum reasonable length
              trimmed.count <= 100  // Maximum reasonable length
        else {
            return false
        }

        // Check for valid characters (alphanumeric + hyphens + colons)
        let allowedCharacters = CharacterSet.alphanumerics
            .union(CharacterSet(charactersIn: "-:"))

        return trimmed.unicodeScalars.allSatisfy { allowedCharacters.contains($0) }
    }

    /// Detects if a key string is for the free API tier
    ///
    /// **Detection Logic**:
    /// Free API keys end with `:fx` suffix (e.g., `abc-123-def:fx`)
    /// Pro/Business keys typically don't have this suffix.
    ///
    /// - Parameter keyString: The API key to check
    /// - Returns: `true` if this appears to be a free-tier key
    static func detectsFreeAPI(from keyString: String) -> Bool {
        keyString.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix(":fx")
    }
}

// MARK: - CustomStringConvertible

extension APIKey: CustomStringConvertible {
    /// Human-readable description for debugging
    ///
    /// **Security Note**: This intentionally omits the actual API key value.
    /// Only shows metadata that's safe for logging/debugging.
    var description: String {
        """
        APIKey(
            id: \(id.uuidString),
            label: "\(label)",
            tier: \(tierName),
            active: \(isActive),
            created: \(createdAt),
            lastUsed: \(lastUsedAt?.description ?? "never")
        )
        """
    }
}

// MARK: - Convenience Methods

extension APIKey {
    /// Creates a copy of this API key with updated fields
    ///
    /// **Immutability Pattern**: Even though properties are `var`, this method
    /// provides a functional approach to creating modified copies.
    ///
    /// - Parameters:
    ///   - label: New label (defaults to current)
    ///   - isFreeAPI: New API tier (defaults to current)
    ///   - isActive: New active state (defaults to current)
    ///   - lastUsedAt: New last used date (defaults to current)
    /// - Returns: A new APIKey instance with updated values
    func with(
        label: String? = nil,
        isFreeAPI: Bool? = nil,
        isActive: Bool? = nil,
        lastUsedAt: Date? = nil
    ) -> APIKey {
        APIKey(
            id: self.id,  // ID never changes
            label: label ?? self.label,
            isFreeAPI: isFreeAPI ?? self.isFreeAPI,
            isActive: isActive ?? self.isActive,
            createdAt: self.createdAt,  // Creation date never changes
            lastUsedAt: lastUsedAt ?? self.lastUsedAt
        )
    }

    /// Updates the last used timestamp to now
    ///
    /// Call this after successful API requests to track key usage.
    ///
    /// - Returns: A new APIKey instance with updated `lastUsedAt`
    func markAsUsed() -> APIKey {
        with(lastUsedAt: Date())
    }
}
