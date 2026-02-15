import Foundation

// MARK: - Input Sanitizer

/// Security utility for sanitizing and validating user input before API calls
/// Protects against injection attacks, encoding issues, and malformed data
enum InputSanitizer {

    // MARK: - Text Sanitization

    /// Sanitizes text input for translation API calls
    ///
    /// Performs the following operations:
    /// 1. Trims leading/trailing whitespace and newlines
    /// 2. Removes null bytes (security vulnerability)
    /// 3. Normalizes Unicode to canonical form (NFC)
    /// 4. Strips control characters except tabs and newlines
    /// 5. Enforces maximum character limit
    ///
    /// - Parameters:
    ///   - text: Raw user input string
    ///   - maxLength: Maximum allowed character count (default: 100,000)
    /// - Returns: Sanitized text safe for API submission
    static func sanitizeText(_ text: String, maxLength: Int = 100_000) -> String {
        var sanitized = text

        // 1. Trim leading/trailing whitespace and newlines
        // Prevents unnecessary API character usage
        sanitized = sanitized.trimmingCharacters(in: .whitespacesAndNewlines)

        // 2. Remove null characters (security)
        // Null bytes can cause string truncation or injection vulnerabilities
        sanitized = sanitized.replacingOccurrences(of: "\0", with: "")

        // 3. Normalize Unicode (NFC form)
        // Ensures consistent representation of accented characters
        // Example: é can be stored as single character or e + combining accent
        sanitized = sanitized.precomposedStringWithCanonicalMapping

        // 4. Remove control characters except newlines and tabs
        // Control characters (0x00-0x1F, 0x7F-0x9F) can cause rendering issues
        // We preserve \n (line feed) and \t (tab) as they're valid in text
        sanitized = sanitized.unicodeScalars.filter { scalar in
            scalar == "\n" || scalar == "\t" || !CharacterSet.controlCharacters.contains(scalar)
        }.map(String.init).joined()

        // 5. Limit length to prevent excessive API usage
        if sanitized.count > maxLength {
            sanitized = String(sanitized.prefix(maxLength))
        }

        return sanitized
    }

    /// Validates that text is suitable for translation after sanitization
    ///
    /// - Parameter text: Raw user input
    /// - Returns: True if text is non-empty after sanitization
    static func isValidForTranslation(_ text: String) -> Bool {
        let sanitized = sanitizeText(text)
        return !sanitized.isEmpty
    }

    /// Calculates character count for billing and usage tracking
    ///
    /// DeepL charges by character count, so this ensures accurate measurement
    ///
    /// - Parameter text: Text to count
    /// - Returns: Number of billable characters after sanitization
    static func characterCount(_ text: String) -> Int {
        return sanitizeText(text).count
    }

    // MARK: - API Key Validation

    /// Validates API key format (basic format check, not authentication)
    ///
    /// DeepL API keys have specific format requirements:
    /// - Minimum 36 characters (UUID-like structure)
    /// - Alphanumeric with hyphens and colons
    /// - Free keys end with ":fx"
    /// - Pro keys end with ":dx" (or may lack suffix)
    ///
    /// Note: This does NOT verify the key is valid with DeepL servers.
    /// Only checks if format appears correct.
    ///
    /// - Parameter key: The API key string to validate
    /// - Returns: True if format matches expected pattern
    static func isValidAPIKeyFormat(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)

        // DeepL keys are typically 36+ characters (UUID format with possible suffix)
        guard trimmed.count >= 36 else { return false }

        // Should contain only alphanumeric characters, hyphens, and colons
        // Example valid key: "a1b2c3d4-e5f6-g7h8-i9j0-k1l2m3n4o5p6:fx"
        let allowedCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-:"))
        guard trimmed.unicodeScalars.allSatisfy({ allowedCharacters.contains($0) }) else { return false }

        return true
    }

    /// Sanitizes API key input by trimming whitespace
    ///
    /// - Parameter key: Raw API key input
    /// - Returns: Cleaned API key ready for storage or API calls
    static func sanitizeAPIKey(_ key: String) -> String {
        return key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Label Validation

    /// Sanitizes label input for API key names and user-defined labels
    ///
    /// Labels are used to identify API keys in the UI. This ensures they're
    /// safe to store and display without causing issues.
    ///
    /// - Parameters:
    ///   - label: Raw label input
    ///   - maxLength: Maximum allowed length (default: 50 chars)
    /// - Returns: Sanitized label safe for storage and display
    static func sanitizeLabel(_ label: String, maxLength: Int = 50) -> String {
        var sanitized = label.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove null bytes that could cause string truncation
        sanitized = sanitized.replacingOccurrences(of: "\0", with: "")

        // Enforce maximum length to prevent UI overflow
        if sanitized.count > maxLength {
            sanitized = String(sanitized.prefix(maxLength))
        }

        return sanitized
    }

    /// Validates that label is non-empty and meets minimum requirements
    ///
    /// - Parameter label: Label to validate
    /// - Returns: True if label is valid after sanitization
    static func isValidLabel(_ label: String) -> Bool {
        let sanitized = sanitizeLabel(label)
        return !sanitized.isEmpty && sanitized.count >= 1
    }

    // MARK: - URL Validation

    /// Validates that URL is a legitimate DeepL API endpoint
    ///
    /// This prevents users from accidentally or maliciously pointing the app
    /// at non-DeepL servers, which could leak API keys or translation data.
    ///
    /// Valid endpoints:
    /// - https://api-free.deepl.com (Free API)
    /// - https://api.deepl.com (Pro API)
    ///
    /// - Parameter url: URL to validate
    /// - Returns: True if URL is an official DeepL endpoint
    static func isValidDeepLEndpoint(_ url: URL) -> Bool {
        // Only allow HTTPS to prevent man-in-the-middle attacks
        guard url.scheme == "https" else { return false }

        // Whitelist of official DeepL API hosts
        let validHosts = [
            "api-free.deepl.com",  // Free tier endpoint
            "api.deepl.com"         // Pro tier endpoint
        ]

        guard let host = url.host, validHosts.contains(host) else { return false }

        return true
    }
}

// MARK: - Convenience Extensions

extension String {
    /// Returns sanitized version of string for translation
    ///
    /// Example:
    /// ```swift
    /// let userInput = "  Hello\0World  "
    /// let safe = userInput.sanitizedForTranslation  // "HelloWorld"
    /// ```
    var sanitizedForTranslation: String {
        InputSanitizer.sanitizeText(self)
    }

    /// Returns true if string is valid for translation after sanitization
    ///
    /// Example:
    /// ```swift
    /// if userInput.isValidForTranslation {
    ///     await translateText(userInput)
    /// }
    /// ```
    var isValidForTranslation: Bool {
        InputSanitizer.isValidForTranslation(self)
    }

    /// Returns sanitized API key (trimmed whitespace)
    ///
    /// Example:
    /// ```swift
    /// let key = "  abc123-def456:fx  ".sanitizedAPIKey
    /// // Returns: "abc123-def456:fx"
    /// ```
    var sanitizedAPIKey: String {
        InputSanitizer.sanitizeAPIKey(self)
    }

    /// Returns true if string appears to be a valid API key format
    ///
    /// Note: This checks format only, not authenticity
    ///
    /// Example:
    /// ```swift
    /// if apiKey.isValidAPIKeyFormat {
    ///     // Proceed to test key with API
    /// } else {
    ///     // Show format error immediately
    /// }
    /// ```
    var isValidAPIKeyFormat: Bool {
        InputSanitizer.isValidAPIKeyFormat(self)
    }
}
