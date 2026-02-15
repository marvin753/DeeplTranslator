//
//  UpdateAPIKeySheet.swift
//  DeepLTranslator
//
//  Created on 2025-12-11
//  macOS 14.0+
//
//  Sheet view for updating an existing API key's value when it becomes invalid.

import SwiftUI

/// Sheet for updating an existing API key's value
///
/// **Purpose**:
/// Used when an API key becomes invalid (expired, revoked, or wrong)
/// and needs to be replaced while keeping the same label and metadata.
///
/// **User Flow**:
/// 1. User sees authentication error during translation
/// 2. User goes to Settings and clicks "Update Key" on the problematic key
/// 3. This sheet appears with SecureField for new key
/// 4. User enters new key, validates, and key is updated in Keychain
///
/// **Features**:
/// - Shows which key is being updated
/// - SecureField for secure key entry
/// - Real-time format validation
/// - API validation with loading state
/// - Error display with helpful messages
/// - Help link to get new key from DeepL
struct UpdateAPIKeySheet: View {

    // MARK: - Environment

    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    // MARK: - Properties

    /// The API key being updated
    let apiKey: APIKey

    // MARK: - State

    /// New API key value entered by user
    @State private var newKeyValue: String = ""

    /// Whether we're currently validating the key with the API
    @State private var isValidating: Bool = false

    /// Current validation error message
    @State private var validationError: String? = nil

    /// Tracks if we've shown success feedback
    @State private var showSuccess: Bool = false

    /// Detected API tier after successful validation
    @State private var detectedTier: String? = nil

    // MARK: - Focus State

    @FocusState private var isKeyFieldFocused: Bool

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
            // Header
            header

            // Current key info
            currentKeyInfo

            Divider()

            // Explanation
            Text("Enter your new DeepL API key below. Your existing label and settings will be preserved.")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // New key input
            keyInputField

            // Error display
            if let error = validationError {
                errorMessage(error)
            }

            // Success/tier display
            if let tier = detectedTier, showSuccess {
                tierBadge(tier)
            }

            // Help link
            helpLink

            Spacer()

            // Action buttons
            actionButtons
        }
        .padding(DesignSystem.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignSystem.Colors.background)
        .onAppear {
            isKeyFieldFocused = true
        }
    }

    // MARK: - Subviews

    /// Header with title and close button
    private var header: some View {
        HStack {
            Text("Update API Key")
                .font(DesignSystem.Typography.title2)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .hoverEffect(scale: 1.1)
        }
    }

    /// Shows which key is being updated
    private var currentKeyInfo: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
            Text("Updating key for:")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            HStack {
                Image(systemName: "key.fill")
                    .foregroundStyle(DesignSystem.Colors.accent)

                Text(apiKey.label)
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("•")
                    .foregroundStyle(DesignSystem.Colors.textTertiary)

                Text(apiKey.tierName)
                    .font(DesignSystem.Typography.caption)
                    .padding(.horizontal, DesignSystem.Spacing.xs)
                    .padding(.vertical, DesignSystem.Spacing.xxxs)
                    .background(
                        apiKey.isFreeAPI
                            ? Color.blue.opacity(0.2)
                            : Color.purple.opacity(0.2)
                    )
                    .foregroundStyle(
                        apiKey.isFreeAPI
                            ? Color.blue
                            : Color.purple
                    )
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.xs))
            }
        }
        .padding(DesignSystem.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DesignSystem.Colors.secondaryBackground.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
    }

    /// Secure input field for new API key
    private var keyInputField: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
            Text("New API Key")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            SecureField("Enter your new DeepL API key", text: $newKeyValue)
                .textFieldStyle(.plain)
                .font(DesignSystem.Typography.monospace)
                .padding(DesignSystem.Spacing.sm)
                .background(DesignSystem.Colors.tertiaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                        .stroke(borderColor, lineWidth: 1.5)
                )
                .focused($isKeyFieldFocused)
                .onSubmit {
                    attemptUpdate()
                }
                .onChange(of: newKeyValue) { _, _ in
                    // Clear error when user starts typing
                    validationError = nil
                    detectedTier = nil
                    showSuccess = false
                }
        }
    }

    /// Error message display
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
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    /// Detected tier badge after successful validation
    private func tierBadge(_ tier: String) -> some View {
        HStack(spacing: DesignSystem.Spacing.xs) {
            Image(systemName: tier == "Free" ? "gift.fill" : "star.fill")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(tier == "Free" ? DesignSystem.Colors.success : DesignSystem.Colors.warning)

            VStack(alignment: .leading, spacing: 2) {
                Text("Key validated: \(tier) API")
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
        .transition(.scale.combined(with: .opacity))
    }

    /// Help link to get new API key from DeepL
    private var helpLink: some View {
        Link(destination: URL(string: "https://www.deepl.com/pro-api")!) {
            HStack(spacing: DesignSystem.Spacing.xxs) {
                Image(systemName: "questionmark.circle")
                    .font(DesignSystem.Typography.caption)
                Text("Get a new API key from DeepL")
                    .font(DesignSystem.Typography.callout)
            }
            .foregroundStyle(DesignSystem.Colors.accent)
        }
        .buttonStyle(.plain)
        .hoverEffect(scale: 1.05)
    }

    /// Cancel and Update buttons
    private var actionButtons: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            Button("Cancel") {
                dismiss()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(isValidating || showSuccess)
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button {
                attemptUpdate()
            } label: {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    if isValidating {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)
                    }

                    Text(isValidating ? "Validating..." : "Update Key")

                    if !isValidating && !showSuccess {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(DesignSystem.Typography.caption)
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSubmit)
            .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: - Computed Properties

    /// Whether the form can be submitted
    private var canSubmit: Bool {
        let trimmed = newKeyValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return APIKey.isValidKeyFormat(trimmed) && !isValidating && !showSuccess
    }

    /// Border color for key input field
    private var borderColor: Color {
        if validationError != nil {
            return DesignSystem.Colors.error.opacity(0.5)
        } else if showSuccess {
            return DesignSystem.Colors.success.opacity(0.5)
        } else if isKeyFieldFocused {
            return DesignSystem.Colors.accent.opacity(0.3)
        } else {
            return Color.clear
        }
    }

    // MARK: - Actions

    /// Attempts to update the API key
    private func attemptUpdate() {
        guard canSubmit else { return }

        let sanitizedKey = newKeyValue.trimmingCharacters(in: .whitespacesAndNewlines)

        // Final format check
        guard APIKey.isValidKeyFormat(sanitizedKey) else {
            validationError = "Invalid API key format. DeepL API keys should be 36+ characters."
            return
        }

        validationError = nil
        isValidating = true

        Task { @MainActor in
            do {
                try await appState.updateAPIKeyValue(apiKey, newKeyValue: sanitizedKey)

                // Get updated tier info
                if let updatedKey = appState.apiKeys.first(where: { $0.id == apiKey.id }) {
                    detectedTier = updatedKey.isFreeAPI ? "Free" : "Pro"
                }

                // Show success state
                withAnimation(DesignSystem.Animation.spring) {
                    showSuccess = true
                    isValidating = false
                }

                // Clear sensitive input
                newKeyValue = ""

                // Wait briefly to show success feedback
                try? await Task.sleep(for: .milliseconds(800))

                // Dismiss sheet
                dismiss()

            } catch let error as APIError {
                isValidating = false

                switch error {
                case .authenticationFailed:
                    validationError = "Authentication failed. Please check your API key is correct."

                case .badRequest(let message):
                    validationError = message

                case .quotaExceeded:
                    validationError = "This API key has exceeded its quota. Try a different key."

                case .networkError:
                    validationError = "Network error. Please check your internet connection."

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

                case .noAPIKeyConfigured:
                    validationError = "No API key configured."
                }

            } catch {
                isValidating = false
                validationError = "An unexpected error occurred: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Previews

#Preview("Update API Key Sheet") {
    UpdateAPIKeySheet(
        apiKey: APIKey(label: "My DeepL Key", isFreeAPI: true, isActive: true)
    )
    .frame(width: 480, height: 450)
    .environmentObject(AppState.shared)
}
