//
//  TranslatorContentView.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import SwiftUI

/// Main translator interface with language selection, text input, and translation output
///
/// **Layout Architecture**:
/// ```
/// ┌─────────────────────────────────────────────┐
/// │ [Source Lang ▼] ─── ⇄ ─── [Target Lang ▼]  │  Top Toolbar
/// ├─────────────────────┬───────────────────────┤
/// │                     │                       │
/// │   Source Text       │   Translated Text     │  Split View
/// │   Editor            │   (Read-only)         │  (Resizable)
/// │                     │                       │
/// ├─────────────────────┴───────────────────────┤
/// │ [Real-time ☐] [Translate] ──── Usage Bar   │  Bottom Bar
/// └─────────────────────────────────────────────┘
/// ```
///
/// **Key Features**:
/// - HSplitView for resizable source/target text areas
/// - Language selection with auto-detect support for source
/// - Swap languages button for bidirectional translation
/// - Real-time translation toggle with debounced updates
/// - Visual usage tracking with warning indicators
/// - Keyboard shortcuts for common actions
///
/// **State Management**:
/// - Uses AppState @EnvironmentObject for centralized state
/// - ObservableObject pattern for reactive UI updates
/// - All state modifications on MainActor
struct TranslatorContentView: View {

    // MARK: - Environment & State

    /// Central application state containing all translation logic
    /// Injected via @EnvironmentObject from the parent scene
    @EnvironmentObject var appState: AppState

    /// Usage tracking service for monitoring API quota
    /// Uses shared singleton to sync across the app
    @ObservedObject var usageTracker = UsageTracker.shared

    /// Split view proportion (0.5 = 50/50 split)
    /// @State persists the user's chosen split ratio across view updates
    @State private var splitPosition: CGFloat = 0.5

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            // Top toolbar with language selectors
            topToolbar
                .padding(DesignSystem.Spacing.sm)

            Divider()

            // Main content area with resizable split view
            splitContentView
                .padding(DesignSystem.Spacing.md)

            Divider()

            // Bottom control bar with translate button and usage
            bottomToolbar
                .padding(DesignSystem.Spacing.sm)
        }
        .navigationTitle("Translator")
        .frame(
            minWidth: DesignSystem.Layout.minWindowWidth - 250,
            minHeight: DesignSystem.Layout.minWindowHeight
        )
    }

    // MARK: - Top Toolbar

    /// Top toolbar containing language selectors and swap button
    ///
    /// Layout: [Source Lang ▼] ─── ⇄ ─── [Target Lang ▼]
    ///
    /// **Design Decisions**:
    /// - Glass background for modern macOS aesthetic
    /// - Swap button centered between selectors
    /// - Auto-detect option only available for source language
    /// - Visual feedback on hover for interactive elements
    private var topToolbar: some View {
        HStack(spacing: DesignSystem.Spacing.md) {
            // Source language selector (with auto-detect)
            LanguageSelector(
                selection: $appState.sourceLanguage,
                languages: Language.sourceLanguages.sorted(),
                includeAutoDetect: true,
                label: "Source"
            )
            .frame(maxWidth: .infinity)

            // Swap languages button
            Button {
                appState.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.title2)
                    .foregroundColor(DesignSystem.Colors.accent)
            }
            .buttonStyle(.plain)
            .help("Swap source and target languages (⌘⇄)")
            .disabled(appState.detectedLanguage == nil && appState.sourceLanguage == nil)

            // Target language selector (no auto-detect)
            LanguageSelector(
                selection: Binding(
                    get: { appState.targetLanguage },
                    set: {
                        if let newLanguage = $0 {
                            appState.setTargetLanguage(newLanguage) // Persist user's choice
                        }
                    }
                ),
                languages: Language.targetLanguages.sorted(),
                includeAutoDetect: false,
                label: "Target"
            )
            .frame(maxWidth: .infinity)
        }
        .padding(DesignSystem.Spacing.sm)
        .glassBackground(cornerRadius: DesignSystem.CornerRadius.lg)
    }

    // MARK: - Split Content View

    /// Main content area with resizable source and target text areas
    ///
    /// **HSplitView Behavior**:
    /// - Starts at 50/50 split (configurable via splitPosition)
    /// - User can drag divider to resize (minimum 30% each side)
    /// - Split position persists across view updates via @State
    ///
    /// **Accessibility**:
    /// - Both panes are keyboard navigable
    /// - Screen reader friendly with semantic labels
    private var splitContentView: some View {
        HSplitView {
            // Left pane: Source text editor
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text("Source Text")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)

                SourceTextEditor(
                    text: Binding(
                        get: { appState.sourceText },
                        set: { newValue in
                            appState.lastEditedSide = .source
                            appState.sourceText = newValue
                        }
                    ),
                    placeholder: "Enter text to translate..."
                )
            }
            .frame(minWidth: 200)
            .padding(.trailing, DesignSystem.Spacing.xs)

            // Right pane: Translated text display
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                HStack {
                    Text("Translation")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.textSecondary)

                    // Show detected language badge if auto-detect was used
                    if let detected = appState.detectedLanguage {
                        Text("Detected: \(detected.displayName)")
                            .font(DesignSystem.Typography.caption2)
                            .foregroundColor(DesignSystem.Colors.accent)
                            .padding(.horizontal, DesignSystem.Spacing.xs)
                            .padding(.vertical, DesignSystem.Spacing.xxxs)
                            .background(
                                Capsule()
                                    .fill(DesignSystem.Colors.accent.opacity(0.1))
                            )
                    }

                    Spacer()
                }

                TargetTextEditor(
                    text: Binding(
                        get: { appState.targetText },
                        set: { newValue in
                            appState.lastEditedSide = .target
                            appState.targetText = newValue
                        }
                    ),
                    placeholder: "Translation will appear here...",
                    isLoading: appState.isTranslating
                )
            }
            .frame(minWidth: 200)
            .padding(.leading, DesignSystem.Spacing.xs)
        }
    }

    // MARK: - Bottom Toolbar

    /// Bottom control bar with translate button and usage indicator
    ///
    /// Layout: [Real-time ☐] [Translate] ───── [Usage Bar]
    ///
    /// **Features**:
    /// - Real-time translation toggle
    /// - Primary translate button with loading state
    /// - Visual usage bar with warning colors
    /// - Character count display
    private var bottomToolbar: some View {
        HStack(spacing: DesignSystem.Spacing.md) {
            // Left side: Controls
            HStack(spacing: DesignSystem.Spacing.md) {
                // Show translate button only when real-time is disabled
                // Real-time mode is now controlled exclusively through Settings > Preferences
                if !appState.realTimeTranslationEnabled {
                    TranslateButton(
                        isLoading: appState.isTranslating,
                        isDisabled: !appState.canTranslate || appState.sourceText.isEmpty,
                        action: {
                            Task {
                                await appState.translate()
                            }
                        }
                    )
                }
            }

            Spacer()

            // Right side: Usage indicator
            if let activeKey = appState.activeAPIKey {
                usageIndicator(for: activeKey)
            }
        }
        .padding(DesignSystem.Spacing.sm)
        .glassBackground(cornerRadius: DesignSystem.CornerRadius.lg)
    }

    // MARK: - Usage Indicator

    /// Visual usage bar showing character quota consumption
    ///
    /// **Color Coding**:
    /// - Green: < 80% usage (normal)
    /// - Orange: 80-95% usage (warning)
    /// - Red: > 95% usage (critical)
    ///
    /// **Display**:
    /// - Progress bar with percentage fill
    /// - Text showing "used / limit" characters
    /// - Warning icon when approaching limit
    ///
    /// - Parameter key: The active API key to show usage for
    /// - Returns: View displaying usage stats
    @ViewBuilder
    private func usageIndicator(for key: APIKey) -> some View {
        if let usage = usageTracker.getUsage(for: key.id) {
            let percentage = usageTracker.usagePercentage(for: key.id)
            let warningLevel = usageTracker.warningLevel(for: key.id)

            HStack(spacing: DesignSystem.Spacing.xs) {
                // Warning icon for critical/warning levels
                if warningLevel != .normal {
                    Image(systemName: warningLevel.iconName)
                        .foregroundColor(
                            warningLevel == .critical ? DesignSystem.Colors.error : DesignSystem.Colors.warning
                        )
                        .help(warningLevel.description)
                }

                VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xxxs) {
                    // Text: "X / Y characters"
                    Text("\(usage.characterCount.formatted()) / \(usage.characterLimit.formatted())")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.textSecondary)

                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            // Background track - visible in both light and dark modes
                            Capsule()
                                .fill(DesignSystem.Colors.progressTrackBackground)
                                .overlay(Capsule().stroke(DesignSystem.Colors.progressTrackBorder, lineWidth: 0.5))
                                .frame(height: 4)

                            // Progress fill with color-coded warning
                            Capsule()
                                .fill(DesignSystem.Colors.usageColor(for: percentage))
                                .frame(
                                    width: geometry.size.width * min(percentage, 1.0),
                                    height: 4
                                )
                        }
                    }
                    .frame(width: 120, height: 4)
                }
            }
        } else {
            // Loading state while fetching usage
            ProgressView()
                .controlSize(.small)
                .help("Loading usage data...")
        }
    }
}

// MARK: - SwiftUI Previews

#Preview("Translator Content - Empty State") {
    TranslatorContentView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            return state
        }())
        .frame(width: 650, height: 600)
}

#Preview("Translator Content - With Text") {
    TranslatorContentView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            state.sourceText = "Hello, world!"
            state.mockTranslate(result: "Hallo, Welt!")
            return state
        }())
        .frame(width: 650, height: 600)
}

#Preview("Translator Content - Loading") {
    TranslatorContentView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            state.sourceText = "Translating this text..."
            state.isTranslating = true
            return state
        }())
        .frame(width: 650, height: 600)
}
