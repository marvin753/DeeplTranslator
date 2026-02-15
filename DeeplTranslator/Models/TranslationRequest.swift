//
//  TranslationRequest.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Represents a translation request to the DeepL API.
///
/// **API Endpoint**: POST `{baseURL}/translate`
///
/// **Request Format**:
/// ```json
/// {
///   "text": ["Hello, World!", "Second text"],
///   "target_lang": "DE",
///   "source_lang": "EN"  // optional, auto-detect if omitted
/// }
/// ```
///
/// **Design Decisions**:
/// - Uses `Codable` for automatic JSON serialization
/// - Custom `CodingKeys` map Swift property names to DeepL's snake_case API
/// - `text` is an array to support batch translations (though this app focuses on single texts)
/// - `sourceLang` is optional to enable auto-detection (DeepL's recommended approach)
///
/// **Usage Example**:
/// ```swift
/// let request = TranslationRequest(
///     text: ["Hello, World!"],
///     targetLang: "DE",
///     sourceLang: nil  // Auto-detect source language
/// )
///
/// let jsonData = try JSONEncoder().encode(request)
/// // {"text":["Hello, World!"],"target_lang":"DE"}
/// ```
struct TranslationRequest: Codable, Equatable {

    // MARK: - Properties

    /// The text(s) to translate
    ///
    /// **DeepL API Behavior**:
    /// - Accepts an array of strings for batch translation
    /// - Maximum 50 texts per request (API limit)
    /// - Each text can be up to 30,000 bytes (not characters)
    /// - Empty strings are not allowed
    ///
    /// **App Usage**:
    /// This app typically sends single-text translations, but the array structure
    /// is preserved for future batch support and API compatibility.
    ///
    /// **Character Counting**:
    /// DeepL counts newlines as separate characters, so "Hello\nWorld" = 11 characters.
    let text: [String]

    /// The target language code (e.g., "DE", "EN-US", "PT-BR")
    ///
    /// **REQUIRED FIELD**: DeepL API mandates this parameter.
    ///
    /// **Regional Variants**:
    /// For languages with variants (English, Portuguese, Chinese), you MUST specify
    /// the regional code:
    /// - English: "EN-GB" or "EN-US" (not "EN")
    /// - Portuguese: "PT-BR" or "PT-PT" (not "PT")
    /// - Chinese: "ZH" or "ZH-HANS" or "ZH-HANT"
    ///
    /// **Source**: Use `Language.targetLanguages` for valid values.
    let targetLang: String

    /// The source language code (e.g., "EN", "FR", "JA")
    ///
    /// **OPTIONAL FIELD**: When `nil`, DeepL auto-detects the source language.
    ///
    /// **Auto-Detection Recommendations**:
    /// - DeepL's auto-detection is highly accurate (recommended for most use cases)
    /// - Explicitly specifying source language can improve:
    ///   1. Translation speed (skips detection step)
    ///   2. Accuracy for ambiguous texts
    ///   3. Consistency when translating similar texts
    ///
    /// **Regional Variants**:
    /// For source languages, use BASE codes only (no regional variants):
    /// - Use "EN" (not "EN-US" or "EN-GB")
    /// - Use "PT" (not "PT-BR" or "PT-PT")
    /// - Use "ZH" (not "ZH-HANS" or "ZH-HANT")
    ///
    /// **Source**: Use `Language.sourceLanguages` for valid values.
    let sourceLang: String?

    // MARK: - Coding Keys

    /// Maps Swift property names to DeepL's snake_case JSON keys
    ///
    /// **API Contract**:
    /// - Swift: `targetLang` → JSON: `"target_lang"`
    /// - Swift: `sourceLang` → JSON: `"source_lang"`
    /// - Swift: `text` → JSON: `"text"` (no change)
    ///
    /// Without this, Codable would encode as `"targetLang"` which the API rejects.
    private enum CodingKeys: String, CodingKey {
        case text
        case targetLang = "target_lang"
        case sourceLang = "source_lang"
    }

    // MARK: - Initializers

    /// Creates a translation request
    ///
    /// **Validation**:
    /// This initializer does NOT validate:
    /// - Whether language codes are valid (Service layer handles this)
    /// - Whether text array is empty (API will reject)
    /// - Text length limits (API will reject)
    ///
    /// Validation is deferred to the Service layer for better error handling.
    ///
    /// - Parameters:
    ///   - text: Array of strings to translate (typically one string for this app)
    ///   - targetLang: Target language code (e.g., "DE", "EN-US")
    ///   - sourceLang: Source language code (e.g., "EN"), or `nil` for auto-detect
    init(text: [String], targetLang: String, sourceLang: String? = nil) {
        self.text = text
        self.targetLang = targetLang
        self.sourceLang = sourceLang
    }

    /// Convenience initializer for single-text translations
    ///
    /// **Most Common Use Case**:
    /// This app primarily translates one text at a time, so this convenience
    /// initializer wraps the single string in an array automatically.
    ///
    /// - Parameters:
    ///   - text: Single string to translate
    ///   - targetLang: Target language code
    ///   - sourceLang: Source language code, or `nil` for auto-detect
    init(text: String, targetLang: String, sourceLang: String? = nil) {
        self.init(text: [text], targetLang: targetLang, sourceLang: sourceLang)
    }

    /// Convenience initializer using `Language` enums instead of raw strings
    ///
    /// **Type-Safe Alternative**:
    /// Prefer this when working with `Language` enums from the UI layer.
    /// Automatically handles the base code conversion for source languages.
    ///
    /// **Example**:
    /// ```swift
    /// let request = TranslationRequest(
    ///     text: "Hello",
    ///     target: .de,
    ///     source: .enUS  // Automatically converts to "EN" for API
    /// )
    /// ```
    ///
    /// - Parameters:
    ///   - text: String to translate
    ///   - target: Target language enum
    ///   - source: Source language enum, or `nil` for auto-detect
    init(text: String, target: Language, source: Language? = nil) {
        self.init(
            text: [text],
            targetLang: target.rawValue,  // Use full code for target (EN-US, PT-BR, etc.)
            sourceLang: source?.baseCode  // Use base code for source (EN, PT, ZH)
        )
    }
}

// MARK: - Validation

extension TranslationRequest {
    /// Validates this request against DeepL API constraints
    ///
    /// **Checked Constraints**:
    /// 1. Text array is not empty
    /// 2. No individual text exceeds 30,000 bytes
    /// 3. Array doesn't exceed 50 texts (API batch limit)
    /// 4. Target language is not empty
    ///
    /// **Not Checked** (deferred to API):
    /// - Whether language codes are valid DeepL codes
    /// - Whether source/target language combination is supported
    /// - Whether text contains valid characters
    ///
    /// - Returns: `nil` if valid, or a descriptive error message if invalid
    func validate() -> String? {
        // Check for empty text array
        guard !text.isEmpty else {
            return "Translation request must contain at least one text"
        }

        // Check batch size limit (DeepL API constraint)
        guard text.count <= 50 else {
            return "Cannot translate more than 50 texts in a single request"
        }

        // Check for empty strings in the array
        if text.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return "Translation request cannot contain empty strings"
        }

        // Check individual text size (30,000 bytes per text)
        // Note: DeepL counts BYTES not characters, so UTF-8 encoding matters
        for (index, singleText) in text.enumerated() {
            let byteCount = singleText.utf8.count
            if byteCount > 30_000 {
                return "Text at index \(index) exceeds 30,000 byte limit (\(byteCount) bytes)"
            }
        }

        // Check target language is specified
        guard !targetLang.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Target language must be specified"
        }

        return nil  // Valid request
    }

    /// Whether this request is valid for sending to the API
    var isValid: Bool {
        validate() == nil
    }
}

// MARK: - Convenience Properties

extension TranslationRequest {
    /// Total number of characters in all texts combined
    ///
    /// **Use Case**: Estimating quota usage before making the API call.
    ///
    /// **Calculation Method**:
    /// DeepL counts each character including whitespace and newlines.
    /// This matches their billing/quota calculation.
    var totalCharacterCount: Int {
        text.reduce(0) { $0 + $1.count }
    }

    /// Whether this request uses auto-detection for source language
    var usesAutoDetection: Bool {
        sourceLang == nil
    }

    /// The primary text being translated (first element)
    ///
    /// **Use Case**: For single-text translations (this app's primary use case),
    /// this provides convenient access without array subscripting.
    ///
    /// **Safety**: Returns `nil` if the text array is somehow empty (invalid state).
    var primaryText: String? {
        text.first
    }
}

// MARK: - CustomStringConvertible

extension TranslationRequest: CustomStringConvertible {
    /// Human-readable description for debugging
    ///
    /// **Privacy Note**: Only shows text length, not actual content, to avoid
    /// logging potentially sensitive user data.
    var description: String {
        let sourceDesc = sourceLang ?? "auto-detect"
        let textDesc = text.count == 1
            ? "1 text (\(text[0].count) chars)"
            : "\(text.count) texts (\(totalCharacterCount) chars total)"

        return "TranslationRequest(\(sourceDesc) → \(targetLang), \(textDesc))"
    }
}
