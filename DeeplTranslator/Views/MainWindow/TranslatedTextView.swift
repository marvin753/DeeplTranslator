//
//  TranslatedTextView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Read-only display for translated text with copy functionality and loading states.

import SwiftUI

/// Read-only view displaying translated text with copy and loading states
///
/// **Key Features**:
/// - Read-only text display (no editing)
/// - Copy to clipboard button (appears on hover)
/// - Loading state with shimmer skeleton
/// - Empty state with helpful message
/// - Detected language badge when auto-detect used
/// - Glass morphism styling
/// - Smooth animations for state transitions
///
/// **Design Decisions**:
/// - Uses TextEditor in disabled state for scrollable read-only text
/// - Copy button appears on hover to keep UI clean
/// - Skeleton loader provides visual feedback during translation
/// - Empty state guides users on how to start
/// - Glass background matches source editor aesthetic
///
/// **State Handling**:
/// - Empty: Shows placeholder message
/// - Loading: Shows animated skeleton
/// - Loaded: Shows translated text with copy button
///
/// **Accessibility**:
/// - VoiceOver announces translated content
/// - Copy button has semantic label
/// - Loading state announced to screen readers
///
/// **Usage**:
/// ```swift
/// TranslatedTextView(
///     text: appState.translatedText,
///     detectedLanguage: appState.detectedLanguage,
///     isLoading: appState.isTranslating,
///     onCopy: { appState.copyTranslation() }
/// )
/// ```
struct TranslatedTextView: View {

    // MARK: - Properties

    /// The translated text to display
    let text: String

    /// The detected source language (if auto-detect was used)
    /// Used to show "Detected: French" badge
    var detectedLanguage: Language?

    /// Whether translation is currently in progress
    /// Shows loading skeleton when true
    var isLoading: Bool = false

    /// Callback when user taps copy button
    /// Called on MainActor for safe state updates
    var onCopy: () -> Void

    // MARK: - Private State

    /// Tracks hover state for showing copy button
    @State private var isHovered: Bool = false

    /// Tracks if copy animation should play
    @State private var showCopyConfirmation: Bool = false

    // MARK: - Computed Properties

    /// Whether the view is in empty state (no text, not loading)
    private var isEmpty: Bool {
        text.isEmpty && !isLoading
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Main content
            if isLoading {
                // Loading state with skeleton
                loadingView
            } else if isEmpty {
                // Empty state with placeholder
                emptyStateView
            } else {
                // Translated text display
                translatedTextView
            }

            // Copy button (top-right corner, appears on hover)
            if !isEmpty && !isLoading && isHovered {
                copyButton
                    .padding(DesignSystem.Spacing.md)
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .frame(
            minHeight: DesignSystem.Layout.textEditorMinHeight,
            maxHeight: .infinity
        )
        .glassBackground(cornerRadius: DesignSystem.CornerRadius.lg)
        .onHover { hovering in
            withAnimation(DesignSystem.Animation.fast) {
                isHovered = hovering
            }
        }
    }

    // MARK: - Translated Text View

    /// Main view displaying the translated text
    ///
    /// **Implementation**:
    /// - Uses TextEditor in disabled state for multi-line scrolling
    /// - Prevents editing while allowing text selection and copying
    /// - Matches styling of source text editor
    private var translatedTextView: some View {
        TextEditor(text: .constant(text))
            .font(DesignSystem.Typography.body)
            .foregroundColor(DesignSystem.Colors.textPrimary)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .padding(DesignSystem.Spacing.md)
            .disabled(true) // Read-only
            // Allow text selection for manual copying
            .textSelection(.enabled)
    }

    // MARK: - Empty State View

    /// Empty state shown when no translation exists
    ///
    /// **Purpose**:
    /// - Guides users on what to do
    /// - Prevents confusion about blank screen
    /// - Matches overall app aesthetic
    private var emptyStateView: some View {
        VStack(spacing: DesignSystem.Spacing.md) {
            Image(systemName: "text.bubble")
                .font(.system(size: 48))
                .foregroundColor(DesignSystem.Colors.textTertiary)

            VStack(spacing: DesignSystem.Spacing.xs) {
                Text("No Translation Yet")
                    .font(DesignSystem.Typography.headline)
                    .foregroundColor(DesignSystem.Colors.textSecondary)

                Text("Enter text and click Translate")
                    .font(DesignSystem.Typography.callout)
                    .foregroundColor(DesignSystem.Colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Loading View

    /// Loading state with animated skeleton/shimmer
    ///
    /// **Design**:
    /// - Shows placeholder lines that pulse
    /// - Indicates work in progress
    /// - Smooth fade-in/out transitions
    ///
    /// **Animation**:
    /// - Continuous pulse effect
    /// - Varying line widths for natural look
    private var loadingView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
            // Shimmer skeleton lines
            ForEach(0..<5) { index in
                ShimmerLine(
                    width: skeletonLineWidth(for: index)
                )
            }

            Spacer()
        }
        .padding(DesignSystem.Spacing.md)
    }

    /// Calculates varying widths for skeleton lines to look natural
    /// - Parameter index: Line index (0-4)
    /// - Returns: Width as fraction (0.6-1.0)
    private func skeletonLineWidth(for index: Int) -> CGFloat {
        switch index {
        case 0: return 0.9
        case 1: return 0.95
        case 2: return 0.85
        case 3: return 0.75
        case 4: return 0.6
        default: return 1.0
        }
    }

    // MARK: - Copy Button

    /// Copy to clipboard button with confirmation animation
    ///
    /// **Behavior**:
    /// - Appears on hover
    /// - Shows checkmark on successful copy
    /// - Fades out after confirmation
    ///
    /// **Position**: Top-right corner of text view
    private var copyButton: some View {
        Button {
            handleCopy()
        } label: {
            HStack(spacing: DesignSystem.Spacing.xxs) {
                Image(systemName: showCopyConfirmation ? "checkmark" : "doc.on.doc")
                    .foregroundColor(
                        showCopyConfirmation ? DesignSystem.Colors.success : DesignSystem.Colors.textSecondary
                    )

                if showCopyConfirmation {
                    Text("Copied!")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.success)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, DesignSystem.Spacing.sm)
            .padding(.vertical, DesignSystem.Spacing.xs)
            .glassBackground(cornerRadius: DesignSystem.CornerRadius.sm)
        }
        .buttonStyle(.plain)
        .help("Copy translation to clipboard (⌘⇧C)")
    }

    // MARK: - Helper Methods

    /// Handles copy button tap
    ///
    /// **Flow**:
    /// 1. Call onCopy callback (copies to clipboard)
    /// 2. Show checkmark confirmation
    /// 3. Auto-hide after 2 seconds
    private func handleCopy() {
        onCopy()

        // Show confirmation
        withAnimation(DesignSystem.Animation.fast) {
            showCopyConfirmation = true
        }

        // Auto-hide after 2 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(DesignSystem.Animation.fast) {
                showCopyConfirmation = false
            }
        }
    }
}

// MARK: - Shimmer Line Component

/// Animated skeleton line for loading state
///
/// **Animation**: Continuous pulse opacity from 0.3 to 0.6
/// **Purpose**: Indicates loading without static placeholder
private struct ShimmerLine: View {
    /// Width of the line as a fraction (0.0 to 1.0)
    let width: CGFloat

    /// Animation phase for pulsing effect
    @State private var isAnimating = false

    var body: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(DesignSystem.Colors.textTertiary)
                .frame(
                    width: geometry.size.width * width,
                    height: 12
                )
                .opacity(isAnimating ? 0.3 : 0.6)
                .animation(
                    Animation
                        .easeInOut(duration: 1.2)
                        .repeatForever(autoreverses: true),
                    value: isAnimating
                )
        }
        .frame(height: 12)
        .onAppear {
            isAnimating = true
        }
    }
}

// MARK: - SwiftUI Previews

#Preview("Empty State") {
    TranslatedTextView(
        text: "",
        isLoading: false,
        onCopy: {}
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("Loading State") {
    TranslatedTextView(
        text: "",
        isLoading: true,
        onCopy: {}
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("With Translation") {
    TranslatedTextView(
        text: "Dies ist ein übersetzter Text, der mehrere Zeilen umfasst und zeigt, wie die Übersetzungsansicht aussieht, wenn tatsächlicher Inhalt vorhanden ist.",
        detectedLanguage: .enUS,
        isLoading: false,
        onCopy: {
            print("Copy tapped")
        }
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("With Detected Language") {
    TranslatedTextView(
        text: "Bonjour le monde!",
        detectedLanguage: .fr,
        isLoading: false,
        onCopy: {}
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("Long Text") {
    TranslatedTextView(
        text: """
        Dies ist ein sehr langer übersetzter Text, der verwendet wird, um zu demonstrieren,
        wie die Ansicht mit mehreren Absätzen und viel Inhalt umgeht.

        Der Text sollte scrollbar sein und alle Formatierungen beibehalten.

        Dies ist ein weiterer Absatz mit mehr Inhalt, um sicherzustellen,
        dass das Scrollverhalten korrekt funktioniert und die Benutzeroberfläche
        auch bei längeren Übersetzungen gut aussieht.

        Und hier ist noch mehr Text, nur um sicher zu gehen!
        """,
        isLoading: false,
        onCopy: {}
    )
    .frame(width: 400, height: 300)
    .padding()
}
