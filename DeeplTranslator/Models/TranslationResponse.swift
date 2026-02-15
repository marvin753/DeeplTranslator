//
//  TranslationResponse.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Represents the response from DeepL's translation API endpoint.
///
/// **API Endpoint**: POST `{baseURL}/translate`
///
/// **Response Format**:
/// ```json
/// {
///   "translations": [
///     {
///       "detected_source_language": "EN",
///       "text": "Hallo, Welt!"
///     }
///   ]
/// }
/// ```
///
/// **Design Decisions**:
/// - Uses `Codable` for automatic JSON deserialization
/// - Custom `CodingKeys` map DeepL's snake_case to Swift camelCase
/// - Nested `Translation` struct encapsulates individual translation results
/// - Supports batch translations (array of translations) even though this app focuses on single texts
///
/// **Usage Example**:
/// ```swift
/// let jsonData = // ... from API response
/// let response = try JSONDecoder().decode(TranslationResponse.self, from: jsonData)
/// print(response.translations.first?.text ?? "No translation")
/// // "Hallo, Welt!"
/// ```
struct TranslationResponse: Codable, Equatable {

    // MARK: - Properties

    /// Array of translation results
    ///
    /// **API Behavior**:
    /// - One `Translation` object per input text from the request
    /// - Order matches the input `text` array order
    /// - Typically contains one element for this app (single-text translations)
    ///
    /// **Batch Translations**:
    /// If you send `["Hello", "Goodbye"]`, you'll receive two `Translation` objects:
    /// ```
    /// [
    ///   Translation(detectedSourceLanguage: "EN", text: "Hallo"),
    ///   Translation(detectedSourceLanguage: "EN", text: "Auf Wiedersehen")
    /// ]
    /// ```
    let translations: [Translation]

    // MARK: - Nested Types

    /// Represents a single translation result within the response.
    ///
    /// **Structure**:
    /// Each translation contains:
    /// 1. The translated text
    /// 2. The detected (or specified) source language
    ///
    /// **Detected Source Language**:
    /// - If source language was auto-detected: Contains the detected code (e.g., "EN")
    /// - If source language was explicitly specified: Still returns it for confirmation
    /// - Always uses BASE language codes (EN, PT, ZH) never regional variants
    struct Translation: Codable, Equatable {

        /// The detected or specified source language code
        ///
        /// **Format**: Base language code without regional variants
        /// - Examples: "EN" (not "EN-US"), "PT" (not "PT-BR"), "ZH" (not "ZH-HANS")
        ///
        /// **Use Cases**:
        /// 1. Display detected language to user ("Detected: English")
        /// 2. Learn user's typical source languages for smart defaults
        /// 3. Validate that auto-detection worked correctly
        /// 4. Cache source language for identical texts (performance optimization)
        let detectedSourceLanguage: String

        /// The translated text in the target language
        ///
        /// **Preserves Formatting**:
        /// - Line breaks are maintained
        /// - Leading/trailing whitespace is generally preserved
        /// - Special characters (emojis, accents, etc.) are correctly translated
        ///
        /// **Example**:
        /// Input: "Hello,\nWorld!"
        /// Output (DE): "Hallo,\nWelt!"
        let text: String

        // MARK: - Coding Keys

        /// Maps Swift property names to DeepL's snake_case JSON keys
        ///
        /// **API Contract**:
        /// - Swift: `detectedSourceLanguage` → JSON: `"detected_source_language"`
        /// - Swift: `text` → JSON: `"text"` (no change)
        private enum CodingKeys: String, CodingKey {
            case detectedSourceLanguage = "detected_source_language"
            case text
        }
    }
}

// MARK: - Convenience Properties

extension TranslationResponse {
    /// The primary (first) translation result
    ///
    /// **Use Case**: For single-text translations (this app's primary use case),
    /// this provides convenient access to the result without array subscripting.
    ///
    /// **Example**:
    /// ```swift
    /// if let result = response.primaryTranslation {
    ///     print("Translated: \(result.text)")
    ///     print("Detected source: \(result.detectedSourceLanguage)")
    /// }
    /// ```
    ///
    /// - Returns: The first translation, or `nil` if the array is empty (invalid API response)
    var primaryTranslation: Translation? {
        translations.first
    }

    /// Whether this response contains any translations
    ///
    /// **Validity Check**: A valid API response should always have at least one translation.
    /// If this is `false`, something went wrong with the API call or response parsing.
    var hasTranslations: Bool {
        !translations.isEmpty
    }

    /// Total number of translation results
    ///
    /// Should match the number of input texts in the request.
    var translationCount: Int {
        translations.count
    }
}

// MARK: - Translation Extension

extension TranslationResponse.Translation {
    /// Converts the detected source language code to a `Language` enum
    ///
    /// **Use Case**: Type-safe handling of the detected language in the UI layer.
    ///
    /// **Mapping Logic**:
    /// DeepL returns base codes ("EN", "PT", "ZH"), which we map to appropriate
    /// `Language` enum cases using the `fromBaseCode` initializer.
    ///
    /// **Example**:
    /// ```swift
    /// if let detectedLang = translation.sourceLanguageEnum {
    ///     print("Detected: \(detectedLang.displayName)")
    ///     print("Flag: \(detectedLang.flagEmoji)")
    /// }
    /// ```
    ///
    /// - Returns: A `Language` enum case, or `nil` if the code is unrecognized
    var sourceLanguageEnum: Language? {
        Language(fromBaseCode: detectedSourceLanguage)
    }

    /// Whether this translation result has non-empty translated text
    var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Character count of the translated text
    ///
    /// **Use Case**: Display statistics, validate output, compare input/output lengths.
    var characterCount: Int {
        text.count
    }
}

// MARK: - CustomStringConvertible

extension TranslationResponse: CustomStringConvertible {
    /// Human-readable description for debugging
    ///
    /// **Privacy Note**: Shows translation count and detected languages, but not
    /// actual translated text content to avoid logging potentially sensitive data.
    var description: String {
        let translationsDesc = translations.enumerated().map { index, translation in
            "  [\(index)] \(translation.detectedSourceLanguage) → \(translation.text.count) chars"
        }.joined(separator: "\n")

        return """
        TranslationResponse(
          \(translations.count) translation(s):
        \(translationsDesc)
        )
        """
    }
}

extension TranslationResponse.Translation: CustomStringConvertible {
    /// Human-readable description for a single translation
    var description: String {
        "Translation(\(detectedSourceLanguage) → \"\(text.prefix(50))...\", \(text.count) chars)"
    }
}

// MARK: - Validation

extension TranslationResponse {
    /// Validates that this response is well-formed and usable
    ///
    /// **Checked Constraints**:
    /// 1. Contains at least one translation
    /// 2. All translations have non-empty text
    /// 3. All translations have valid detected source language codes
    ///
    /// **Use Case**: Validate API response before using it in the app.
    /// Even though we trust DeepL's API, defensive programming prevents crashes
    /// from malformed responses (network errors, API changes, etc.).
    ///
    /// - Returns: `nil` if valid, or a descriptive error message if invalid
    func validate() -> String? {
        // Check for empty translations array
        guard !translations.isEmpty else {
            return "Translation response contains no translations"
        }

        // Check each translation
        for (index, translation) in translations.enumerated() {
            // Check for empty translated text
            if translation.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "Translation at index \(index) has empty text"
            }

            // Check for empty detected source language
            if translation.detectedSourceLanguage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "Translation at index \(index) has empty detected source language"
            }
        }

        return nil  // Valid response
    }

    /// Whether this response is valid for use in the app
    var isValid: Bool {
        validate() == nil
    }
}
