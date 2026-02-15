import SwiftUI

/// Animated button with hover effects and customizable style
///
/// This button provides a premium interaction experience with:
/// - Smooth hover and press animations
/// - Multiple visual styles (primary, secondary, glass, destructive)
/// - Loading state with integrated ProgressView
/// - Disabled state with reduced opacity
/// - Optional icon support using SF Symbols
///
/// **Animation Details:**
/// - Hover: Scales to 1.02x with smooth ease-in-out
/// - Press: Scales to 0.97x with quick spring animation
/// - State transitions use spring physics for natural feel
///
/// **Usage Example:**
/// ```swift
/// AnimatedButton(
///     title: "Translate",
///     icon: "arrow.right.circle.fill",
///     style: .primary
/// ) {
///     performTranslation()
/// }
/// ```
struct AnimatedButton: View {
    // MARK: - Properties

    /// Button text label
    let title: String

    /// Optional SF Symbol icon name
    let icon: String?

    /// Visual style of the button
    let style: AnimatedButtonStyle

    /// Action to perform on button tap
    let action: () -> Void

    /// Shows loading spinner instead of content
    var isLoading: Bool = false

    /// Disables interaction and reduces opacity
    var isDisabled: Bool = false

    // MARK: - State

    /// Tracks if mouse is hovering over button
    @State private var isHovering = false

    /// Tracks if button is currently pressed
    @State private var isPressed = false

    // MARK: - Computed Properties

    /// Scale factor based on hover and press states
    private var scale: CGFloat {
        if isPressed {
            return 0.97
        } else if isHovering {
            return 1.02
        }
        return 1.0
    }

    /// Opacity based on disabled state
    private var opacity: Double {
        if isDisabled || isLoading {
            return 0.6
        } else if isPressed {
            return 0.9
        }
        return 1.0
    }

    // MARK: - Body

    var body: some View {
        Button(action: handleTap) {
            HStack(spacing: DesignSystem.Spacing.sm) {
                if isLoading {
                    // Show loading spinner
                    ProgressView()
                        .controlSize(.small)
                        .tint(style.foregroundColor)
                } else {
                    // Show icon if provided
                    if let icon = icon {
                        Image(systemName: icon)
                            .font(.system(size: 14, weight: .semibold))
                    }

                    // Button title
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .foregroundStyle(style.foregroundColor)
            .padding(.horizontal, DesignSystem.Spacing.md)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background {
                style.background
            }
            .overlay {
                style.overlay
            }
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isLoading)
        .scaleEffect(scale)
        .opacity(opacity)
        // Hover animation (macOS only)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
        // Press animation
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        withAnimation(.spring(response: 0.1, dampingFraction: 0.6)) {
                            isPressed = true
                        }
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        isPressed = false
                    }
                }
        )
        .accessibilityLabel(title)
        .accessibilityAddTraits(isDisabled ? [.isButton] : [.isButton])
        .accessibilityHint(isLoading ? "Loading" : "")
    }

    // MARK: - Methods

    /// Handles button tap with haptic feedback
    private func handleTap() {
        guard !isDisabled && !isLoading else { return }

        // Provide subtle haptic feedback (macOS 10.15+)
        NSHapticFeedbackManager.defaultPerformer.perform(
            .alignment,
            performanceTime: .default
        )

        action()
    }
}

// MARK: - Button Style

extension AnimatedButton {
    /// Visual styles for the animated button
    enum AnimatedButtonStyle {
        case primary
        case secondary
        case glass
        case destructive

        /// Foreground color for text and icons
        var foregroundColor: Color {
            switch self {
            case .primary:
                return .white
            case .secondary:
                return DesignSystem.Colors.accent
            case .glass:
                return .primary
            case .destructive:
                return .white
            }
        }

        /// Background view based on style
        @ViewBuilder
        var background: some View {
            switch self {
            case .primary:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .fill(DesignSystem.Colors.accent)

            case .secondary:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .fill(Color.clear)

            case .glass:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .fill(.ultraThinMaterial)

            case .destructive:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .fill(DesignSystem.Colors.error)
            }
        }

        /// Overlay (borders, shadows) based on style
        @ViewBuilder
        var overlay: some View {
            switch self {
            case .primary:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)

            case .secondary:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .strokeBorder(DesignSystem.Colors.accent, lineWidth: 1.5)

            case .glass:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .strokeBorder(DesignSystem.Colors.glassBorder, lineWidth: 0.5)

            case .destructive:
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
            }
        }
    }
}

// MARK: - Previews

#Preview("Button Styles") {
    VStack(spacing: DesignSystem.Spacing.md) {
        AnimatedButton(
            title: "Primary Button",
            icon: "checkmark.circle.fill",
            style: .primary
        ) {
            print("Primary tapped")
        }

        AnimatedButton(
            title: "Secondary Button",
            icon: "arrow.right.circle",
            style: .secondary
        ) {
            print("Secondary tapped")
        }

        AnimatedButton(
            title: "Glass Button",
            icon: "sparkles",
            style: .glass
        ) {
            print("Glass tapped")
        }

        AnimatedButton(
            title: "Delete",
            icon: "trash",
            style: .destructive
        ) {
            print("Delete tapped")
        }
    }
    .padding()
    .frame(width: 300)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Button States") {
    VStack(spacing: DesignSystem.Spacing.md) {
        AnimatedButton(
            title: "Normal",
            icon: "hand.wave",
            style: .primary,
            action: {}
        )

        AnimatedButton(
            title: "Loading",
            icon: "arrow.right",
            style: .primary,
            action: {}
        )
        .overlay {
            AnimatedButton(
                title: "Loading",
                icon: "arrow.right",
                style: .primary,
                action: {},
                isLoading: true
            )
        }

        AnimatedButton(
            title: "Disabled",
            icon: "hand.raised",
            style: .primary,
            action: {},
            isDisabled: true
        )

        AnimatedButton(
            title: "No Icon",
            icon: nil,
            style: .secondary,
            action: {}
        )
    }
    .padding()
    .frame(width: 300)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Interactive") {
    struct InteractivePreview: View {
        @State private var isLoading = false
        @State private var count = 0

        var body: some View {
            VStack(spacing: DesignSystem.Spacing.lg) {
                Text("Count: \(count)")
                    .font(.title2)
                    .monospacedDigit()

                AnimatedButton(
                    title: "Increment",
                    icon: "plus.circle.fill",
                    style: .primary,
                    action: {
                        count += 1
                    },
                    isLoading: isLoading
                )

                AnimatedButton(
                    title: "Simulate Loading",
                    icon: "clock",
                    style: .glass
                ) {
                    isLoading = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        isLoading = false
                    }
                }

                AnimatedButton(
                    title: "Reset",
                    icon: "arrow.counterclockwise",
                    style: .secondary
                ) {
                    count = 0
                }
            }
            .padding()
            .frame(width: 300)
        }
    }

    return InteractivePreview()
}

#Preview("Dark Mode") {
    VStack(spacing: DesignSystem.Spacing.md) {
        AnimatedButton(
            title: "Primary",
            icon: "checkmark",
            style: .primary,
            action: {}
        )

        AnimatedButton(
            title: "Secondary",
            icon: "arrow.right",
            style: .secondary,
            action: {}
        )

        AnimatedButton(
            title: "Glass",
            icon: "sparkles",
            style: .glass,
            action: {}
        )

        AnimatedButton(
            title: "Destructive",
            icon: "trash",
            style: .destructive,
            action: {}
        )
    }
    .padding()
    .frame(width: 300)
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.dark)
}
