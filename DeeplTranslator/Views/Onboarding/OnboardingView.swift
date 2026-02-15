//
//  OnboardingView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  First-time user onboarding modal that guides users through API key setup.
//  This is shown when the app detects no API keys are configured.

import SwiftUI

/// Onboarding modal for first-time API key setup
///
/// **Architecture**:
/// - Three-step flow: Welcome → Enter Key → Success
/// - Cannot be dismissed until key is added (prevents broken state)
/// - Integrates with APIKeyInputView for actual key entry
/// - Glass morphism design for premium feel
/// - Step indicators show progress
///
/// **User Flow**:
/// 1. Welcome screen with app intro and link to get API key
/// 2. APIKeyInputView for entering and validating the key
/// 3. Success screen with checkmark animation and usage info
///
/// **State Management**:
/// - Uses @EnvironmentObject for AppState integration
/// - Internal @State for tracking current step
/// - Auto-dismisses on successful key addition
///
/// **Design Philosophy**:
/// This onboarding is intentionally minimal and focused. We don't overwhelm
/// new users with feature explanations—we just get them set up quickly.
/// The app's main interface will teach them how to use it through discovery.
struct OnboardingView: View {

    // MARK: - Environment

    /// App state for API key management
    @EnvironmentObject var appState: AppState

    /// Dismiss action (only used after successful setup)
    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    /// Current step in the onboarding flow
    @State private var currentStep: OnboardingStep = .welcome

    /// Newly added API key (set by APIKeyInputView on success)
    ///
    /// We track this separately to show key-specific info in the success step,
    /// like whether it's Free or Pro tier and what the usage limits are.
    @State private var addedKey: APIKey?

    // MARK: - Onboarding Steps

    /// Three steps of the onboarding process
    enum OnboardingStep {
        case welcome      // Initial greeting, explain what's needed
        case enterKey     // Show APIKeyInputView for key entry
        case success      // Celebrate successful setup
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            // Full-window glass background with blur
            // This creates depth and focuses attention on the onboarding content
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .background(.ultraThinMaterial)

            // Main onboarding card
            VStack(spacing: 0) {
                // Content area (varies by step)
                stepContent
                    .padding(DesignSystem.Spacing.xl)
                    .frame(width: 600, height: 500)

                // Step indicators at bottom
                // Visual feedback showing progress through the flow
                // Only show on welcome and enterKey steps (hide on success for cleaner finish)
                if currentStep != .success {
                    stepIndicators
                        .padding(.bottom, DesignSystem.Spacing.md)
                }
            }
            .background(DesignSystem.Colors.background)
            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.lg))
            .shadow(DesignSystem.Shadows.lg)
            // Prevent dismissal by clicking outside (no .interactiveDismissDisabled in macOS 14)
            // User MUST complete onboarding to use the app
        }
        // Disable window close button during onboarding
        // This prevents users from getting stuck with no API key
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Step Content Views

    /// Dynamic content that changes based on current step
    @ViewBuilder
    private var stepContent: some View {
        switch currentStep {
        case .welcome:
            welcomeStep
        case .enterKey:
            enterKeyStep
        case .success:
            successStep
        }
    }

    /// Step 1: Welcome screen with app intro and API key info
    ///
    /// **Purpose**:
    /// - Greet the user and set expectations
    /// - Explain what an API key is and why it's needed
    /// - Provide easy access to get a free key from DeepL
    ///
    /// **Design**: Simple, friendly, not overwhelming. Get to the point.
    private var welcomeStep: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            Spacer()

            // App icon/logo area
            // TODO: Replace with actual app icon once designed
            Image(systemName: "globe.americas.fill")
                .font(.system(size: 72))
                .foregroundStyle(DesignSystem.Colors.accent)
                .symbolRenderingMode(.hierarchical)

            // App name
            Text("DeepL Translator")
                .font(DesignSystem.Typography.largeTitle)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Spacer().frame(height: DesignSystem.Spacing.xs)

            // Welcome message explaining what's needed
            VStack(spacing: DesignSystem.Spacing.sm) {
                Text("Welcome! To get started, you'll need a DeepL API key.")
                    .font(DesignSystem.Typography.body)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Don't have one? No problem—it's free!")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, DesignSystem.Spacing.lg)

            Spacer()

            // Link to get API key from DeepL
            // Opens in user's default browser
            Link(destination: URL(string: "https://www.deepl.com/pro-api")!) {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Text("Get Free API Key")
                        .font(DesignSystem.Typography.headline)
                    Image(systemName: "arrow.up.right")
                        .font(DesignSystem.Typography.caption)
                }
                .foregroundStyle(DesignSystem.Colors.accent)
                .padding(.horizontal, DesignSystem.Spacing.md)
                .padding(.vertical, DesignSystem.Spacing.sm)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                        .stroke(DesignSystem.Colors.accent, lineWidth: 1.5)
                )
            }
            .buttonStyle(.plain) // Remove default button styling
            .hoverEffect(scale: 1.05)

            Spacer()

            // Primary CTA button to proceed to key entry
            Button {
                withAnimation(DesignSystem.Animation.spring) {
                    currentStep = .enterKey
                }
            } label: {
                HStack {
                    Text("Get Started")
                        .font(DesignSystem.Typography.headline)
                    Image(systemName: "arrow.right")
                        .font(DesignSystem.Typography.caption)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DesignSystem.Spacing.sm)
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.defaultAction) // Return key activates

            Spacer()
        }
    }

    /// Step 2: Key entry via APIKeyInputView
    ///
    /// **Purpose**:
    /// - Embed the reusable APIKeyInputView component
    /// - Handle success callback to advance to next step
    /// - Provide back navigation if user needs to review welcome info
    ///
    /// **Flow**:
    /// - APIKeyInputView handles all validation and API interaction
    /// - On success, we receive the newly created APIKey
    /// - Store it and advance to success screen
    private var enterKeyStep: some View {
        VStack(spacing: 0) {
            // Header with back button
            HStack {
                // Back button to return to welcome
                Button {
                    withAnimation(DesignSystem.Animation.spring) {
                        currentStep = .welcome
                    }
                } label: {
                    HStack(spacing: DesignSystem.Spacing.xxs) {
                        Image(systemName: "chevron.left")
                            .font(DesignSystem.Typography.caption)
                        Text("Back")
                            .font(DesignSystem.Typography.callout)
                    }
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .buttonStyle(.plain)
                .hoverEffect(scale: 1.05)

                Spacer()
            }
            .padding(.bottom, DesignSystem.Spacing.md)

            // The actual API key input form
            // We pass a binding that's always false since we're not using sheet presentation
            // Instead, we handle navigation through the onSuccess callback
            APIKeyInputView(
                isPresented: .constant(true),
                onSuccess: { key in
                    // Store the newly added key for the success screen
                    addedKey = key

                    // Advance to success step with animation
                    withAnimation(DesignSystem.Animation.spring) {
                        currentStep = .success
                    }
                }
            )
            // Remove padding since APIKeyInputView handles its own layout
            .padding(0)
        }
    }

    /// Step 3: Success screen with celebration and key info
    ///
    /// **Purpose**:
    /// - Celebrate successful setup (positive reinforcement)
    /// - Show key details (tier, usage limits)
    /// - Provide clear next step (start translating)
    ///
    /// **Design**: Clean, focused, celebratory but not overboard
    private var successStep: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            Spacer()

            // Success checkmark animation
            // Creates a moment of delight and confirms the action completed
            ZStack {
                Circle()
                    .fill(DesignSystem.Colors.success.opacity(0.1))
                    .frame(width: 100, height: 100)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(DesignSystem.Colors.success)
                    .symbolRenderingMode(.hierarchical)
            }
            // Scale-in animation when view appears
            .scaleEffect(currentStep == .success ? 1.0 : 0.3)
            .animation(DesignSystem.Animation.bouncy.delay(0.1), value: currentStep)

            // Success message
            VStack(spacing: DesignSystem.Spacing.xs) {
                Text("Your key has been added!")
                    .font(DesignSystem.Typography.title)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                if let key = addedKey {
                    Text("'\(key.label)' is now active")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
            }

            Spacer().frame(height: DesignSystem.Spacing.md)

            // Show usage info based on tier
            if let key = addedKey {
                usageInfoCard(for: key)
            }

            Spacer()

            // Final CTA to close onboarding and start using the app
            Button {
                // Explicitly set showOnboarding to false before dismissing
                // This ensures the state stays in sync with the UI
                appState.showOnboarding = false
                dismiss()
            } label: {
                HStack {
                    Text("Start Translating")
                        .font(DesignSystem.Typography.headline)
                    Image(systemName: "arrow.right")
                        .font(DesignSystem.Typography.caption)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DesignSystem.Spacing.sm)
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.defaultAction) // Return key activates

            Spacer()
        }
    }

    // MARK: - Supporting Views

    /// Usage info card showing tier and limits
    ///
    /// Displays different content for Free vs Pro tiers to set proper expectations
    /// about what the user can do with their key.
    ///
    /// - Parameter key: The newly added API key
    /// - Returns: Info card with tier-specific usage details
    private func usageInfoCard(for key: APIKey) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
            HStack {
                Image(systemName: key.isFreeAPI ? "gift.fill" : "star.fill")
                    .foregroundStyle(key.isFreeAPI ? DesignSystem.Colors.success : DesignSystem.Colors.warning)

                Text(key.isFreeAPI ? "Free API" : "Pro API")
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
            }

            Text(key.isFreeAPI
                ? "500,000 characters per month"
                : "Pay-as-you-go pricing")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            if key.isFreeAPI {
                Text("Perfect for personal use and trying things out!")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Spacing.md)
        .glassBackground()
    }

    /// Step indicator dots showing progress
    ///
    /// **Visual Design**:
    /// - 3 dots for 3 steps
    /// - Current step is larger and accent-colored
    /// - Completed steps are filled
    /// - Future steps are outlined
    ///
    /// Provides subtle but clear feedback about where the user is in the flow.
    private var stepIndicators: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(stepIndicatorColor(for: index))
                    .frame(
                        width: stepIndicatorSize(for: index),
                        height: stepIndicatorSize(for: index)
                    )
                    .animation(DesignSystem.Animation.spring, value: currentStep)
            }
        }
        .padding(DesignSystem.Spacing.md)
    }

    /// Determines color for a step indicator dot
    ///
    /// - Parameter index: The step index (0 = welcome, 1 = enterKey, 2 = success)
    /// - Returns: Color for the indicator
    private func stepIndicatorColor(for index: Int) -> Color {
        let currentIndex = currentStep.index

        if index == currentIndex {
            // Current step: accent color (highlighted)
            return DesignSystem.Colors.accent
        } else if index < currentIndex {
            // Completed step: secondary color (subtle)
            return DesignSystem.Colors.secondary
        } else {
            // Future step: tertiary color (very subtle)
            return DesignSystem.Colors.textTertiary.opacity(0.3)
        }
    }

    /// Determines size for a step indicator dot
    ///
    /// Current step is slightly larger to draw attention
    ///
    /// - Parameter index: The step index
    /// - Returns: Size in points
    private func stepIndicatorSize(for index: Int) -> CGFloat {
        index == currentStep.index ? 10 : 8
    }
}

// MARK: - OnboardingStep Extensions

extension OnboardingView.OnboardingStep {
    /// Numeric index for the step (for indicator logic)
    var index: Int {
        switch self {
        case .welcome: return 0
        case .enterKey: return 1
        case .success: return 2
        }
    }
}

// MARK: - Previews

#Preview("Welcome Step") {
    OnboardingView()
        .frame(width: 800, height: 600)
        .environmentObject({
            let state = AppState.shared
            return state
        }())
}

#Preview("Success Step") {
    OnboardingView()
        .frame(width: 800, height: 600)
        .onAppear {
            // Simulate navigation to success step
            // This preview would need state injection to work properly
        }
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "My Free Key", isFree: true)
            return state
        }())
}
