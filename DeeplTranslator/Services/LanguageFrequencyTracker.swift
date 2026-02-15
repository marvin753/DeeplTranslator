//
//  LanguageFrequencyTracker.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Tracks and persists frequently used language selections for quick access.

import Foundation
import Combine

/// Tracks language selection frequency using UserDefaults
///
/// **Purpose**:
/// Provides a "Recently Used" section in language pickers by tracking
/// how often each language is selected for source or target.
///
/// **Storage**:
/// - Uses UserDefaults for persistence
/// - Stores language code → usage count dictionary
/// - Separate tracking for source and target languages
///
/// **Usage**:
/// ```swift
/// // Record a language selection
/// LanguageFrequencyTracker.shared.recordSelection(.de, for: .target)
///
/// // Get frequently used languages (max 5)
/// let frequentLanguages = LanguageFrequencyTracker.shared.getFrequentLanguages(for: .target, limit: 5)
/// ```
@MainActor
final class LanguageFrequencyTracker: ObservableObject {

    // MARK: - ObservableObject Conformance

    let objectWillChange = ObservableObjectPublisher()

    // MARK: - Singleton

    static let shared = LanguageFrequencyTracker()

    // MARK: - Storage Keys

    private let sourceFrequencyKey = "DeepLTranslator.SourceLanguageFrequency"
    private let targetFrequencyKey = "DeepLTranslator.TargetLanguageFrequency"

    // MARK: - UserDefaults

    private let defaults = UserDefaults.standard

    // MARK: - Types

    enum LanguageType {
        case source
        case target
    }

    // MARK: - Private Properties

    /// In-memory cache of language frequencies
    /// Format: [languageCode: usageCount]
    private var sourceFrequencies: [String: Int] = [:]
    private var targetFrequencies: [String: Int] = [:]

    // MARK: - Initialization

    private init() {
        loadFrequencies()
    }

    // MARK: - Public Methods

    /// Records a language selection to increase its frequency
    ///
    /// - Parameters:
    ///   - language: The language that was selected
    ///   - type: Whether this is a source or target language selection
    func recordSelection(_ language: Language, for type: LanguageType) {
        let code = language.rawValue

        objectWillChange.send()

        switch type {
        case .source:
            sourceFrequencies[code, default: 0] += 1
            saveFrequencies(sourceFrequencies, for: .source)
        case .target:
            targetFrequencies[code, default: 0] += 1
            saveFrequencies(targetFrequencies, for: .target)
        }
    }

    /// Returns the most frequently used languages
    ///
    /// - Parameters:
    ///   - type: Source or target language type
    ///   - limit: Maximum number of languages to return (default 5)
    /// - Returns: Array of languages sorted by frequency (most used first)
    func getFrequentLanguages(for type: LanguageType, limit: Int = 5) -> [Language] {
        let frequencies = type == .source ? sourceFrequencies : targetFrequencies

        // Sort by frequency (highest first)
        let sortedCodes = frequencies
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { $0.key }

        // Convert codes to Language objects
        return sortedCodes.compactMap { Language(rawValue: $0) }
    }

    /// Clears all frequency data
    func clearAllFrequencies() {
        objectWillChange.send()

        sourceFrequencies.removeAll()
        targetFrequencies.removeAll()

        defaults.removeObject(forKey: sourceFrequencyKey)
        defaults.removeObject(forKey: targetFrequencyKey)
    }

    // MARK: - Private Methods

    /// Loads frequency data from UserDefaults
    private func loadFrequencies() {
        if let sourceData = defaults.dictionary(forKey: sourceFrequencyKey) as? [String: Int] {
            sourceFrequencies = sourceData
        }

        if let targetData = defaults.dictionary(forKey: targetFrequencyKey) as? [String: Int] {
            targetFrequencies = targetData
        }
    }

    /// Saves frequency data to UserDefaults
    private func saveFrequencies(_ frequencies: [String: Int], for type: LanguageType) {
        let key = type == .source ? sourceFrequencyKey : targetFrequencyKey
        defaults.set(frequencies, forKey: key)
    }
}
