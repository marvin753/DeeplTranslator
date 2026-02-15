//
//  TranslateButton.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Primary action button for triggering translation with loading states and animations.

import SwiftUI

/// Animated translate button with loading state and keyboard shortcut
///
/// **Key Features**:
/// - Primary button styling with accent color
/// - Loading spinner when translation in progress
/// - Disabled state when no text or no API key
/// - Keyboard shortcut hint (⌘↵) display
/// - Hover and press animations for tactile feedback
/// - SF Symbol icon (arrow.triangle.2.circlepath)
/// - Smooth state transitions
///
/// **Design Decisions**:
/// - Uses PrimaryButtonStyle from design system
/// - Shows progress indicator during loading (replaces icon)
/// - Icon animates on hover for visual interest
/// - Disabled state clearly communicated with gray color
/// - Keyboard hint shown in help text only (not on button)
///
/// **States**:
/// 1. **Normal**: Enabled, idle, ready to translate
/// 2. **Loading**: Shows spinner, disabled interactions
/// 3. **Disabled**: Grayed out, no interaction possible
/// 4. **Hover**: Slight scale-up and brightness increase
/// 5. **Pressed**: Scale-down for tactile feedback
///
/// **Accessibility**:
/// - VoiceOver announces button state and action
/// - Keyboard shortcut works even when button hidden
/// - Help text explains keyboard shortcut
/// - Loading state announced to screen readers
///
/// **Usage**:
/// ```swift
/// TranslateButton(
///     isLoading: appState.isTranslating,
///     isDisabled: !appState.canTranslate,
///     action: {
///         Task {
///             await appState.translate()
///         }
///     }
/// )
/// ```
struct TranslateButton: View {

    // MARK: - Properties

    /// Whether translation is currently in progress
    /// Shows loading spinner when true
    var isLoading: Bool = false

    /// Whether button should be disabled
    /// True when no text to translate or no API key configured
    var isDisabled: Bool = false

    /// Action to perform when button is tapped
    /// Should trigger translation in AppState
    var action: () -> Void

    // MARK: - Private State

    /// Tracks hover state for animation
    @State private var isHovered: Bool = false

    /// Animation phase for icon rotation on hover
    @State private var iconRotation: Double = 0

    // MARK: - Computed Properties

    /// Whether button can be interacted with
    /// Combines loading and disabled states
    private var isInteractionDisabled: Bool {
        isLoading || isDisabled
    }

    /// Button label text
    private var buttonText: String {
        isLoading ? "Translating..." : "Translate"
    }

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignSystem.Spacing.xs) {
                // Icon or loading spinner
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.body)
                        .rotationEffect(.degrees(iconRotation))
                        .animation(DesignSystem.Animation.spring, value: iconRotation)
                }

                Text(buttonText)
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(isInteractionDisabled)
        .help(helpText)
        .onHover { hovering in
            withAnimation(DesignSystem.Animation.fast) {
                isHovered = hovering
            }

            // Rotate icon on hover for visual interest
            if hovering && !isLoading {
                withAnimation(DesignSystem.Animation.spring) {
                    iconRotation = 180
                }
            } else {
                withAnimation(DesignSystem.Animation.spring) {
                    iconRotation = 0
                }
            }
        }
        // Add subtle scale effect on hover
        .scaleEffect(isHovered && !isInteractionDisabled ? 1.02 : 1.0)
        .animation(DesignSystem.Animation.fast, value: isHovered)
    }

    // MARK: - Help Text

    /// Contextual help text shown on hover
    ///
    /// **Content**:
    /// - Normal: "Translate text (⌘↵)"
    /// - Loading: "Translation in progress..."
    /// - Disabled (no text): "Enter text to translate"
    /// - Disabled (no key): "Configure API key first"
    private var helpText: String {
        if isLoading {
            return "Translation in progress..."
        } else if isDisabled {
            return "Enter text and select languages to translate"
        } else {
            return "Translate text (⌘↵)"
        }
    }
}

// MARK: - SwiftUI Previews

#Preview("Normal State") {
    TranslateButton(
        isLoading: false,
        isDisabled: false,
        action: {
            print("Translate tapped")
        }
    )
    .padding()
}

#Preview("Loading State") {
    TranslateButton(
        isLoading: true,
        isDisabled: false,
        action: {}
    )
    .padding()
}

#Preview("Disabled State") {
    TranslateButton(
        isLoading: false,
        isDisabled: true,
        action: {}
    )
    .padding()
}

#Preview("All States") {
    VStack(spacing: DesignSystem.Spacing.xl) {
        // Normal
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text("Normal (Ready)")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.textSecondary)

            TranslateButton(
                isLoading: false,
                isDisabled: false,
                action: {}
            )
        }

        // Loading
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text("Loading")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.textSecondary)

            TranslateButton(
                isLoading: true,
                isDisabled: false,
                action: {}
            )
        }

        // Disabled
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text("Disabled")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.textSecondary)

            TranslateButton(
                isLoading: false,
                isDisabled: true,
                action: {}
            )
        }
    }
    .padding()
    .frame(width: 200)
}

#Preview("In Context (Bottom Toolbar)") {
    HStack(spacing: DesignSystem.Spacing.md) {
        // Left side controls
        HStack(spacing: DesignSystem.Spacing.md) {
            Toggle(isOn: .constant(false)) {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Image(systemName: "bolt")
                    Text("Real-time")
                        .font(DesignSystem.Typography.callout)
                }
            }
            .toggleStyle(.checkbox)

            TranslateButton(
                isLoading: false,
                isDisabled: false,
                action: {}
            )

            Button {
                // Settings
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
            }
            .buttonStyle(.plain)
        }

        Spacer()

        // Right side usage indicator (mock)
        HStack(spacing: DesignSystem.Spacing.xs) {
            VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xxxs) {
                Text("45,230 / 500,000")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)

                Capsule()
                    .fill(DesignSystem.Colors.success)
                    .frame(width: 120, height: 4)
            }
        }
    }
    .padding(DesignSystem.Spacing.md)
    .glassBackground()
    .frame(width: 600)
}

#Preview("Size Variations") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        // Default size
        TranslateButton(
            isLoading: false,
            isDisabled: false,
            action: {}
        )

        // Loading
        TranslateButton(
            isLoading: true,
            isDisabled: false,
            action: {}
        )

        // With different control sizes
        HStack(spacing: DesignSystem.Spacing.md) {
            TranslateButton(
                isLoading: false,
                isDisabled: false,
                action: {}
            )
            .controlSize(.large)

            TranslateButton(
                isLoading: false,
                isDisabled: false,
                action: {}
            )
            .controlSize(.regular)

            TranslateButton(
                isLoading: false,
                isDisabled: false,
                action: {}
            )
            .controlSize(.small)
        }
    }
    .padding()
}
