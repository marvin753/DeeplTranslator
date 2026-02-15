//
//  LanguageSelector.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Language picker dropdown with recently used languages and auto-detect support.

import SwiftUI

/// Language picker dropdown with auto-detect option
///
/// **Key Features**:
/// - Picker with Menu style for native macOS dropdown
/// - Language name for easy visual identification
/// - Optional "Auto-detect" option for source language
/// - Recently used languages shown at top for quick access
/// - Glass morphism styling matching design system
/// - Compact view showing current selection
/// - Sorted alphabetically by default
///
/// **Design Decisions**:
/// - Uses Picker rather than custom dropdown for native feel
/// - Menu style provides proper macOS dropdown behavior
/// - Auto-detect only available for source language (not target)
/// - Binding can be nil for auto-detect case
/// - Search feature removed due to macOS Sequoia incompatibility with Menu-style pickers
///
/// **Modes**:
/// - **Source**: Allows nil selection (auto-detect)
/// - **Target**: Requires non-nil selection (must specify target)
///
/// **Accessibility**:
/// - VoiceOver reads language names properly
/// - Keyboard navigation supported
/// - Recently used languages provide quick access
///
/// **Usage**:
/// ```swift
/// // Source language (with auto-detect)
/// LanguageSelector(
///     selection: $appState.sourceLanguage,
///     languages: Language.sourceLanguages.sorted(),
///     includeAutoDetect: true,
///     label: "Source"
/// )
///
/// // Target language (no auto-detect)
/// LanguageSelector(
///     selection: Binding(
///         get: { appState.targetLanguage },
///         set: { appState.targetLanguage = $0 ?? .de }
///     ),
///     languages: Language.targetLanguages.sorted(),
///     includeAutoDetect: false,
///     label: "Target"
/// )
/// ```
struct LanguageSelector: View {

    // MARK: - Properties

    /// Selected language (nil = auto-detect for source language)
    @Binding var selection: Language?

    /// List of available languages to choose from
    /// Should be pre-filtered (source vs target languages)
    let languages: [Language]

    /// Whether to show "Auto-detect" option
    /// Only true for source language selector
    var includeAutoDetect: Bool = false

    /// Label for the picker
    /// Examples: "Source", "Target"
    var label: String = "Language"

    // MARK: - Private State

    /// Frequency tracker for recently used languages
    @ObservedObject private var frequencyTracker = LanguageFrequencyTracker.shared

    /// Frequently used languages for quick access
    private var frequentLanguages: [Language] {
        let type: LanguageFrequencyTracker.LanguageType = includeAutoDetect ? .source : .target
        return frequencyTracker.getFrequentLanguages(for: type, limit: 5)
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            // Label
            Text(label)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.textSecondary)

            // Picker
            languagePicker
        }
    }

    // MARK: - Language Picker

    /// Main picker component with language list
    ///
    /// **Structure**:
    /// - Uses Menu style for dropdown appearance
    /// - Shows frequently used languages at top
    /// - Auto-detect option at top when enabled
    ///
    /// **Note**: Removed .searchable() modifier due to macOS Sequoia crash
    /// when combined with .pickerStyle(.menu). The search feature conflicted
    /// with the Menu-style picker causing SIGTRAP exit code 133.
    private var languagePicker: some View {
        Picker(label, selection: Binding(
            get: { selection },
            set: { newValue in
                selection = newValue
                // Record selection for frequency tracking
                if let language = newValue {
                    let type: LanguageFrequencyTracker.LanguageType = includeAutoDetect ? .source : .target
                    frequencyTracker.recordSelection(language, for: type)
                }
            }
        )) {
            // Auto-detect option (if enabled)
            if includeAutoDetect {
                autoDetectOption
                    .tag(nil as Language?)

                Divider()
            }

            // Frequently used languages section
            if !frequentLanguages.isEmpty {
                Text("Recently Used")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
                    .disabled(true)

                ForEach(frequentLanguages) { language in
                    HStack {
                        languageOption(for: language)
                        Spacer()
                        Image(systemName: "clock")
                            .font(DesignSystem.Typography.caption2)
                            .foregroundColor(DesignSystem.Colors.textTertiary)
                    }
                    .tag(language as Language?)
                }

                Divider()

                Text("All Languages")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
                    .disabled(true)
            }

            // Language options (showing all languages since search is removed)
            ForEach(languages) { language in
                languageOption(for: language)
                    .tag(language as Language?)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden() // Hide duplicate label (we show our own above)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Picker Options

    /// Auto-detect option view
    ///
    /// **Display**: "Detect automatically" with magic wand icon
    /// **Availability**: Only for source language
    private var autoDetectOption: some View {
        HStack(spacing: DesignSystem.Spacing.xs) {
            Image(systemName: "wand.and.stars")
                .foregroundColor(DesignSystem.Colors.accent)

            Text("Detect automatically")
                .font(DesignSystem.Typography.body)
        }
    }

    /// Language option view with name only
    ///
    /// **Display**: "German"
    /// **Layout**: Display name only (flag emoji removed for cleaner UI)
    ///
    /// - Parameter language: The language to display
    /// - Returns: View for picker option
    private func languageOption(for language: Language) -> some View {
        Text(language.displayName)
            .font(DesignSystem.Typography.body)
    }

    // MARK: - Current Selection Display

    /// Display label showing current selection
    ///
    /// **Behavior**:
    /// - Shows "Auto-detect" when nil and auto-detect enabled
    /// - Shows language name when language selected
    /// - Matches picker option styling
    ///
    /// Note: This is automatically handled by SwiftUI's Picker label
    private var currentSelectionLabel: some View {
        Group {
            if let selected = selection {
                Text(selected.displayName)
            } else if includeAutoDetect {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Image(systemName: "wand.and.stars")
                        .foregroundColor(DesignSystem.Colors.accent)
                    Text("Auto-detect")
                }
            } else {
                Text("Select language")
            }
        }
        .font(DesignSystem.Typography.body)
    }
}

// MARK: - SwiftUI Previews

#Preview("Source Language (Auto-detect)") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        LanguageSelector(
            selection: .constant(nil),
            languages: Language.sourceLanguages.sorted(),
            includeAutoDetect: true,
            label: "Source Language"
        )

        LanguageSelector(
            selection: .constant(.enUS),
            languages: Language.sourceLanguages.sorted(),
            includeAutoDetect: true,
            label: "Source Language"
        )
    }
    .frame(width: 300)
    .padding()
}

#Preview("Target Language") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        LanguageSelector(
            selection: .constant(.de),
            languages: Language.targetLanguages.sorted(),
            includeAutoDetect: false,
            label: "Target Language"
        )

        LanguageSelector(
            selection: .constant(.fr),
            languages: Language.targetLanguages.sorted(),
            includeAutoDetect: false,
            label: "Target Language"
        )
    }
    .frame(width: 300)
    .padding()
}

#Preview("All Variations") {
    VStack(spacing: DesignSystem.Spacing.xl) {
        // Source with auto-detect (nil selection)
        LanguageSelector(
            selection: .constant(nil),
            languages: Language.sourceLanguages.sorted(),
            includeAutoDetect: true,
            label: "Source"
        )

        // Source with specific language
        LanguageSelector(
            selection: .constant(.enUS),
            languages: Language.sourceLanguages.sorted(),
            includeAutoDetect: true,
            label: "Source"
        )

        // Target (always requires selection)
        LanguageSelector(
            selection: .constant(.de),
            languages: Language.targetLanguages.sorted(),
            includeAutoDetect: false,
            label: "Target"
        )

        // Different target language
        LanguageSelector(
            selection: .constant(.ja),
            languages: Language.targetLanguages.sorted(),
            includeAutoDetect: false,
            label: "Target"
        )
    }
    .frame(width: 350)
    .padding()
    .background(DesignSystem.Colors.background)
}

#Preview("Compact Size") {
    HStack(spacing: DesignSystem.Spacing.md) {
        LanguageSelector(
            selection: .constant(nil),
            languages: Language.sourceLanguages.sorted(),
            includeAutoDetect: true,
            label: "From"
        )
        .frame(maxWidth: .infinity)

        Button {
            // Swap action
        } label: {
            Image(systemName: "arrow.left.arrow.right")
        }

        LanguageSelector(
            selection: .constant(.de),
            languages: Language.targetLanguages.sorted(),
            includeAutoDetect: false,
            label: "To"
        )
        .frame(maxWidth: .infinity)
    }
    .frame(width: 500)
    .padding()
    .glassBackground()
}
