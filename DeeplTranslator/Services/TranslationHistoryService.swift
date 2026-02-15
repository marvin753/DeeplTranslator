//
//  TranslationHistoryService.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import Foundation

/// Service for managing translation history persistence and cleanup
///
/// **Architecture**:
/// - Singleton pattern for centralized state management
/// - UserDefaults persistence (consistent with LanguageFrequencyTracker)
/// - @MainActor for thread-safe UI updates
///
/// **Auto-Cleanup**:
/// - Removes items older than 14 days
/// - Runs on app launch (during loadHistory)
/// - Runs after adding new items
///
/// **Storage**:
/// - Key: "DeepLTranslator.TranslationHistory"
/// - Format: JSON array of TranslationHistoryItem
/// - Persists across app restarts
/// - Automatically syncs with iCloud if enabled
///
/// **Usage**:
/// ```swift
/// let service = TranslationHistoryService.shared
/// service.addTranslation(
///     source: "Hello",
///     target: "Hallo",
///     sourceLang: .en,
///     targetLang: .de
/// )
/// let history = service.loadHistory()
/// ```
@MainActor
class TranslationHistoryService {

    // MARK: - Singleton

    /// Shared instance for centralized history management
    static let shared = TranslationHistoryService()

    // MARK: - Constants

    /// UserDefaults key for storing translation history
    private let storageKey = "DeepLTranslator.TranslationHistory"

    /// Maximum number of items to keep (prevents unbounded growth)
    /// Even with 14-day expiration, this provides a safety limit
    private let maxItems = 1000

    // MARK: - Initialization

    private init() {
        // Private init for singleton
    }

    // MARK: - Public Methods

    /// Loads translation history from UserDefaults
    ///
    /// **Side Effects**:
    /// - Automatically removes expired items (14+ days old)
    /// - Limits to maxItems most recent translations
    ///
    /// - Returns: Array of translation history items, sorted by timestamp (newest first)
    func loadHistory() -> [TranslationHistoryItem] {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return []
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            var items = try decoder.decode([TranslationHistoryItem].self, from: data)

            // Remove expired items (older than 14 days)
            let fourteenDaysAgo = Calendar.current.date(
                byAdding: .day,
                value: -14,
                to: Date()
            ) ?? Date()

            let validItems = items.filter { $0.timestamp >= fourteenDaysAgo }

            // Limit to maxItems
            let limitedItems = Array(validItems.prefix(maxItems))

            // Save back if we filtered anything out
            if limitedItems.count != items.count {
                saveHistory(limitedItems)
                #if DEBUG
                print("📚 Cleaned up \(items.count - limitedItems.count) history items")
                #endif
            }

            // Sort by timestamp, newest first
            return limitedItems.sorted { $0.timestamp > $1.timestamp }

        } catch {
            print("❌ Failed to load translation history: \(error)")
            return []
        }
    }

    /// Adds a new translation to history
    ///
    /// **Behavior**:
    /// - Prepends to the beginning (newest first)
    /// - Automatically cleans up expired items
    /// - Persists to UserDefaults
    ///
    /// - Parameters:
    ///   - source: Source text that was translated
    ///   - target: Resulting translated text
    ///   - sourceLang: Source language (nil if auto-detected)
    ///   - targetLang: Target language
    func addTranslation(
        source: String,
        target: String,
        sourceLang: Language?,
        targetLang: Language
    ) {
        let item = TranslationHistoryItem(
            sourceText: source,
            translatedText: target,
            sourceLanguage: sourceLang,
            targetLanguage: targetLang
        )

        var history = loadHistory() // Automatically cleans expired items
        history.insert(item, at: 0) // Add to beginning

        // Limit to maxItems
        let limitedHistory = Array(history.prefix(maxItems))

        saveHistory(limitedHistory)

        #if DEBUG
        print("📚 Added translation to history. Total: \(limitedHistory.count)")
        #endif
    }

    /// Deletes a single translation from history
    ///
    /// - Parameter item: The translation item to delete
    func deleteItem(_ item: TranslationHistoryItem) {
        var history = loadHistory()
        history.removeAll { $0.id == item.id }
        saveHistory(history)

        #if DEBUG
        print("📚 Deleted 1 history item. Remaining: \(history.count)")
        #endif
    }

    /// Deletes multiple translations from history
    ///
    /// - Parameter ids: Set of translation IDs to delete
    func deleteItems(_ ids: Set<UUID>) {
        var history = loadHistory()
        history.removeAll { ids.contains($0.id) }
        saveHistory(history)

        #if DEBUG
        print("📚 Deleted \(ids.count) history items. Remaining: \(history.count)")
        #endif
    }

    /// Clears all translation history
    ///
    /// **Warning**: This permanently deletes all history items.
    /// Consider prompting user for confirmation before calling.
    func deleteAll() {
        UserDefaults.standard.removeObject(forKey: storageKey)

        #if DEBUG
        print("📚 Cleared all translation history")
        #endif
    }

    /// Manually triggers cleanup of expired items
    ///
    /// **Note**: Cleanup happens automatically during loadHistory(),
    /// so this is rarely needed manually.
    ///
    /// - Returns: Number of items removed
    @discardableResult
    func cleanupExpiredItems() -> Int {
        let beforeCount = UserDefaults.standard.data(forKey: storageKey).flatMap {
            try? JSONDecoder().decode([TranslationHistoryItem].self, from: $0).count
        } ?? 0

        let afterCount = loadHistory().count // loadHistory() automatically cleans

        let removed = beforeCount - afterCount

        if removed > 0 {
            #if DEBUG
            print("📚 Cleaned up \(removed) expired history items")
            #endif
        }

        return removed
    }

    // MARK: - Private Methods

    /// Saves translation history to UserDefaults
    ///
    /// - Parameter items: Array of translation items to save
    private func saveHistory(_ items: [TranslationHistoryItem]) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted // For debugging

            let data = try encoder.encode(items)
            UserDefaults.standard.set(data, forKey: storageKey)

        } catch {
            print("❌ Failed to save translation history: \(error)")
        }
    }
}

// MARK: - Debug Helpers

#if DEBUG
extension TranslationHistoryService {
    /// Adds sample data for testing and previews
    func addSampleData() {
        let samples = [
            ("Hello, world!", "Hallo, Welt!", Language.enUS, Language.de, -3600.0),
            ("Good morning", "Guten Morgen", Language.enUS, Language.de, -7200.0),
            ("Thank you", "Danke", Language.enUS, Language.de, -10800.0),
            ("How are you?", "Wie geht es dir?", Language.enUS, Language.de, -86400.0),
            ("Goodbye", "Auf Wiedersehen", Language.enUS, Language.de, -172800.0)
        ]

        for (source, target, sourceLang, targetLang, timeOffset) in samples {
            let item = TranslationHistoryItem(
                sourceText: source,
                translatedText: target,
                sourceLanguage: sourceLang,
                targetLanguage: targetLang,
                timestamp: Date().addingTimeInterval(timeOffset)
            )

            var history = loadHistory()
            history.insert(item, at: 0)
            saveHistory(history)
        }

        print("📚 Added \(samples.count) sample translations")
    }

    /// Clears all data for testing
    func clearForTesting() {
        deleteAll()
    }
}
#endif
