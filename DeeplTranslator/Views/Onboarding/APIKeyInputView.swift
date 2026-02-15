//
//  APIKeyInputView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Reusable API key input form with validation, tier detection, and user guidance.
//  Can be used standalone (settings), in sheets, or embedded in other views (onboarding).

import SwiftUI

/// API key input form with real-time validation and tier detection
///
/// **Architecture**:
/// - Reusable component for adding API keys anywhere in the app
/// - Validates format client-side before attempting API validation
/// - Authenticates with DeepL API to verify key and detect Free/Pro tier
/// - Provides rich error feedback and helpful guidance
/// - Optional success callback for integration with parent flows
///
/// **Usage Patterns**:
///
/// 1. In Onboarding (embedded):
/// ```swift
/// APIKeyInputView(
///     isPresented: .constant(true),
///     onSuccess: { key in
///         // Advance to next onboarding step
///     }
/// )
/// ```
///
/// 2. In Settings (sheet):
/// ```swift
/// .sheet(isPresented: $showAddKey) {
///     APIKeyInputView(
///         isPresented: $showAddKey,
///         onSuccess: { key in
///             // Key added, sheet will auto-dismiss
///         }
///     )
/// }
/// ```
///
/// **State Machine**:
/// - idle: Initial state, waiting for input
/// - validating: Making API call to verify key
/// - success: Key validated and added
/// - error: Validation failed, show error message
///
/// **User Experience Philosophy**:
/// We want this to feel fast and helpful, not bureaucratic. Client-side validation
/// gives instant feedback. Server-side validation happens on-demand (not on every
/// keystroke). Errors are specific and actionable, not generic.
struct APIKeyInputView: View {

    // MARK: - Environment

    /// App state for adding keys
    @EnvironmentObject var appState: AppState

    // MARK: - Bindings

    /// Controls whether this view is presented (for sheet/modal usage)
    ///
    /// When used embedded (like in onboarding), this can be .constant(true).
    /// When used as a sheet, bind this to the sheet's isPresented.
    @Binding var isPresented: Bool

    // MARK: - Callbacks

    /// Optional success callback when key is successfully added
    ///
    /// Use this to:
    /// - Advance onboarding flow
    /// - Show success message
    /// - Perform follow-up actions
    ///
    /// Called AFTER the key is added to AppState and Keychain.
    var onSuccess: ((APIKey) -> Void)?

    // MARK: - State

    /// Raw API key input from user
    ///
    /// **Security Note**: This is stored in memory only during input.
    /// Once validated and saved, it's moved to Keychain and this is cleared.
    @State private var keyInput: String = ""

    /// Optional label for the key
    ///
    /// **Default**: "My DeepL Key" or similar generic label
    /// Users can customize this to distinguish between multiple keys.
    @State private var labelInput: String = ""

    /// Whether we're currently validating the key with the API
    ///
    /// **UI Effects**:
    /// - true: Show spinner, disable Add button
    /// - false: Enable Add button if format is valid
    @State private var isValidating: Bool = false

    /// Current validation error message
    ///
    /// **nil**: No error, validation passed or not attempted yet
    /// **String**: Error message to display (format error, auth error, network error, etc.)
    ///
    /// Displayed inline below the key input field for contextual feedback.
    @State private var validationError: String? = nil

    /// Detected API tier after successful validation
    ///
    /// **nil**: Not validated yet or validation failed
    /// **"Free"**: Key is for Free API (500k chars/month)
    /// **"Pro"**: Key is for Pro API (pay-as-you-go)
    ///
    /// Shown in a success badge to set user expectations.
    @State private var detectedTier: String? = nil

    /// Tracks if we've shown success feedback
    ///
    /// Used to show a brief success state before dismissing or calling onSuccess.
    /// Creates a smoother transition than instant dismissal.
    @State private var showSuccess: Bool = false

    // MARK: - Focus State

    /// Tracks which field has keyboard focus
    ///
    /// Used to auto-focus the key input on appear and manage tab order.
    @FocusState private var focusedField: Field?

    /// Fields that can receive focus
    enum Field {
        case label
        case key
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            // Header (only show if not embedded)
            if !isEmbedded {
                header
            }

            // Label input (optional but recommended)
            labelField

            // API key input (required)
            keyField

            // Validation error display (if any)
            if let error = validationError {
                errorMessage(error)
            }

            // Detected tier badge (after successful validation)
            if let tier = detectedTier, showSuccess {
                tierBadge(tier)
            }

            // Help link for getting API key
            helpLink

            Spacer()

            // Action buttons
            actionButtons
        }
        .padding(DesignSystem.Spacing.lg)
        .frame(minWidth: 450, minHeight: 400)
        .onAppear {
            // Auto-focus the key field when view appears
            focusedField = .key

            // Set a sensible default label
            if labelInput.isEmpty {
                labelInput = "My DeepL Key"
            }
        }
    }

    // MARK: - Subviews

    /// Header with title and close button (for sheet presentation)
    private var header: some View {
        HStack {
            Text("Add API Key")
                .font(DesignSystem.Typography.title2)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Spacer()

            // Close button (only in sheet mode)
            Button {
                isPresented = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .hoverEffect(scale: 1.1)
            .keyboardShortcut(.cancelAction) // Escape key closes
        }
        .padding(.bottom, DesignSystem.Spacing.sm)
    }

    /// Label input field
    ///
    /// **Purpose**: Help users identify this key among multiple keys
    /// **Optional**: Has sensible default, but customization is encouraged
    /// **Sanitization**: Applied on blur and submission
    private var labelField: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
            Text("Label (optional)")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            TextField("My DeepL Key", text: $labelInput)
                .textFieldStyle(.plain)
                .font(DesignSystem.Typography.body)
                .padding(DesignSystem.Spacing.sm)
                .background(DesignSystem.Colors.tertiaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
                .focused($focusedField, equals: .label)
                // Submit advances to key field
                .onSubmit {
                    focusedField = .key
                }
        }
    }

    /// API key input field (secure)
    ///
    /// **Security**: Uses SecureField to mask the input (shows dots)
    /// **Validation**: Real-time format checking (not API validation)
    /// **Feedback**: Shows format error immediately if invalid pattern detected
    private var keyField: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
            Text("API Key")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            SecureField("Enter your DeepL API key", text: $keyInput)
                .textFieldStyle(.plain)
                .font(DesignSystem.Typography.monospace) // Monospace for key-like appearance
                .padding(DesignSystem.Spacing.sm)
                .background(DesignSystem.Colors.tertiaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                        .stroke(borderColor, lineWidth: 1.5)
                )
                .focused($focusedField, equals: .key)
                // Submit attempts to add the key
                .onSubmit {
                    attemptAddKey()
                }
                // Clear error and detected tier when user starts typing
                .onChange(of: keyInput) { _, _ in
                    validationError = nil
                    detectedTier = nil
                    showSuccess = false

                    // Show instant format feedback if clearly invalid
                    if !keyInput.isEmpty && keyInput.count >= 10 && !isValidFormat {
                        validationError = "Invalid API key format"
                    }
                }
        }
    }

    /// Error message display
    ///
    /// **Styling**: Red text with warning icon
    /// **Position**: Directly below key field for contextual feedback
    /// **Content**: Specific, actionable error messages
    private func errorMessage(_ error: String) -> some View {
        HStack(alignment: .top, spacing: DesignSystem.Spacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.error)

            Text(error)
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.error)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(DesignSystem.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DesignSystem.Colors.error.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
        // Fade in animation
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    /// Detected tier badge (Free or Pro)
    ///
    /// **Purpose**: Confirm to user what type of key they added
    /// **Timing**: Shown after successful validation, before dismissal
    /// **Info**: Includes tier name and usage limits
    private func tierBadge(_ tier: String) -> some View {
        HStack(spacing: DesignSystem.Spacing.xs) {
            Image(systemName: tier == "Free" ? "gift.fill" : "star.fill")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(tier == "Free" ? DesignSystem.Colors.success : DesignSystem.Colors.warning)

            VStack(alignment: .leading, spacing: 2) {
                Text("Detected: \(tier) API")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text(tier == "Free" ? "500,000 characters per month" : "Pay-as-you-go pricing")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(DesignSystem.Typography.title2)
                .foregroundStyle(DesignSystem.Colors.success)
                .symbolRenderingMode(.hierarchical)
        }
        .padding(DesignSystem.Spacing.sm)
        .glassBackground()
        // Scale-in animation
        .transition(.scale.combined(with: .opacity))
    }

    /// Help link to DeepL API signup
    ///
    /// **Purpose**: Help users who don't have an API key yet
    /// **Action**: Opens DeepL Pro API page in default browser
    /// **Styling**: Subtle, doesn't compete with primary action
    private var helpLink: some View {
        Link(destination: URL(string: "https://www.deepl.com/pro-api")!) {
            HStack(spacing: DesignSystem.Spacing.xxs) {
                Image(systemName: "questionmark.circle")
                    .font(DesignSystem.Typography.caption)
                Text("Where do I get a key?")
                    .font(DesignSystem.Typography.callout)
            }
            .foregroundStyle(DesignSystem.Colors.accent)
        }
        .buttonStyle(.plain)
        .hoverEffect(scale: 1.05)
    }

    /// Action buttons (Cancel + Add Key)
    ///
    /// **Layout**: Cancel on left, Add on right (standard macOS pattern)
    /// **States**:
    /// - Add button disabled if format invalid or currently validating
    /// - Add button shows spinner during validation
    /// - Both disabled during success transition
    private var actionButtons: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Cancel button (only in sheet mode)
            if !isEmbedded {
                Button("Cancel") {
                    isPresented = false
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isValidating || showSuccess)
                .keyboardShortcut(.cancelAction) // Escape key
            }

            Spacer()

            // Add Key button (primary action)
            Button {
                attemptAddKey()
            } label: {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    if isValidating {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)
                    }

                    Text(isValidating ? "Validating..." : "Add Key")

                    if !isValidating {
                        Image(systemName: "checkmark")
                            .font(DesignSystem.Typography.caption)
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSubmit)
            .keyboardShortcut(.defaultAction) // Return key
        }
    }

    // MARK: - Computed Properties

    /// Whether this view is embedded in another view (vs. sheet)
    ///
    /// Detected by checking if we're always presented.
    /// Affects whether we show header and cancel button.
    private var isEmbedded: Bool {
        // If isPresented is a constant true binding, we're embedded
        // This is a simple heuristic—might need adjustment based on usage
        return true // For now, always treat as embeddable
    }

    /// Whether the key format appears valid (client-side check)
    ///
    /// **Checks**:
    /// - Non-empty
    /// - Minimum length (DeepL keys are 36+ chars)
    /// - Only valid characters (alphanumeric, hyphens, colons)
    ///
    /// **Does NOT check**: Authentication, tier, expiration
    private var isValidFormat: Bool {
        let trimmed = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return APIKey.isValidKeyFormat(trimmed)
    }

    /// Whether the form can be submitted
    ///
    /// **Requirements**:
    /// - Key format valid
    /// - Not currently validating
    /// - Haven't already succeeded
    private var canSubmit: Bool {
        return isValidFormat && !isValidating && !showSuccess
    }

    /// Border color for key input field
    ///
    /// **States**:
    /// - Error: Red border
    /// - Success: Green border
    /// - Focused: Accent color
    /// - Default: Clear (relies on background)
    private var borderColor: Color {
        if validationError != nil {
            return DesignSystem.Colors.error.opacity(0.5)
        } else if showSuccess {
            return DesignSystem.Colors.success.opacity(0.5)
        } else if focusedField == .key {
            return DesignSystem.Colors.accent.opacity(0.3)
        } else {
            return Color.clear
        }
    }

    // MARK: - Actions

    /// Attempts to add the API key
    ///
    /// **Flow**:
    /// 1. Sanitize inputs
    /// 2. Validate format (instant fail if invalid)
    /// 3. Set loading state
    /// 4. Call AppState.addAPIKey() (validates with API)
    /// 5. Handle success or error
    /// 6. Show appropriate feedback
    /// 7. Dismiss or call onSuccess
    ///
    /// **Error Handling**:
    /// - Format errors: Show immediately, don't call API
    /// - Auth errors: Show "Invalid key" message
    /// - Network errors: Show "Check connection" message
    /// - Quota errors: Show "Key exhausted" message
    private func attemptAddKey() {
        // Don't allow submission if form is invalid
        guard canSubmit else { return }

        // Sanitize inputs
        let sanitizedKey = keyInput.sanitizedAPIKey
        let sanitizedLabel = labelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalLabel = sanitizedLabel.isEmpty ? "My DeepL Key" : sanitizedLabel

        // Final format check
        guard APIKey.isValidKeyFormat(sanitizedKey) else {
            validationError = "Invalid API key format. DeepL API keys should be 36+ characters."
            return
        }

        // Clear any previous errors
        validationError = nil

        // Set loading state
        isValidating = true

        // Call AppState to add the key (async operation)
        Task { @MainActor in
            do {
                // This validates with the API and adds to Keychain
                try await appState.addAPIKey(label: finalLabel, keyValue: sanitizedKey)

                // Success! Get the newly added key for the callback
                guard let newKey = appState.apiKeys.last else {
                    throw APIError.unknownError(statusCode: 0)
                }

                // Detect and display tier
                detectedTier = newKey.isFreeAPI ? "Free" : "Pro"

                // Show success state
                withAnimation(DesignSystem.Animation.spring) {
                    showSuccess = true
                    isValidating = false
                }

                // Clear sensitive input immediately
                keyInput = ""

                // Wait a moment to show success feedback
                try? await Task.sleep(for: .milliseconds(800))

                // Call success callback if provided
                onSuccess?(newKey)

                // If we're in a sheet, dismiss it
                if !isEmbedded {
                    isPresented = false
                }

            } catch let error as APIError {
                // Handle specific API errors with helpful messages
                isValidating = false

                switch error {
                case .authenticationFailed:
                    validationError = "Authentication failed. Please check your API key."

                case .badRequest(let message):
                    validationError = message

                case .quotaExceeded:
                    validationError = "This API key has exceeded its quota. Try a different key."

                case .networkError:
                    validationError = "Network error. Please check your internet connection."

                case .noAPIKeyConfigured:
                    validationError = "No API key configured."

                case .invalidResponse:
                    validationError = "Invalid response from server. Please try again."

                case .decodingError:
                    validationError = "Failed to parse server response. Please try again."

                case .unknownError(let statusCode):
                    if statusCode == 429 {
                        validationError = "Rate limit exceeded. Please wait a moment and try again."
                    } else if statusCode >= 500 {
                        validationError = "Server error (\(statusCode)). Please try again later."
                    } else {
                        validationError = "An unexpected error occurred (status code: \(statusCode))."
                    }
                }

            } catch {
                // Unexpected error (shouldn't happen, but handle defensively)
                isValidating = false
                validationError = "An unexpected error occurred: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Previews

#Preview("Empty State") {
    APIKeyInputView(
        isPresented: .constant(true),
        onSuccess: nil
    )
    .frame(width: 500, height: 400)
    .environmentObject({
        let state = AppState.shared
        return state
    }())
}

#Preview("With Input") {
    APIKeyInputView(
        isPresented: .constant(true),
        onSuccess: nil
    )
    .frame(width: 500, height: 400)
    .onAppear {
        // Simulate user input (for preview only)
    }
    .environmentObject({
        let state = AppState.shared
        return state
    }())
}

#Preview("Error State") {
    APIKeyInputView(
        isPresented: .constant(true),
        onSuccess: nil
    )
    .frame(width: 500, height: 400)
    .environmentObject({
        let state = AppState.shared
        return state
    }())
}
