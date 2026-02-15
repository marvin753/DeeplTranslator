import SwiftUI

/// Toast notification that slides in from top
///
/// A non-intrusive notification component that appears temporarily to provide
/// feedback to users. The toast slides in from the top with a spring animation
/// and can be dismissed by tapping.
///
/// **Design Pattern:**
/// - Uses glass morphism for modern macOS aesthetic
/// - Color-coded by type (info, success, warning, error)
/// - Auto-assigns icons based on type
/// - Dismissible via tap gesture
///
/// **Usage Example:**
/// ```swift
/// @State private var toastMessage: String? = nil
///
/// ToastContainer(message: $toastMessage) {
///     // Your main content
/// }
///
/// // Show toast
/// toastMessage = "Translation successful"
/// ```
struct ToastView: View {
    // MARK: - Properties

    /// The message to display in the toast
    let message: String

    /// Optional SF Symbol icon (overrides type default)
    var icon: String?

    /// Type of toast determining color and default icon
    var type: ToastType

    /// Callback when toast is dismissed
    var onDismiss: (() -> Void)?

    // MARK: - Body

    var body: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Icon
            Image(systemName: icon ?? type.iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(type.color)

            // Message
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)

            Spacer(minLength: DesignSystem.Spacing.sm)

            // Dismiss button
            Button(action: {
                onDismiss?()
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss notification")
        }
        .padding(.horizontal, DesignSystem.Spacing.md)
        .padding(.vertical, DesignSystem.Spacing.sm)
        .background {
            RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                        .strokeBorder(type.color.opacity(0.3), lineWidth: 1)
                }
                .shadow(
                    color: Color.black.opacity(0.1),
                    radius: 12,
                    x: 0,
                    y: 4
                )
        }
        // Tap to dismiss
        .contentShape(Rectangle())
        .onTapGesture {
            onDismiss?()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(type.rawValue): \(message)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to dismiss")
    }
}

// MARK: - Toast Type

extension ToastView {
    /// Types of toast notifications with associated colors and icons
    enum ToastType: String {
        case info
        case success
        case warning
        case error

        /// Default SF Symbol for each type
        var iconName: String {
            switch self {
            case .info:
                return "info.circle.fill"
            case .success:
                return "checkmark.circle.fill"
            case .warning:
                return "exclamationmark.triangle.fill"
            case .error:
                return "xmark.circle.fill"
            }
        }

        /// Color associated with the toast type
        var color: Color {
            switch self {
            case .info:
                return .blue
            case .success:
                return DesignSystem.Colors.success
            case .warning:
                return DesignSystem.Colors.warning
            case .error:
                return DesignSystem.Colors.error
            }
        }
    }
}

// MARK: - Toast Container

/// Toast container that manages showing/hiding toast notifications
///
/// Wraps your main content and displays toast notifications when a message is provided.
/// The toast slides in from the top with a spring animation and automatically
/// positions itself with safe area insets.
///
/// **Auto-dismiss Pattern:**
/// ```swift
/// @State private var toastMessage: String? = nil
///
/// // Show toast with auto-dismiss
/// toastMessage = "Saved successfully"
/// DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
///     toastMessage = nil
/// }
/// ```
struct ToastContainer<Content: View>: View {
    // MARK: - Properties

    /// Binding to the toast message (nil hides toast)
    @Binding var message: String?

    /// Optional toast type (defaults to .info)
    var type: ToastView.ToastType = .info

    /// Optional custom icon
    var icon: String? = nil

    /// The main content to display
    let content: Content

    // MARK: - State

    /// Tracks if toast is currently visible for animation
    @State private var isShowing = false

    // MARK: - Initialization

    init(
        message: Binding<String?>,
        type: ToastView.ToastType = .info,
        icon: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self._message = message
        self.type = type
        self.icon = icon
        self.content = content()
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            // Main content
            content

            // Toast overlay
            if let message = message {
                ToastView(
                    message: message,
                    icon: icon,
                    type: type,
                    onDismiss: dismissToast
                )
                .frame(maxWidth: 500)
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.md)
                // Slide animation
                .offset(y: isShowing ? 0 : -100)
                .opacity(isShowing ? 1 : 0)
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                ))
                .zIndex(999)
            }
        }
        .onChange(of: message) { oldValue, newValue in
            // Animate in when message appears
            if newValue != nil {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    isShowing = true
                }
            } else {
                // Animate out when message is cleared
                withAnimation(.easeOut(duration: 0.2)) {
                    isShowing = false
                }
            }
        }
    }

    // MARK: - Methods

    /// Dismisses the toast with animation
    private func dismissToast() {
        withAnimation(.easeOut(duration: 0.2)) {
            message = nil
            isShowing = false
        }
    }
}

// MARK: - Previews

#Preview("Toast Types") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        ToastView(
            message: "This is an informational message",
            type: .info
        ) {}

        ToastView(
            message: "Translation completed successfully",
            type: .success
        ) {}

        ToastView(
            message: "Approaching character limit",
            type: .warning
        ) {}

        ToastView(
            message: "Translation failed. Please try again.",
            type: .error
        ) {}
    }
    .padding()
    .frame(width: 500)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Custom Icons") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        ToastView(
            message: "Language detected automatically",
            icon: "wand.and.stars",
            type: .info
        ) {}

        ToastView(
            message: "Saved to history",
            icon: "bookmark.fill",
            type: .success
        ) {}

        ToastView(
            message: "Network connection slow",
            icon: "wifi.exclamationmark",
            type: .warning
        ) {}
    }
    .padding()
    .frame(width: 500)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Interactive Container") {
    struct InteractivePreview: View {
        @State private var toastMessage: String? = nil
        @State private var toastType: ToastView.ToastType = .info

        var body: some View {
            ToastContainer(message: $toastMessage, type: toastType) {
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Text("Toast Container Demo")
                        .font(.title2)

                    VStack(spacing: DesignSystem.Spacing.sm) {
                        Button("Show Info") {
                            toastType = .info
                            toastMessage = "This is an informational message"
                            autoHide()
                        }

                        Button("Show Success") {
                            toastType = .success
                            toastMessage = "Translation completed successfully!"
                            autoHide()
                        }

                        Button("Show Warning") {
                            toastType = .warning
                            toastMessage = "You are approaching your character limit"
                            autoHide()
                        }

                        Button("Show Error") {
                            toastType = .error
                            toastMessage = "Failed to connect to DeepL API"
                            autoHide()
                        }
                    }
                }
                .padding()
            }
        }

        func autoHide() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                toastMessage = nil
            }
        }
    }

    return InteractivePreview()
        .frame(width: 600, height: 400)
}

#Preview("Long Messages") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        ToastView(
            message: "This is a very long message that will wrap to multiple lines to show how the toast handles longer content gracefully",
            type: .info
        ) {}

        ToastView(
            message: "Translation completed",
            type: .success
        ) {}
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Dark Mode") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        ToastView(
            message: "Dark mode toast notification",
            type: .info
        ) {}

        ToastView(
            message: "Success in dark mode",
            type: .success
        ) {}

        ToastView(
            message: "Warning in dark mode",
            type: .warning
        ) {}

        ToastView(
            message: "Error in dark mode",
            type: .error
        ) {}
    }
    .padding()
    .frame(width: 500)
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.dark)
}
