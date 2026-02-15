//
//  SpellCheckingTextEditor.swift
//  DeeplTranslator
//
//  Created on 2025-12-04
//  macOS 14.0+
//
//  Custom TextEditor with spell checking enabled using NSViewRepresentable.

import SwiftUI
import AppKit

/// A TextEditor wrapper that enables macOS native spell checking
///
/// **Features**:
/// - Red underline for misspelled words
/// - Right-click context menu for spelling suggestions
/// - Grammar checking (optional)
/// - Uses macOS system spell checker (NSSpellChecker)
///
/// **Usage**:
/// ```swift
/// SpellCheckingTextEditor(text: $text)
///     .font(NSFont.systemFont(ofSize: 14))
/// ```
struct SpellCheckingTextEditor: NSViewRepresentable {

    // MARK: - Properties

    /// Binding to the text content
    @Binding var text: String

    /// Font to use for the text
    var font: NSFont = .systemFont(ofSize: 14)

    /// Text color
    var textColor: NSColor = .labelColor

    /// Whether spell checking is enabled
    var isSpellCheckingEnabled: Bool = true

    /// Whether grammar checking is enabled
    var isGrammarCheckingEnabled: Bool = false

    /// Whether automatic spelling correction is enabled
    var isAutomaticSpellingCorrectionEnabled: Bool = false

    // MARK: - NSViewRepresentable

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()

        guard let textView = scrollView.documentView as? NSTextView else {
            return scrollView
        }

        // Configure text view
        textView.delegate = context.coordinator
        textView.font = font
        textView.textColor = textColor
        textView.backgroundColor = .clear
        textView.drawsBackground = false

        // Remove default text container inset so text starts at the top
        textView.textContainerInset = NSSize(width: 0, height: 0)

        // Enable spell checking
        textView.isContinuousSpellCheckingEnabled = isSpellCheckingEnabled
        textView.isGrammarCheckingEnabled = isGrammarCheckingEnabled
        textView.isAutomaticSpellingCorrectionEnabled = isAutomaticSpellingCorrectionEnabled

        // Allow undo/redo
        textView.allowsUndo = true

        // Text container settings for proper text wrapping
        textView.textContainer?.containerSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false

        // Initial text
        textView.string = text

        // Configure scroll view
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear
        scrollView.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else {
            return
        }

        // Update text only if different (avoid cursor jump)
        if textView.string != text {
            let selectedRange = textView.selectedRange()
            textView.string = text
            // Restore selection if valid (check both location and length)
            let maxValidLocation = text.utf16.count
            if selectedRange.location <= maxValidLocation {
                // Clamp the length to fit within the new text
                let validLength = min(selectedRange.length, maxValidLocation - selectedRange.location)
                let validRange = NSRange(location: selectedRange.location, length: validLength)
                textView.setSelectedRange(validRange)
            }
        }

        // Update font and color
        textView.font = font
        textView.textColor = textColor

        // Update spell checking settings
        textView.isContinuousSpellCheckingEnabled = isSpellCheckingEnabled
        textView.isGrammarCheckingEnabled = isGrammarCheckingEnabled
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SpellCheckingTextEditor

        init(_ parent: SpellCheckingTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }
            parent.text = textView.string
        }
    }
}

// MARK: - View Modifier Extensions

extension SpellCheckingTextEditor {
    /// Sets the font for the text editor
    func font(_ font: NSFont) -> SpellCheckingTextEditor {
        var view = self
        view.font = font
        return view
    }

    /// Sets the text color
    func textColor(_ color: NSColor) -> SpellCheckingTextEditor {
        var view = self
        view.textColor = color
        return view
    }

    /// Enables or disables spell checking
    func spellChecking(_ enabled: Bool) -> SpellCheckingTextEditor {
        var view = self
        view.isSpellCheckingEnabled = enabled
        return view
    }

    /// Enables or disables grammar checking
    func grammarChecking(_ enabled: Bool) -> SpellCheckingTextEditor {
        var view = self
        view.isGrammarCheckingEnabled = enabled
        return view
    }
}

// MARK: - SwiftUI Previews

#Preview("Spell Checking Enabled") {
    SpellCheckingTextEditor(text: .constant("This is a sampel text with a mispeled word."))
        .font(NSFont.systemFont(ofSize: 14))
        .frame(width: 400, height: 200)
        .padding()
}

#Preview("Empty") {
    SpellCheckingTextEditor(text: .constant(""))
        .font(NSFont.systemFont(ofSize: 14))
        .frame(width: 400, height: 200)
        .padding()
}
