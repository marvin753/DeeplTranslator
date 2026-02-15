//
//  SourceTextEditor.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Source text input editor with placeholder, character count, and utility actions.

import SwiftUI

/// Text editor for source text input with placeholder and character limit indicator
///
/// **Key Features**:
/// - Multi-line text editing with TextEditor
/// - Placeholder text when empty
/// - Live character count with limit warning
/// - Clear button to reset text
/// - Paste from clipboard button
/// - Glass morphism styling
/// - Minimum height for comfortable editing
/// - Automatic scrolling for long text
///
/// **Design Decisions**:
/// - Uses TextEditor (not TextField) for multi-line support
/// - Overlay approach for placeholder (TextEditor lacks native placeholder)
/// - Character count updates in real-time via @Binding
/// - Warning color kicks in at 90% of limit
/// - Clear button appears only when text is present
///
/// **Accessibility**:
/// - VoiceOver announces character count
/// - Clear button has semantic role
/// - Keyboard navigation supported
///
/// **Usage**:
/// ```swift
/// SourceTextEditor(
///     text: $appState.sourceText,
///     placeholder: "Enter text to translate...",
///     characterLimit: 100_000
/// )
/// ```
struct SourceTextEditor: View {

    // MARK: - Properties

    /// Binding to the source text string
    /// Two-way binding ensures parent view reflects changes
    @Binding var text: String

    /// Placeholder text shown when editor is empty
    var placeholder: String = "Enter text to translate..."

    /// Maximum character limit (DeepL free tier: 500k/month, but per-request limit varies)
    /// Setting to 100k as a safe default per translation
    var characterLimit: Int = 100_000

    // MARK: - Private State

    /// Tracks whether the editor is focused
    /// Used to show/hide certain UI elements
    @FocusState private var isFocused: Bool

    /// Tracks hover state for showing clear button
    @State private var isHovered: Bool = false

    // MARK: - Computed Properties

    /// Current character count of the text
    private var characterCount: Int {
        text.count
    }

    /// Whether approaching character limit (90%+)
    /// Used to show warning color
    private var isApproachingLimit: Bool {
        Double(characterCount) / Double(characterLimit) >= 0.9
    }

    /// Whether at or over character limit
    /// Used to show error state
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
    }

    // MARK: - Text Editor View

    /// Main text editing area with placeholder overlay
    ///
    /// **Implementation Notes**:
    /// - TextEditor doesn't support native placeholder
    /// - We overlay placeholder text when empty
    /// - Placeholder fades out when user starts typing
    /// - Focus state controls keyboard interaction
    private var textEditorView: some View {
        ZStack(alignment: .topLeading) {
            // Text editor with spell checking enabled
            SpellCheckingTextEditor(text: $text)
                .font(NSFont.systemFont(ofSize: 14))
                .textColor(.labelColor)
                .spellChecking(true)
                .grammarChecking(false)
                .padding(DesignSystem.Spacing.md)
                .onChange(of: text) { oldValue, newValue in
                    if newValue.count > characterLimit {
                        // Truncate to limit
                        text = String(newValue.prefix(characterLimit))
                    }
                }

            // Placeholder (shown when empty)
            if text.isEmpty {
                Text(placeholder)
                    .font(DesignSystem.Typography.body)
                    .foregroundColor(DesignSystem.Colors.textTertiary)
                    .padding(DesignSystem.Spacing.md)
                    .allowsHitTesting(false) // Let clicks pass through to editor
            }
        }
    }

    // MARK: - Bottom Toolbar

    /// Bottom toolbar with utility buttons and character count
    ///
    /// Layout: [Clear] [Paste] ───── [Character Count]
    ///
    /// **Features**:
    /// - Clear button removes all text
    /// - Paste button inserts clipboard content
    /// - Character count with color-coded warnings
    /// - Buttons appear on hover for clean look
    private var bottomToolbar: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Left side: Action buttons
            HStack(spacing: DesignSystem.Spacing.xs) {
                // Clear button (only show when text exists)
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
                    .help("Clear all text")
                    .transition(.opacity.combined(with: .scale))
                }

                // Paste from clipboard button
                if isHovered {
                    Button {
                        pasteFromClipboard()
                    } label: {
                        HStack(spacing: DesignSystem.Spacing.xxs) {
                            Image(systemName: "doc.on.clipboard")
                            Text("Paste")
                                .font(DesignSystem.Typography.caption)
                        }
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("Paste from clipboard (⌘V)")
                    .transition(.opacity.combined(with: .scale))
                }
            }
            .animation(DesignSystem.Animation.fast, value: isHovered)

            Spacer()

            // Right side: Character count
            characterCountView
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
    ///
    /// **Color States**:
    /// - Normal (< 90%): Secondary text color
    /// - Warning (90-99%): Orange
    /// - Error (100%+): Red
    ///
    /// **Format**: "X / Y characters"
    private var characterCountView: some View {
        HStack(spacing: DesignSystem.Spacing.xxs) {
            // Warning icon when approaching/over limit
            if isApproachingLimit {
                Image(systemName: isOverLimit ? "exclamationmark.triangle.fill" : "exclamationmark.circle")
                    .foregroundColor(isOverLimit ? DesignSystem.Colors.error : DesignSystem.Colors.warning)
                    .imageScale(.small)
            }

            // Character count text
            Text("\(characterCount) / \(characterLimit.formatted())")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(characterCountColor)
                .monospacedDigit() // Prevent layout shift when numbers change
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

    /// Pastes text from clipboard into the editor
    ///
    /// **Behavior**:
    /// - Replaces existing text (doesn't append)
    /// - Automatically truncates if exceeds limit
    /// - Does nothing if clipboard is empty or not text
    ///
    /// **macOS Integration**: Uses NSPasteboard for clipboard access
    private func pasteFromClipboard() {
        let pasteboard = NSPasteboard.general

        // Try to get string from clipboard
        guard let clipboardText = pasteboard.string(forType: .string) else {
            return
        }

        // Replace text (truncate if needed)
        withAnimation(DesignSystem.Animation.fast) {
            if clipboardText.count > characterLimit {
                text = String(clipboardText.prefix(characterLimit))
            } else {
                text = clipboardText
            }
        }

        // Focus the editor after pasting
        isFocused = true
    }
}

// MARK: - String Extension for Formatting

extension Int {
    /// Formats large numbers with thousands separators
    /// Example: 100000 -> "100,000"
    func formatted() -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}

// MARK: - SwiftUI Previews

#Preview("Empty Editor") {
    SourceTextEditor(
        text: .constant(""),
        placeholder: "Enter text to translate..."
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("With Text") {
    SourceTextEditor(
        text: .constant("This is some sample text that has been entered into the editor. It spans multiple lines to demonstrate the text wrapping behavior."),
        placeholder: "Enter text to translate..."
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("Approaching Limit") {
    SourceTextEditor(
        text: .constant(String(repeating: "A", count: 92_000)),
        placeholder: "Enter text to translate...",
        characterLimit: 100_000
    )
    .frame(width: 400, height: 300)
    .padding()
}

#Preview("At Limit") {
    SourceTextEditor(
        text: .constant(String(repeating: "A", count: 100_000)),
        placeholder: "Enter text to translate...",
        characterLimit: 100_000
    )
    .frame(width: 400, height: 300)
    .padding()
}
