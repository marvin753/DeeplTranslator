import SwiftUI

/// Glass morphism background with configurable blur and border
///
/// This component provides a modern glass effect using Apple's Material API.
/// It creates the illusion of frosted glass with subtle borders and optional shadows.
///
/// **Design Philosophy:**
/// - Uses native `.ultraThinMaterial` for authentic macOS appearance
/// - Subtle borders enhance depth perception
/// - Optional shadows for elevation hierarchy
/// - Fully customizable for different contexts
///
/// **Usage Example:**
/// ```swift
/// GlassBackground {
///     VStack {
///         Text("Content")
///     }
///     .padding()
/// }
/// ```
struct GlassBackground<Content: View>: View {
    // MARK: - Properties

    /// The content to be displayed with glass background
    let content: Content

    /// Corner radius for the glass container
    var cornerRadius: CGFloat

    /// Material type for the blur effect
    /// - `.ultraThinMaterial`: Subtle blur (default)
    /// - `.thinMaterial`: More prominent blur
    /// - `.regularMaterial`: Strong blur
    var material: Material

    /// Color for the glass border
    var borderColor: Color

    /// Width of the glass border stroke
    var borderWidth: CGFloat

    /// Optional shadow configuration
    var shadowStyle: DesignSystem.Shadow?

    // MARK: - Initialization

    /// Creates a glass background with content
    /// - Parameters:
    ///   - cornerRadius: Radius for rounded corners (default: 12)
    ///   - material: Blur material type (default: .regularMaterial for better contrast)
    ///   - borderColor: Border color (default: glassBorder from DesignSystem)
    ///   - borderWidth: Border stroke width (default: 1 for visibility)
    ///   - shadowStyle: Optional shadow configuration
    ///   - content: The content to display
    init(
        cornerRadius: CGFloat = DesignSystem.CornerRadius.md,
        material: Material = .regularMaterial,
        borderColor: Color = DesignSystem.Colors.glassBorder,
        borderWidth: CGFloat = 1,
        shadowStyle: DesignSystem.Shadow? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.material = material
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.shadowStyle = shadowStyle
        self.content = content()
    }

    // MARK: - Body

    var body: some View {
        content
            .background {
                // Glass effect with material blur
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(material)
                    .overlay {
                        // Subtle border enhances glass illusion
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(borderColor, lineWidth: borderWidth)
                    }
                    // Apply shadow if provided
                    .modifier(ConditionalShadow(shadow: shadowStyle))
            }
    }
}

// MARK: - Supporting Views

/// Conditionally applies a shadow based on DesignSystem.Shadow configuration
private struct ConditionalShadow: ViewModifier {
    let shadow: DesignSystem.Shadow?

    func body(content: Content) -> some View {
        if let shadow = shadow {
            content
                .shadow(
                    color: shadow.color,
                    radius: shadow.radius,
                    x: shadow.x,
                    y: shadow.y
                )
        } else {
            content
        }
    }
}

// MARK: - View Extensions

extension View {
    /// Wraps the view in a glass card with rounded corners
    /// - Parameter cornerRadius: Corner radius for the card (default: 12)
    /// - Returns: View with glass background applied
    ///
    /// **Convenience wrapper for common glass card pattern:**
    /// ```swift
    /// Text("Hello")
    ///     .padding()
    ///     .glassCard()
    /// ```
    func glassCard(
        cornerRadius: CGFloat = DesignSystem.CornerRadius.md,
        shadowStyle: DesignSystem.Shadow? = DesignSystem.Shadows.sm
    ) -> some View {
        GlassBackground(cornerRadius: cornerRadius, shadowStyle: shadowStyle) {
            self
        }
    }
}

// MARK: - Previews

#Preview("Glass Variants") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        // Ultra thin material (subtle)
        GlassBackground(material: .ultraThinMaterial) {
            VStack {
                Text("Ultra Thin Material")
                    .font(.headline)
                Text("Subtle glass effect")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }

        // Thin material (medium)
        GlassBackground(material: .thinMaterial) {
            VStack {
                Text("Thin Material")
                    .font(.headline)
                Text("Medium glass effect")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }

        // Regular material (strong)
        GlassBackground(material: .regularMaterial) {
            VStack {
                Text("Regular Material")
                    .font(.headline)
                Text("Strong glass effect")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
    .padding()
    .frame(width: 400)
    .background {
        // Gradient background to show glass effect
        LinearGradient(
            colors: [.blue, .purple],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

#Preview("With Shadows") {
    VStack(spacing: DesignSystem.Spacing.xl) {
        GlassBackground(shadowStyle: DesignSystem.Shadows.sm) {
            Text("Small Shadow")
                .padding()
        }

        GlassBackground(shadowStyle: DesignSystem.Shadows.md) {
            Text("Medium Shadow")
                .padding()
        }

        GlassBackground(shadowStyle: DesignSystem.Shadows.lg) {
            Text("Large Shadow")
                .padding()
        }
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Corner Radius Variants") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        GlassBackground(cornerRadius: 4) {
            Text("Small Radius (4)")
                .padding()
        }

        GlassBackground(cornerRadius: 12) {
            Text("Medium Radius (12)")
                .padding()
        }

        GlassBackground(cornerRadius: 20) {
            Text("Large Radius (20)")
                .padding()
        }
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Convenience Extension") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        Text("Simple Card")
            .padding()
            .glassCard()

        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("Success Message")
        }
        .padding()
        .glassCard(cornerRadius: 16)

        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
            Text("Complex Content")
                .font(.headline)
            Text("Glass cards can contain any content")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .glassCard()
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Dark Mode") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        GlassBackground {
            VStack {
                Text("Dark Mode Glass")
                    .font(.headline)
                Text("Adapts automatically")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }

        Text("Content")
            .padding()
            .glassCard()
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.dark)
}
