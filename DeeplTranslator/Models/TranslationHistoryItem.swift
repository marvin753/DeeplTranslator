//
//  TranslationHistoryItem.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import Foundation

/// Represents a single translation in the user's history
///
/// **Data Model**:
/// - Stores source and target text with language information
/// - Tracks timestamp for automatic cleanup (14-day expiration)
/// - Codable for UserDefaults persistence
///
/// **Auto-Cleanup**:
/// - Items older than 14 days are automatically removed
/// - Cleanup happens on app launch and after adding new items
///
/// **Usage**:
/// ```swift
/// let item = TranslationHistoryItem(
///     sourceText: "Hello",
///     translatedText: "Hallo",
///     sourceLanguage: .en,
///     targetLanguage: .de
/// )
/// ```
struct TranslationHistoryItem: Identifiable, Codable, Equatable, Hashable {

    // MARK: - Properties

    /// Unique identifier for the translation
    let id: UUID

    /// Original text that was translated
    let sourceText: String

    /// Resulting translated text
    let translatedText: String

    /// Source language (nil if auto-detected)
    /// When nil, the detected language is shown separately in UI
    let sourceLanguage: Language?

    /// Target language for the translation
    let targetLanguage: Language

    /// When the translation was performed
    let timestamp: Date

    // MARK: - Initialization

    /// Creates a new translation history item
    ///
    /// - Parameters:
    ///   - id: Unique identifier (defaults to new UUID)
    ///   - sourceText: Original text
    ///   - translatedText: Translated text
    ///   - sourceLanguage: Source language (nil for auto-detect)
    ///   - targetLanguage: Target language
    ///   - timestamp: Translation time (defaults to now)
    init(
        id: UUID = UUID(),
        sourceText: String,
        translatedText: String,
        sourceLanguage: Language?,
        targetLanguage: Language,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.timestamp = timestamp
    }

    // MARK: - Computed Properties

    /// Whether this item has expired (older than 14 days)
    ///
    /// **Auto-Cleanup Logic**:
    /// - Items are kept for exactly 14 days
    /// - Checked on app launch and after new translations
    /// - Expired items are automatically removed
    var isExpired: Bool {
        let fourteenDaysAgo = Calendar.current.date(
            byAdding: .day,
            value: -14,
            to: Date()
        ) ?? Date()

        return timestamp < fourteenDaysAgo
    }

    /// Human-readable relative timestamp
    ///
    /// **Examples**:
    /// - "2 hours ago"
    /// - "Yesterday"
    /// - "Last week"
    var formattedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }

    /// Absolute formatted date for detailed display
    ///
    /// **Format**: "Dec 4, 2024 at 2:30 PM"
    var absoluteFormattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }

    /// Short preview of source text (truncated to 50 characters)
    var sourcePreview: String {
        if sourceText.count <= 50 {
            return sourceText
        }
        return String(sourceText.prefix(47)) + "..."
    }

    /// Short preview of translated text (truncated to 50 characters)
    var translatedPreview: String {
        if translatedText.count <= 50 {
            return translatedText
        }
        return String(translatedText.prefix(47)) + "..."
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    // MARK: - Equatable

    static func == (lhs: TranslationHistoryItem, rhs: TranslationHistoryItem) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Preview Helpers

#if DEBUG
extension TranslationHistoryItem {
    /// Creates a sample translation history item for previews
    static var sample: TranslationHistoryItem {
        TranslationHistoryItem(
            sourceText: "Hello, world! This is a sample translation.",
            translatedText: "Hallo, Welt! Dies ist eine Beispielübersetzung.",
            sourceLanguage: .enUS,
            targetLanguage: .de,
            timestamp: Date().addingTimeInterval(-3600) // 1 hour ago
        )
    }

    /// Creates multiple sample items for list previews
    static var samples: [TranslationHistoryItem] {
        [
            TranslationHistoryItem(
                sourceText: "Hello, world!",
                translatedText: "Hallo, Welt!",
                sourceLanguage: .enUS,
                targetLanguage: .de,
                timestamp: Date().addingTimeInterval(-3600)
            ),
            TranslationHistoryItem(
                sourceText: "Good morning",
                translatedText: "Guten Morgen",
                sourceLanguage: .enUS,
                targetLanguage: .de,
                timestamp: Date().addingTimeInterval(-7200)
            ),
            TranslationHistoryItem(
                sourceText: "Thank you very much for your help today.",
                translatedText: "Vielen Dank für Ihre Hilfe heute.",
                sourceLanguage: .enUS,
                targetLanguage: .de,
                timestamp: Date().addingTimeInterval(-86400)
            ),
            TranslationHistoryItem(
                sourceText: "Where is the nearest train station?",
                translatedText: "Wo ist der nächste Bahnhof?",
                sourceLanguage: nil, // Auto-detected
                targetLanguage: .de,
                timestamp: Date().addingTimeInterval(-172800)
            )
        ]
    }
}
#endif
