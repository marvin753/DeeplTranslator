//
//  TargetTextEditor.swift
//  DeepLTranslator
//
//  Created on 2025-12-04
//  macOS 14.0+
//
//  Target text editor with editing, character count, and utility actions.
//  Supports bidirectional translation - edits trigger reverse translation.

import SwiftUI

/// Text editor for translation output with full editing capabilities
///
/// **Key Features**:
/// - Multi-line text editing with TextEditor
/// - Placeholder text when empty
/// - Live character count with limit warning
/// - Clear button to reset text
/// - Copy to clipboard button
/// - Glass morphism styling
/// - Supports reverse translation when edited
///
/// **Design Decisions**:
/// - Editable (unlike traditional translation apps with read-only output)
/// - Matches SourceTextEditor design for consistency
/// - Copy button for quick clipboard access
/// - Character count shows translation length
///
/// **Usage**:
/// ```swift
/// TargetTextEditor(
///     text: $appState.targetText,
///     placeholder: "Translation will appear here...",
///     isLoading: appState.isReverseTranslating
/// )
/// ```
struct TargetTextEditor: View {

    // MARK: - Properties

    /// Binding to the target text string
    /// Two-way binding enables reverse translation when edited
    @Binding var text: String

    /// Placeholder text shown when editor is empty
    var placeholder: String = "Translation will appear here..."

    /// Maximum character limit
    var characterLimit: Int = 100_000

    /// Whether translation/reverse-translation is in progress
    /// Shows loading skeleton when true
    var isLoading: Bool = false

    // MARK: - Private State

    /// Tracks whether the editor is focused
    @FocusState private var isFocused: Bool

    /// Tracks hover state for showing buttons
    @State private var isHovered: Bool = false

    // MARK: - Computed Properties

    /// Current character count of the text
    private var characterCount: Int {
        text.count
    }

    /// Whether approaching character limit (90%+)
    private var isApproachingLimit: Bool {
        Double(characterCount) / Double(characterLimit) >= 0.9
    }

    /// Whether at or over character limit
    private var isOverLimit: Bool {
        characterCount >= characterLimit
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            // Main text editor
            textEditorView
                .frame(
                    minHeight: DesignSystem.Layout.textEditorMinHeight,
                    maxHeight: .infinity
                )

            // Bottom toolbar with actions and character count
            bottomToolbar
        }
        .glassBackground(cornerRadius: DesignSystem.CornerRadius.lg)
        .onHover { hovering in
            isHovered = hovering
        }
        .opacity(isLoading ? 0.6 : 1.0)
        .disabled(isLoading)
    }

    // MARK: - Text Editor View

    /// Main text editing area with placeholder overlay
    private var textEditorView: some View {
        ZStack(alignment: .topLeading) {
            // Loading skeleton
            if isLoading && text.isEmpty {
                loadingSkeleton
            }

            // Text editor (using same component as SourceTextEditor for consistent positioning)
            SpellCheckingTextEditor(text: $text)
                .font(NSFont.systemFont(ofSize: 14))
                .textColor(.labelColor)
                .spellChecking(false)
                .grammarChecking(false)
                .padding(DesignSystem.Spacing.md)
                .onChange(of: text) { oldValue, newValue in
                    if newValue.count > characterLimit {
                        text = String(newValue.prefix(characterLimit))
                    }
                }

            // Placeholder (shown when empty and not loading)
            if text.isEmpty && !isLoading {
                Text(placeholder)
                    .font(DesignSystem.Typography.body)
                    .foregroundColor(DesignSystem.Colors.textTertiary)
                    .padding(DesignSystem.Spacing.md)
                    .allowsHitTesting(false)
            }
        }
        // Large copy button overlay in top-right corner (shown on hover)
        .overlay(alignment: .topTrailing) {
            if !text.isEmpty && !isLoading && isHovered {
                largeCopyButton
                    .padding(DesignSystem.Spacing.md)
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .animation(DesignSystem.Animation.fast, value: isHovered)
    }

    // MARK: - Large Copy Button

    /// Large, prominent copy button for the top-right corner
    /// Uses accent color styling to stand out
    private var largeCopyButton: some View {
        Button {
            copyToClipboard()
        } label: {
            HStack(spacing: DesignSystem.Spacing.xs) {
                Image(systemName: "doc.on.doc.fill")
                    .font(.system(size: 14, weight: .medium))
                Text("Copy")
                    .font(DesignSystem.Typography.headline)
            }
            .foregroundColor(.white)
            .padding(.horizontal, DesignSystem.Spacing.md)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                    .fill(Color.accentColor)
            )
            .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .help("Copy translation to clipboard")
    }

    // MARK: - Loading Skeleton

    /// Loading skeleton shown during translation
    private var loadingSkeleton: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
            ForEach(0..<4) { _ in
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.xs)
                    .fill(DesignSystem.Colors.textTertiary.opacity(0.2))
                    .frame(height: 16)
                    .frame(maxWidth: .infinity)
            }

            RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.xs)
                .fill(DesignSystem.Colors.textTertiary.opacity(0.2))
                .frame(height: 16)
                .frame(width: 200)
        }
        .padding(DesignSystem.Spacing.md)
        .transition(.opacity)
    }

    // MARK: - Bottom Toolbar

    /// Bottom toolbar with utility buttons and character count
    ///
    /// Layout: [Clear] [Copy] ───── [Character Count]
    private var bottomToolbar: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Left side: Action buttons
            HStack(spacing: DesignSystem.Spacing.xs) {
                // Clear button
                if !text.isEmpty && isHovered {
                    Button {
                        withAnimation(DesignSystem.Animation.fast) {
                            text = ""
                        }
                    } label: {
                        HStack(spacing: DesignSystem.Spacing.xxs) {
                            Image(systemName: "xmark.circle.fill")
                            Text("Clear")
                                .font(DesignSystem.Typography.caption)
                        }
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear translation")
                    .transition(.opacity.combined(with: .scale))
                }

                // Copy to clipboard button
                if !text.isEmpty && isHovered {
                    Button {
                        copyToClipboard()
                    } label: {
                        HStack(spacing: DesignSystem.Spacing.xxs) {
                            Image(systemName: "doc.on.doc")
                            Text("Copy")
                                .font(DesignSystem.Typography.caption)
                        }
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy to clipboard (⌘C)")
                    .transition(.opacity.combined(with: .scale))
                }
            }
            .animation(DesignSystem.Animation.fast, value: isHovered)

            Spacer()

            // Right side: Character count
            if !isLoading {
                characterCountView
            }
        }
        .padding(.horizontal, DesignSystem.Spacing.md)
        .padding(.vertical, DesignSystem.Spacing.xs)
        .background(
            DesignSystem.Colors.glassBackground
                .opacity(0.5)
        )
    }

    // MARK: - Character Count View

    /// Character count display with warning colors
    private var characterCountView: some View {
        HStack(spacing: DesignSystem.Spacing.xxs) {
            // Warning icon
            if isApproachingLimit {
                Image(systemName: isOverLimit ? "exclamationmark.triangle.fill" : "exclamationmark.circle")
                    .foregroundColor(isOverLimit ? DesignSystem.Colors.error : DesignSystem.Colors.warning)
                    .imageScale(.small)
            }

            // Character count text
            Text("\(characterCount) / \(characterLimit.formatted())")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(characterCountColor)
                .monospacedDigit()
        }
        .help(characterCountHelpText)
    }

    /// Color for character count based on limit proximity
    private var characterCountColor: Color {
        if isOverLimit {
            return DesignSystem.Colors.error
        } else if isApproachingLimit {
            return DesignSystem.Colors.warning
        } else {
            return DesignSystem.Colors.textSecondary
        }
    }

    /// Help text for character count tooltip
    private var characterCountHelpText: String {
        if isOverLimit {
            return "Character limit exceeded. Text has been truncated."
        } else if isApproachingLimit {
            let remaining = characterLimit - characterCount
            return "Approaching character limit. \(remaining) characters remaining."
        } else {
            let percentage = Int((Double(characterCount) / Double(characterLimit)) * 100)
            return "\(percentage)% of character limit used"
        }
    }

    // MARK: - Helper Methods

    /// Copies text to clipboard
    ///
    /// **macOS Integration**: Uses NSPasteboard for clipboard access
    private func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

// MARK: - SwiftUI Previews

#Preview("Empty Editor") {
    TargetTextEditor(
        text: .constant(""),
        placeholder: "Translation will appear here..."
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("With Translation") {
    TargetTextEditor(
        text: .constant("Dies ist eine Beispielübersetzung, die über mehrere Zeilen verläuft, um das Textumbruch-Verhalten zu demonstrieren."),
        placeholder: "Translation will appear here..."
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("Loading") {
    TargetTextEditor(
        text: .constant(""),
        placeholder: "Translation will appear here...",
        isLoading: true
    )
    .frame(width: 400, height: 300)
    .padding()
}
