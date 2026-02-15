//
//  Language.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Represents all supported DeepL translation languages.
///
/// This enum encapsulates the 36 target languages supported by DeepL's API as of January 2025.
/// Each case uses the exact language code that DeepL expects in API requests.
///
/// **Design Decisions**:
/// - Uses `String` raw values matching DeepL's API codes for direct serialization
/// - Conforms to `CaseIterable` for easy iteration over all languages
/// - Conforms to `Identifiable` for SwiftUI List/Picker compatibility
/// - Separates source and target languages since DeepL has different constraints for each
///
/// **Usage Example**:
/// ```swift
/// let german = Language.de
/// print(german.displayName) // "German"
/// print(german.flagEmoji)    // "🇩🇪"
/// ```
enum Language: String, CaseIterable, Identifiable, Codable {
    // MARK: - Cases (Alphabetically Ordered)

    case ar = "AR"              // Arabic
    case bg = "BG"              // Bulgarian
    case cs = "CS"              // Czech
    case da = "DA"              // Danish
    case de = "DE"              // German
    case el = "EL"              // Greek
    case enGB = "EN-GB"         // English (British)
    case enUS = "EN-US"         // English (American)
    case es = "ES"              // Spanish
    case es419 = "ES-419"       // Spanish (Latin America)
    case et = "ET"              // Estonian
    case fi = "FI"              // Finnish
    case fr = "FR"              // French
    case hu = "HU"              // Hungarian
    case id = "ID"              // Indonesian
    case it = "IT"              // Italian
    case ja = "JA"              // Japanese
    case ko = "KO"              // Korean
    case lt = "LT"              // Lithuanian
    case lv = "LV"              // Latvian
    case nb = "NB"              // Norwegian (Bokmål)
    case nl = "NL"              // Dutch
    case pl = "PL"              // Polish
    case ptBR = "PT-BR"         // Portuguese (Brazilian)
    case ptPT = "PT-PT"         // Portuguese (European)
    case ro = "RO"              // Romanian
    case ru = "RU"              // Russian
    case sk = "SK"              // Slovak
    case sl = "SL"              // Slovenian
    case sv = "SV"              // Swedish
    case tr = "TR"              // Turkish
    case uk = "UK"              // Ukrainian
    case zh = "ZH"              // Chinese (Simplified)
    case zhHans = "ZH-HANS"     // Chinese (Simplified, explicit)
    case zhHant = "ZH-HANT"     // Chinese (Traditional)

    // MARK: - Identifiable Conformance

    /// Unique identifier for SwiftUI views (Picker, List, ForEach, etc.)
    /// Uses the raw API code as the stable identifier
    var id: String { rawValue }

    // MARK: - Display Properties

    /// Human-readable name for the language in English
    ///
    /// This is used in the UI for language selection pickers and labels.
    /// Names are in English to maintain consistency across the app interface.
    var displayName: String {
        switch self {
        case .ar: return "Arabic"
        case .bg: return "Bulgarian"
        case .cs: return "Czech"
        case .da: return "Danish"
        case .de: return "German"
        case .el: return "Greek"
        case .enGB: return "English (British)"
        case .enUS: return "English (American)"
        case .es: return "Spanish"
        case .es419: return "Spanish (Latin America)"
        case .et: return "Estonian"
        case .fi: return "Finnish"
        case .fr: return "French"
        case .hu: return "Hungarian"
        case .id: return "Indonesian"
        case .it: return "Italian"
        case .ja: return "Japanese"
        case .ko: return "Korean"
        case .lt: return "Lithuanian"
        case .lv: return "Latvian"
        case .nb: return "Norwegian (Bokmål)"
        case .nl: return "Dutch"
        case .pl: return "Polish"
        case .ptBR: return "Portuguese (Brazilian)"
        case .ptPT: return "Portuguese (European)"
        case .ro: return "Romanian"
        case .ru: return "Russian"
        case .sk: return "Slovak"
        case .sl: return "Slovenian"
        case .sv: return "Swedish"
        case .tr: return "Turkish"
        case .uk: return "Ukrainian"
        case .zh: return "Chinese (Simplified)"
        case .zhHans: return "Chinese (Simplified)"
        case .zhHant: return "Chinese (Traditional)"
        }
    }

    /// Unicode flag emoji for visual language identification
    ///
    /// **Implementation Note**: Some languages share flags (e.g., variants of English/Spanish/Chinese).
    /// We use the most representative flag for each variant.
    var flagEmoji: String {
        switch self {
        case .ar: return "🇸🇦"     // Saudi Arabia (most widely spoken Arabic)
        case .bg: return "🇧🇬"
        case .cs: return "🇨🇿"
        case .da: return "🇩🇰"
        case .de: return "🇩🇪"
        case .el: return "🇬🇷"
        case .enGB: return "🇬🇧"
        case .enUS: return "🇺🇸"
        case .es: return "🇪🇸"
        case .es419: return "🇲🇽"  // Mexico (largest Spanish-speaking population in LatAm)
        case .et: return "🇪🇪"
        case .fi: return "🇫🇮"
        case .fr: return "🇫🇷"
        case .hu: return "🇭🇺"
        case .id: return "🇮🇩"
        case .it: return "🇮🇹"
        case .ja: return "🇯🇵"
        case .ko: return "🇰🇷"
        case .lt: return "🇱🇹"
        case .lv: return "🇱🇻"
        case .nb: return "🇳🇴"
        case .nl: return "🇳🇱"
        case .pl: return "🇵🇱"
        case .ptBR: return "🇧🇷"
        case .ptPT: return "🇵🇹"
        case .ro: return "🇷🇴"
        case .ru: return "🇷🇺"
        case .sk: return "🇸🇰"
        case .sl: return "🇸🇮"
        case .sv: return "🇸🇪"
        case .tr: return "🇹🇷"
        case .uk: return "🇺🇦"
        case .zh: return "🇨🇳"
        case .zhHans: return "🇨🇳"
        case .zhHant: return "🇹🇼"  // Taiwan uses Traditional Chinese
        }
    }

    // MARK: - Static Language Collections

    /// Languages available as **source** languages for translation
    ///
    /// **DeepL API Constraint**: When specifying a source language explicitly,
    /// you cannot use regional variants like EN-GB or EN-US. You must use the
    /// base language code (e.g., "EN" instead of "EN-US").
    ///
    /// This array excludes regional variants and includes only base language codes
    /// plus an auto-detect option (represented as `nil` in practice).
    static let sourceLanguages: [Language] = [
        .ar, .bg, .cs, .da, .de, .el,
        // Only one English variant for source (API uses "EN")
        .enUS,  // Represents generic "EN" for source
        .es, .et, .fi, .fr, .hu, .id, .it,
        .ja, .ko, .lt, .lv, .nb, .nl, .pl,
        // Only one Portuguese variant for source (API uses "PT")
        .ptPT,  // Represents generic "PT" for source
        .ro, .ru, .sk, .sl, .sv, .tr, .uk,
        // Only one Chinese variant for source (API uses "ZH")
        .zh     // Represents generic "ZH" for source
    ]

    /// Languages available as **target** languages for translation
    ///
    /// **DeepL API Behavior**: For target languages, you MUST specify regional
    /// variants where they exist (EN-GB vs EN-US, PT-BR vs PT-PT, etc.).
    ///
    /// This includes all 36 supported target languages with their regional variants.
    static let targetLanguages: [Language] = allCases

    // MARK: - Helper Methods

    /// Returns the base language code without regional variant
    ///
    /// This is useful when you need to compare languages ignoring regional differences,
    /// or when passing source language codes to the DeepL API.
    ///
    /// **Examples**:
    /// - `EN-GB` → `EN`
    /// - `PT-BR` → `PT`
    /// - `ZH-HANS` → `ZH`
    /// - `DE` → `DE` (no change if already base)
    var baseCode: String {
        switch self {
        case .enGB, .enUS:
            return "EN"
        case .es419:
            return "ES"
        case .ptBR, .ptPT:
            return "PT"
        case .zhHans, .zhHant:
            return "ZH"
        default:
            return rawValue
        }
    }

    /// Indicates whether this language is a regional variant
    ///
    /// Used to filter languages for source language selection where
    /// only base codes are allowed by the DeepL API.
    var isRegionalVariant: Bool {
        switch self {
        case .enGB, .enUS, .es419, .ptBR, .ptPT, .zhHans, .zhHant:
            return true
        default:
            return false
        }
    }
}

// MARK: - Comparable Conformance

/// Enable sorting languages alphabetically by display name
extension Language: Comparable {
    static func < (lhs: Language, rhs: Language) -> Bool {
        lhs.displayName < rhs.displayName
    }
}

// MARK: - Convenience Initializers

extension Language {
    /// Attempts to create a Language from a base language code
    ///
    /// This is useful when parsing API responses where DeepL returns
    /// base codes like "EN" instead of regional variants.
    ///
    /// - Parameter baseCode: A two-letter language code (e.g., "EN", "DE", "ZH")
    /// - Returns: A matching Language case, preferring base variants
    init?(fromBaseCode baseCode: String) {
        let uppercased = baseCode.uppercased()

        // Try direct match first
        if let language = Language(rawValue: uppercased) {
            self = language
            return
        }

        // Try to find a case with matching base code
        if let language = Language.allCases.first(where: { $0.baseCode == uppercased }) {
            self = language
            return
        }

        return nil
    }
}
