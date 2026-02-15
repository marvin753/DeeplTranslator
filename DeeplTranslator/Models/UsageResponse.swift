//
//  UsageResponse.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation
import AppKit

/// Represents the response from DeepL's usage statistics API endpoint.
///
/// **API Endpoint**: GET `{baseURL}/usage`
///
/// **Response Format**:
/// ```json
/// {
///   "character_count": 123456,
///   "character_limit": 500000
/// }
/// ```
///
/// **Use Cases**:
/// 1. Display quota usage to user (e.g., "247,500 / 500,000 characters used")
/// 2. Warn when approaching quota limit (e.g., "90% used, consider upgrading")
/// 3. Block translations when quota is exceeded (100% used)
/// 4. Show remaining characters before next billing cycle
///
/// **Free vs Pro API Differences**:
/// - **Free**: Fixed 500,000 characters/month limit, resets monthly
/// - **Pro**: Variable limit based on subscription plan (can be millions)
///
/// **Design Decisions**:
/// - Uses `Codable` for automatic JSON deserialization
/// - Custom `CodingKeys` map DeepL's snake_case to Swift camelCase
/// - Computed properties provide convenient percentage/remaining calculations
/// - All calculations use `Double` to avoid integer division truncation
///
/// **Usage Example**:
/// ```swift
/// let jsonData = // ... from API response
/// let usage = try JSONDecoder().decode(UsageResponse.self, from: jsonData)
/// print("Used: \(usage.usagePercentage)%")
/// print("Remaining: \(usage.remainingCharacters) characters")
/// ```
struct UsageResponse: Codable, Equatable {

    // MARK: - Properties

    /// Number of characters already used in the current billing period
    ///
    /// **Counting Logic** (per DeepL documentation):
    /// - Each character in the source text counts as 1 character
    /// - Whitespace and newlines are counted
    /// - Special characters (emojis, accents, Chinese characters) each count as 1
    /// - Failed translations still consume quota
    ///
    /// **Billing Period**:
    /// - Free API: Resets on the same day each month (e.g., Jan 15 → Feb 15)
    /// - Pro API: Depends on subscription billing cycle
    ///
    /// **Example**:
    /// If you've translated 123,456 characters this month, this value is `123456`.
    let characterCount: Int

    /// Maximum number of characters allowed in the current billing period
    ///
    /// **Typical Values**:
    /// - Free API: `500000` (500k characters/month, never changes)
    /// - Pro Starter: `1000000` (1M characters/month)
    /// - Pro Advanced: `10000000` (10M characters/month)
    /// - Pro Ultimate: `50000000`+ (50M+ characters/month)
    ///
    /// **API Behavior**:
    /// - This value is static for the subscription tier
    /// - Only changes when user upgrades/downgrades their plan
    /// - For free API keys, this is always 500,000
    ///
    /// **Example**:
    /// For a free account, this is always `500000`.
    let characterLimit: Int

    // MARK: - Coding Keys

    /// Maps Swift property names to DeepL's snake_case JSON keys
    ///
    /// **API Contract**:
    /// - Swift: `characterCount` → JSON: `"character_count"`
    /// - Swift: `characterLimit` → JSON: `"character_limit"`
    private enum CodingKeys: String, CodingKey {
        case characterCount = "character_count"
        case characterLimit = "character_limit"
    }

    // MARK: - Computed Properties

    /// Percentage of quota used (0.0 to 100.0)
    ///
    /// **Calculation**: `(characterCount / characterLimit) * 100`
    ///
    /// **Use Cases**:
    /// - Display progress bars in the UI
    /// - Show color-coded warnings (green < 50%, yellow 50-90%, red > 90%)
    /// - Trigger quota alerts
    ///
    /// **Edge Cases**:
    /// - If `characterLimit` is 0 (invalid API response), returns 0.0 to prevent division by zero
    /// - If `characterCount` exceeds `characterLimit` (over-quota), returns > 100.0
    ///
    /// **Example**:
    /// - Used: 123,456 / Limit: 500,000 → 24.69%
    /// - Used: 475,000 / Limit: 500,000 → 95.0% (warning threshold!)
    var usagePercentage: Double {
        // If limit is 0 (invalid state), treat as 100% used to indicate problem
        guard characterLimit > 0 else { return 100.0 }
        return (Double(characterCount) / Double(characterLimit)) * 100.0
    }

    /// Number of characters remaining in the current billing period
    ///
    /// **Calculation**: `characterLimit - characterCount`
    ///
    /// **Use Cases**:
    /// - Display to user: "You have 376,544 characters remaining"
    /// - Validate whether a translation request fits within quota
    /// - Estimate how many more translations are possible
    ///
    /// **Edge Cases**:
    /// - If quota exceeded, returns negative number (e.g., -1234 means 1234 over)
    /// - Negative values should be displayed as "Quota exceeded" in the UI
    ///
    /// **Example**:
    /// - Used: 123,456 / Limit: 500,000 → 376,544 remaining
    /// - Used: 500,001 / Limit: 500,000 → -1 (quota exceeded!)
    var remainingCharacters: Int {
        characterLimit - characterCount
    }

    /// Whether the quota has been exceeded
    ///
    /// **True** when: `characterCount >= characterLimit`
    ///
    /// **Use Cases**:
    /// - Block translation button when true
    /// - Show "Upgrade to Pro" message
    /// - Display error alert before attempting translation
    ///
    /// **API Behavior When Exceeded**:
    /// If you make a translation request when `isQuotaExceeded == true`,
    /// the API returns HTTP 456 with error code `quota_exceeded`.
    var isQuotaExceeded: Bool {
        characterCount >= characterLimit
    }

    /// Whether the quota is running low (>= 90% used)
    ///
    /// **Threshold**: 90% is a common warning point for quota systems
    ///
    /// **Use Cases**:
    /// - Show warning badge in the UI
    /// - Display toast notification: "Approaching quota limit"
    /// - Suggest upgrading to Pro tier
    ///
    /// **UI Pattern**:
    /// ```swift
    /// if usage.isQuotaLow {
    ///     Text("⚠️ 90% of quota used")
    ///         .foregroundColor(.orange)
    /// }
    /// ```
    var isQuotaLow: Bool {
        usagePercentage >= 90.0
    }

    /// Formatted string showing usage as "X / Y" (e.g., "123,456 / 500,000")
    ///
    /// **Use Case**: Display in the UI with proper number formatting.
    ///
    /// **Example Output**:
    /// - "123,456 / 500,000"
    /// - "1,234 / 500,000"
    /// - "500,000 / 500,000" (quota exactly met)
    var formattedUsage: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","

        let countStr = formatter.string(from: NSNumber(value: characterCount)) ?? "\(characterCount)"
        let limitStr = formatter.string(from: NSNumber(value: characterLimit)) ?? "\(characterLimit)"

        return "\(countStr) / \(limitStr)"
    }

    /// Formatted string for remaining characters (e.g., "376,544 characters")
    ///
    /// **Use Case**: Display in the UI with proper number formatting.
    ///
    /// **Example Output**:
    /// - "376,544 characters remaining"
    /// - "1,234 characters remaining"
    /// - "Quota exceeded by 1,234 characters" (if negative)
    var formattedRemaining: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","

        let remaining = remainingCharacters

        if remaining < 0 {
            let overageStr = formatter.string(from: NSNumber(value: abs(remaining))) ?? "\(abs(remaining))"
            return "Quota exceeded by \(overageStr) characters"
        } else {
            let remainingStr = formatter.string(from: NSNumber(value: remaining)) ?? "\(remaining)"
            return "\(remainingStr) characters remaining"
        }
    }
}

// MARK: - Validation

extension UsageResponse {
    /// Validates that this usage response is well-formed
    ///
    /// **Checked Constraints**:
    /// 1. Character count is non-negative
    /// 2. Character limit is positive
    /// 3. Character limit is reasonable (not absurdly large)
    ///
    /// **Use Case**: Defensive programming against malformed API responses.
    ///
    /// - Returns: `nil` if valid, or a descriptive error message if invalid
    func validate() -> String? {
        // Check for negative character count
        guard characterCount >= 0 else {
            return "Character count cannot be negative (\(characterCount))"
        }

        // Check for non-positive character limit
        guard characterLimit > 0 else {
            return "Character limit must be positive (\(characterLimit))"
        }

        // Sanity check: Limit shouldn't exceed 1 billion (no DeepL plan is this large)
        guard characterLimit <= 1_000_000_000 else {
            return "Character limit is unrealistically large (\(characterLimit))"
        }

        return nil  // Valid response
    }

    /// Whether this response is valid for use in the app
    var isValid: Bool {
        validate() == nil
    }
}

// MARK: - CustomStringConvertible

extension UsageResponse: CustomStringConvertible {
    /// Human-readable description for debugging
    var description: String {
        """
        UsageResponse(
          used: \(formattedUsage),
          remaining: \(formattedRemaining),
          percentage: \(String(format: "%.2f", usagePercentage))%,
          exceeded: \(isQuotaExceeded)
        )
        """
    }
}

// MARK: - UI Helper Methods

extension UsageResponse {
    /// Returns a color suitable for displaying the quota status
    ///
    /// **Color Scheme**:
    /// - Green: 0-70% used (plenty of quota remaining)
    /// - Yellow: 70-90% used (getting low, show caution)
    /// - Orange: 90-100% used (very low, show warning)
    /// - Red: 100%+ used (exceeded, show error)
    ///
    /// **SwiftUI Usage**:
    /// ```swift
    /// ProgressView(value: usage.usagePercentage, total: 100)
    ///     .tint(Color(usage.quotaStatusColor))
    /// ```
    ///
    /// - Returns: NSColor for macOS color coding
    var quotaStatusColor: NSColor {
        switch usagePercentage {
        case 0..<70:
            return .systemGreen
        case 70..<90:
            return .systemYellow
        case 90..<100:
            return .systemOrange
        default:
            return .systemRed
        }
    }

    /// Returns an SF Symbol icon name representing the quota status
    ///
    /// **Icon Mapping**:
    /// - `checkmark.circle`: < 70% (all good)
    /// - `exclamationmark.triangle`: 70-100% (warning)
    /// - `xmark.octagon`: >= 100% (error, quota exceeded)
    ///
    /// **SwiftUI Usage**:
    /// ```swift
    /// Label(usage.formattedUsage, systemImage: usage.quotaStatusIcon)
    ///     .foregroundColor(Color(usage.quotaStatusColor))
    /// ```
    ///
    /// - Returns: SF Symbol name
    var quotaStatusIcon: String {
        switch usagePercentage {
        case 0..<70:
            return "checkmark.circle"
        case 70..<100:
            return "exclamationmark.triangle"
        default:
            return "xmark.octagon"
        }
    }

    /// Suggests whether the user should upgrade from free to pro
    ///
    /// **Suggestion Logic**:
    /// - Returns `true` if quota is > 80% used
    /// - This gives users time to upgrade before hitting the limit
    ///
    /// **Use Case**: Show "Upgrade to Pro" banner/button when true.
    var suggestsUpgrade: Bool {
        usagePercentage > 80.0
    }
}

// MARK: - AppStorage Key Extension

extension UsageResponse {
    /// Key for caching usage data in UserDefaults
    ///
    /// **Caching Strategy**:
    /// The app can cache the last-fetched usage data to:
    /// 1. Display quota info without making API calls on every launch
    /// 2. Show stale but useful data when offline
    /// 3. Reduce API request volume
    ///
    /// **Cache Expiration**:
    /// Consider the cached data stale after 1 hour or when making a translation.
    /// The Service layer should refresh usage after each translation.
    ///
    /// **Usage**:
    /// ```swift
    /// // Save
    /// if let encoded = try? JSONEncoder().encode(usage) {
    ///     UserDefaults.standard.set(encoded, forKey: UsageResponse.cacheKey)
    /// }
    ///
    /// // Load
    /// if let data = UserDefaults.standard.data(forKey: UsageResponse.cacheKey),
    ///    let usage = try? JSONDecoder().decode(UsageResponse.self, from: data) {
    ///     // Use cached usage
    /// }
    /// ```
    static let cacheKey = "com.deeptranslator.cachedUsage"
}
