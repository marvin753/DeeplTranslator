# Design System & Input Sanitization Usage Guide

## Quick Reference

### Design System (`DesignSystem.swift`)

#### Colors
```swift
// Primary colors
Text("Hello").foregroundColor(DesignSystem.Colors.accent)
Text("Secondary").foregroundColor(DesignSystem.Colors.textSecondary)

// Backgrounds
VStack {
    // content
}
.background(DesignSystem.Colors.secondaryBackground)

// Usage-based colors
let usagePercentage = 0.85 // 85%
Circle()
    .fill(DesignSystem.Colors.usageColor(for: usagePercentage))
```

#### Typography
```swift
Text("Large Title")
    .font(DesignSystem.Typography.largeTitle)

Text("Body Text")
    .font(DesignSystem.Typography.body)

Text("API Key: abc-123")
    .font(DesignSystem.Typography.monospace)
```

#### Spacing & Layout
```swift
VStack(spacing: DesignSystem.Spacing.md) {
    Text("Item 1")
    Text("Item 2")
}
.padding(DesignSystem.Spacing.lg)
```

#### View Modifiers
```swift
// Glass morphism effect
VStack {
    Text("Content")
}
.glassBackground()

// Card styling
HStack {
    Image(systemName: "star")
    Text("Featured")
}
.cardStyle()

// Interactive effects
Button("Click Me") { }
    .hoverEffect(scale: 1.05)
    .pressEffect()

// Custom shadow
VStack { }
    .shadow(DesignSystem.Shadows.lg)
```

#### Button Styles
```swift
// Primary button (solid accent color)
Button("Translate") { }
    .buttonStyle(PrimaryButtonStyle())

// Secondary button (outline)
Button("Cancel") { }
    .buttonStyle(SecondaryButtonStyle())

// Glass button (translucent)
Button("Options") { }
    .buttonStyle(GlassButtonStyle())
```

#### Text Field Styles
```swift
TextField("Enter text", text: $text)
    .textFieldStyle(GlassTextFieldStyle())
```

---

### Input Sanitizer (`InputSanitizer.swift`)

#### Text Sanitization
```swift
// Before sending to DeepL API
let userInput = textEditor.text
let sanitized = InputSanitizer.sanitizeText(userInput)

// Or use convenience extension
let sanitized = userInput.sanitizedForTranslation

// Validate before translation
if userInput.isValidForTranslation {
    await translateText(userInput.sanitizedForTranslation)
} else {
    showError("Please enter text to translate")
}

// Get accurate character count for billing
let charCount = InputSanitizer.characterCount(userInput)
print("This will use \(charCount) characters")
```

#### API Key Validation
```swift
// Validate format before attempting API call
func saveAPIKey(_ key: String) {
    let sanitized = key.sanitizedAPIKey

    if sanitized.isValidAPIKeyFormat {
        // Format looks good, proceed to test with API
        Task {
            do {
                try await validateKeyWithAPI(sanitized)
                // Success - save key
            } catch {
                // Invalid key with server
            }
        }
    } else {
        // Show immediate format error
        showError("API key format is invalid. Keys should be 36+ characters.")
    }
}
```

#### Label Sanitization
```swift
// For user-defined API key labels
let userLabel = labelTextField.text
let sanitized = InputSanitizer.sanitizeLabel(userLabel)

if InputSanitizer.isValidLabel(sanitized) {
    apiKey.label = sanitized
} else {
    showError("Label cannot be empty")
}
```

#### URL Validation
```swift
// Validate API endpoint (security)
if let url = URL(string: urlString),
   InputSanitizer.isValidDeepLEndpoint(url) {
    // Safe to use
    apiClient.baseURL = url
} else {
    showError("Only official DeepL endpoints are allowed")
}
```

---

## Complete Example: Translation View

```swift
import SwiftUI

struct TranslationView: View {
    @State private var sourceText = ""
    @State private var translatedText = ""
    @State private var isTranslating = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            // Header
            Text("DeepL Translator")
                .font(DesignSystem.Typography.title)
                .foregroundColor(DesignSystem.Colors.textPrimary)

            // Source text editor
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text("Source Text")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)

                TextEditor(text: $sourceText)
                    .font(DesignSystem.Typography.body)
                    .frame(minHeight: DesignSystem.Layout.textEditorMinHeight)
                    .padding(DesignSystem.Spacing.sm)
                    .glassBackground()

                // Character count
                Text("\(InputSanitizer.characterCount(sourceText)) characters")
                    .font(DesignSystem.Typography.caption2)
                    .foregroundColor(DesignSystem.Colors.textTertiary)
            }

            // Translate button
            Button {
                translateText()
            } label: {
                if isTranslating {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("Translate")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!sourceText.isValidForTranslation || isTranslating)

            // Error message
            if let error = errorMessage {
                Text(error)
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.error)
                    .padding(DesignSystem.Spacing.sm)
                    .cardStyle(cornerRadius: DesignSystem.CornerRadius.sm)
            }

            // Translation result
            if !translatedText.isEmpty {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("Translation")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.textSecondary)

                    Text(translatedText)
                        .font(DesignSystem.Typography.body)
                        .padding(DesignSystem.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                }
            }
        }
        .padding(DesignSystem.Spacing.xl)
        .frame(
            minWidth: DesignSystem.Layout.minWindowWidth,
            minHeight: DesignSystem.Layout.minWindowHeight
        )
        .background(DesignSystem.Colors.background)
    }

    private func translateText() {
        // Validate and sanitize input
        guard sourceText.isValidForTranslation else {
            errorMessage = "Please enter text to translate"
            return
        }

        let sanitizedText = sourceText.sanitizedForTranslation

        isTranslating = true
        errorMessage = nil

        Task {
            do {
                // Call translation API with sanitized input
                translatedText = try await DeepLService.shared.translate(sanitizedText)
                isTranslating = false
            } catch {
                errorMessage = error.localizedDescription
                isTranslating = false
            }
        }
    }
}
```

---

## Best Practices

### Security
1. **Always sanitize user input** before API calls using `InputSanitizer`
2. **Validate API keys** format before attempting authentication
3. **Check endpoints** before making requests to prevent data leaks

### Performance
1. Use `.glassBackground()` sparingly - materials are expensive to render
2. Prefer `.cardStyle()` for static containers
3. Apply shadows only where needed for hierarchy

### Consistency
1. Use design system values instead of hard-coded numbers
2. Use semantic colors (`.textPrimary`, `.accent`) over raw colors
3. Follow the typography scale for all text

### Accessibility
1. All colors adapt to light/dark mode automatically
2. Use semantic colors for colorblind-friendly UI
3. Maintain sufficient contrast ratios

---

## Animation Guidelines

```swift
// Fast animations for immediate feedback (buttons, hovers)
.animation(DesignSystem.Animation.fast, value: isHovered)

// Normal animations for standard transitions (view changes)
.animation(DesignSystem.Animation.normal, value: showingDetails)

// Spring animations for playful, natural motion (modals, sheets)
.animation(DesignSystem.Animation.spring, value: isPresented)
```

---

## Adding to Xcode Project

1. Open your Xcode project
2. Both files should be visible in the Project Navigator
3. Add them to your app target if needed
4. Import where needed: `import SwiftUI` (already included)
5. Start using immediately - no additional setup required
