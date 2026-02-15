import SwiftUI

// MARK: - Design System

/// Centralized design system for consistent styling across the app
/// Provides colors, typography, spacing, shadows, and animations for a premium macOS experience
enum DesignSystem {

    // MARK: - Colors

    /// Color palette supporting light and dark mode
    enum Colors {
        // Primary brand colors
        /// Main accent color from app's asset catalog
        static let accent = Color.accentColor
        /// Primary foreground color (adapts to light/dark mode)
        static let primary = Color.primary
        /// Secondary foreground color for less prominent text
        static let secondary = Color.secondary

        // Semantic colors for user feedback
        /// Success state color (operations completed successfully)
        static let success = Color.green
        /// Warning state color (approaching limits, non-critical issues)
        static let warning = Color.orange
        /// Error state color (failures, critical issues)
        static let error = Color.red

        // Background colors (automatically adapt to dark mode)
        /// Main window background color from system
        static let background = Color(nsColor: .windowBackgroundColor)
        /// Secondary background for cards and containers
        static let secondaryBackground = Color(nsColor: .controlBackgroundColor)
        /// Tertiary background for text fields and input areas
        static let tertiaryBackground = Color(nsColor: .textBackgroundColor)

        // Text colors with semantic hierarchy
        /// Primary text color for main content
        static let textPrimary = Color.primary
        /// Secondary text color for supporting information
        static let textSecondary = Color.secondary
        /// Tertiary text color for subtle hints and metadata
        static let textTertiary = Color(nsColor: .tertiaryLabelColor)

        // Glass morphism effect colors for modern macOS look
        // Adaptive colors that work in both light and dark modes

        /// Semi-transparent background for glass effect
        /// - Light mode: Uses dark color for visibility on light backgrounds
        /// - Dark mode: Uses light color for visibility on dark backgrounds
        static let glassBackground = Color(nsColor: NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor.white.withAlphaComponent(0.1)
            } else {
                return NSColor.black.withAlphaComponent(0.06)
            }
        } ?? .separatorColor)

        /// Border color for glass containers
        /// - Light mode: Uses dark border for definition
        /// - Dark mode: Uses light border for definition
        static let glassBorder = Color(nsColor: NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor.white.withAlphaComponent(0.2)
            } else {
                return NSColor.black.withAlphaComponent(0.12)
            }
        } ?? .separatorColor)

        // Progress bar track colors
        /// Background for progress bar tracks - visible in both modes
        static let progressTrackBackground = Color(nsColor: .separatorColor).opacity(0.3)
        /// Border for progress bar tracks
        static let progressTrackBorder = Color(nsColor: .separatorColor)

        /// Subtle border for cards and containers
        static let subtleBorder = Color(nsColor: .separatorColor)

        // Dynamic colors based on usage percentage
        /// Returns appropriate color based on API usage percentage
        /// - Parameter percentage: Usage as decimal (0.0 to 1.0)
        /// - Returns: Error for ≥95%, warning for ≥80%, success otherwise
        static func usageColor(for percentage: Double) -> Color {
            if percentage >= 0.95 { return error }
            if percentage >= 0.8 { return warning }
            return success
        }
    }

    // MARK: - Typography

    /// Font styles following Apple's Human Interface Guidelines
    enum Typography {
        /// Large title for major headings (28pt, bold, rounded)
        static let largeTitle = Font.system(size: 28, weight: .bold, design: .rounded)
        /// Title for section headers (22pt, semibold, rounded)
        static let title = Font.system(size: 22, weight: .semibold, design: .rounded)
        /// Secondary title (18pt, semibold)
        static let title2 = Font.system(size: 18, weight: .semibold, design: .default)
        /// Headline for emphasized content (15pt, semibold)
        static let headline = Font.system(size: 15, weight: .semibold, design: .default)
        /// Body text for primary content (14pt, regular)
        static let body = Font.system(size: 14, weight: .regular, design: .default)
        /// Callout for secondary content (13pt, regular)
        static let callout = Font.system(size: 13, weight: .regular, design: .default)
        /// Caption for metadata and labels (11pt, regular)
        static let caption = Font.system(size: 11, weight: .regular, design: .default)
        /// Small caption for tiny labels (10pt, medium)
        static let caption2 = Font.system(size: 10, weight: .medium, design: .default)

        /// Monospace font for API keys and code (13pt, monospaced)
        static let monospace = Font.system(size: 13, weight: .regular, design: .monospaced)
    }

    // MARK: - Spacing

    /// Consistent spacing scale for layouts and padding
    enum Spacing {
        /// Extra extra extra small spacing (2pt) - for tight borders
        static let xxxs: CGFloat = 2
        /// Extra extra small spacing (4pt) - for minimal gaps
        static let xxs: CGFloat = 4
        /// Extra small spacing (8pt) - for compact layouts
        static let xs: CGFloat = 8
        /// Small spacing (12pt) - for buttons and small padding
        static let sm: CGFloat = 12
        /// Medium spacing (16pt) - default padding
        static let md: CGFloat = 16
        /// Large spacing (24pt) - between major sections
        static let lg: CGFloat = 24
        /// Extra large spacing (32pt) - for generous whitespace
        static let xl: CGFloat = 32
        /// Extra extra large spacing (48pt) - for major separations
        static let xxl: CGFloat = 48
        /// Extra extra extra large spacing (64pt) - for dramatic spacing
        static let xxxl: CGFloat = 64
    }

    // MARK: - Corner Radius

    /// Border radius values for rounded corners
    enum CornerRadius {
        /// Extra small radius (4pt) - subtle rounding
        static let xs: CGFloat = 4
        /// Small radius (8pt) - buttons and small cards
        static let sm: CGFloat = 8
        /// Medium radius (12pt) - default for cards
        static let md: CGFloat = 12
        /// Large radius (16pt) - prominent cards
        static let lg: CGFloat = 16
        /// Extra large radius (20pt) - very rounded elements
        static let xl: CGFloat = 20
        /// Fully rounded (pill shape)
        static let full: CGFloat = 9999
    }

    // MARK: - Shadows

    /// Predefined shadow configurations for depth
    enum Shadows {
        /// Small shadow for subtle elevation
        static let sm = Shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        /// Medium shadow for cards and containers
        static let md = Shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        /// Large shadow for modals and floating elements
        static let lg = Shadow(color: .black.opacity(0.15), radius: 16, x: 0, y: 8)
        /// Glow effect for focused or highlighted elements
        static let glow = Shadow(color: Color.accentColor.opacity(0.3), radius: 12, x: 0, y: 0)
    }

    // MARK: - Animation

    /// Predefined animation curves for smooth transitions
    enum Animation {
        /// Fast animation for immediate feedback (0.15s ease-in-out)
        static let fast: SwiftUI.Animation = .easeInOut(duration: 0.15)
        /// Normal animation for standard transitions (0.25s ease-in-out)
        static let normal: SwiftUI.Animation = .easeInOut(duration: 0.25)
        /// Slow animation for deliberate motion (0.4s ease-in-out)
        static let slow: SwiftUI.Animation = .easeInOut(duration: 0.4)
        /// Spring animation for natural bouncy motion
        static let spring: SwiftUI.Animation = .spring(response: 0.3, dampingFraction: 0.7)
        /// Bouncy spring for playful interactions
        static let bouncy: SwiftUI.Animation = .spring(response: 0.4, dampingFraction: 0.6)
    }

    // MARK: - Layout

    /// Layout constraints and measurements
    enum Layout {
        /// Minimum window width for optimal content display
        static let minWindowWidth: CGFloat = 700
        /// Minimum window height for comfortable use
        static let minWindowHeight: CGFloat = 500
        /// Fixed sidebar width for navigation
        static let sidebarWidth: CGFloat = 250
        /// Standard toolbar height
        static let toolbarHeight: CGFloat = 44
        /// Minimum height for text editors to prevent cramped layout
        /// Increased to 300pt to make text boxes the clear visual focus
        static let textEditorMinHeight: CGFloat = 300
    }

    // MARK: - Shadow Helper

    /// Shadow configuration value type
    struct Shadow {
        /// Shadow color (supports opacity)
        let color: Color
        /// Blur radius of shadow
        let radius: CGFloat
        /// Horizontal offset
        let x: CGFloat
        /// Vertical offset
        let y: CGFloat
    }
}

// MARK: - View Modifiers

extension View {
    /// Applies glass morphism effect with regular material and visible border
    /// - Parameter cornerRadius: Corner radius for the glass container
    /// - Returns: View with glass background effect
    func glassBackground(cornerRadius: CGFloat = DesignSystem.CornerRadius.md) -> some View {
        self
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(DesignSystem.Colors.glassBorder, lineWidth: 1)
            )
    }

    /// Applies elevated card styling with background and shadow
    /// - Parameter cornerRadius: Corner radius for the card
    /// - Returns: View with card styling
    func cardStyle(cornerRadius: CGFloat = DesignSystem.CornerRadius.md) -> some View {
        self
            .background(DesignSystem.Colors.secondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .shadow(
                color: DesignSystem.Shadows.md.color,
                radius: DesignSystem.Shadows.md.radius,
                x: DesignSystem.Shadows.md.x,
                y: DesignSystem.Shadows.md.y
            )
    }

    /// Applies smooth scale-up hover effect
    /// - Parameter scale: Target scale when hovered (default 1.02)
    /// - Returns: View with hover interaction
    func hoverEffect(scale: CGFloat = 1.02) -> some View {
        self.modifier(HoverEffectModifier(scale: scale))
    }

    /// Applies press-down effect for tactile feedback
    /// - Returns: View with press interaction
    func pressEffect() -> some View {
        self.modifier(PressEffectModifier())
    }

    /// Applies shadow from design system configuration
    /// - Parameter shadow: Shadow configuration from DesignSystem.Shadows
    /// - Returns: View with applied shadow
    func shadow(_ shadow: DesignSystem.Shadow) -> some View {
        self.shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

// MARK: - Hover Effect Modifier

/// ViewModifier that scales view on hover for interactive feedback
struct HoverEffectModifier: ViewModifier {
    /// Target scale when hovered
    let scale: CGFloat
    /// Tracks hover state
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered ? scale : 1.0)
            .animation(DesignSystem.Animation.fast, value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

// MARK: - Press Effect Modifier

/// ViewModifier that slightly shrinks and dims view when pressed
struct PressEffectModifier: ViewModifier {
    /// Tracks pressed state
    @State private var isPressed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed ? 0.97 : 1.0)
            .opacity(isPressed ? 0.9 : 1.0)
            .animation(DesignSystem.Animation.fast, value: isPressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in isPressed = true }
                    .onEnded { _ in isPressed = false }
            )
    }
}

// MARK: - Button Styles

/// Primary button style with solid accent color background
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignSystem.Typography.headline)
            .foregroundColor(.white)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                    .fill(isEnabled ? Color.accentColor : Color.gray)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DesignSystem.Animation.fast, value: configuration.isPressed)
    }
}

/// Secondary button style with outline and accent color text
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignSystem.Typography.headline)
            .foregroundColor(DesignSystem.Colors.accent)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                    .stroke(DesignSystem.Colors.accent, lineWidth: 1.5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DesignSystem.Animation.fast, value: configuration.isPressed)
    }
}

/// Glass button style with translucent material background
struct GlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignSystem.Typography.headline)
            .foregroundColor(DesignSystem.Colors.textPrimary)
            .padding(.horizontal, DesignSystem.Spacing.md)
            .padding(.vertical, DesignSystem.Spacing.xs)
            .glassBackground()
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DesignSystem.Animation.fast, value: configuration.isPressed)
    }
}

/// Destructive button style with red background for dangerous actions
struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignSystem.Typography.headline)
            .foregroundColor(.white)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                    .fill(isEnabled ? DesignSystem.Colors.error : Color.gray)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DesignSystem.Animation.fast, value: configuration.isPressed)
    }
}

// MARK: - Text Field Styles

/// Glass text field style with translucent background
struct GlassTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(DesignSystem.Typography.body)
            .padding(DesignSystem.Spacing.sm)
            .glassBackground()
    }
}
