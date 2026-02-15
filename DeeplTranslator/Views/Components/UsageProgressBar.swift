import SwiftUI

/// Animated progress bar showing API character usage
///
/// This component visualizes API usage with intelligent color coding and smooth animations.
/// The bar transitions through three states:
/// - Green (safe): 0-79% usage
/// - Orange (warning): 80-94% usage
/// - Red (critical): 95%+ usage
///
/// **Design Notes:**
/// - Uses gradient fills for visual richness
/// - Applies glow effect when approaching limits
/// - Glass background for modern macOS aesthetic
/// - Smooth spring animations prevent jarring transitions
struct UsageProgressBar: View {
    // MARK: - Properties

    /// Current usage as a percentage (0.0 = 0%, 1.0 = 100%)
    let percentage: Double

    /// Number of characters used
    let characterCount: Int

    /// Maximum characters allowed by plan
    let characterLimit: Int

    /// Whether to show the "X / Y" label below the bar
    var showLabel: Bool = true

    /// Height of the progress bar track
    var height: CGFloat = 8

    // MARK: - Computed Properties

    /// Determines bar color based on usage percentage
    /// - Green: Safe zone (< 80%)
    /// - Orange: Warning zone (80-95%)
    /// - Red: Critical zone (> 95%)
    private var progressColor: Color {
        switch percentage {
        case 0..<0.80:
            return DesignSystem.Colors.success
        case 0.80..<0.95:
            return DesignSystem.Colors.warning
        default:
            return DesignSystem.Colors.error
        }
    }

    /// Creates a gradient for the progress fill
    /// Uses darker shades at the bottom for depth
    private var progressGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                progressColor.opacity(0.9),
                progressColor.opacity(0.6)
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Returns true when usage is critical (≥95%)
    /// Used to trigger glow effect
    private var isCritical: Bool {
        percentage >= 0.95
    }

    /// Formats the usage label with thousands separators
    /// Example: "12,345 / 500,000"
    private var usageLabel: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","

        let used = formatter.string(from: NSNumber(value: characterCount)) ?? "\(characterCount)"
        let limit = formatter.string(from: NSNumber(value: characterLimit)) ?? "\(characterLimit)"

        return "\(used) / \(limit)"
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            // Progress bar track
            ZStack(alignment: .leading) {
                // Background track with visible contrast in both light and dark modes
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(DesignSystem.Colors.progressTrackBackground)
                    .overlay {
                        RoundedRectangle(cornerRadius: height / 2)
                            .stroke(DesignSystem.Colors.progressTrackBorder, lineWidth: 1)
                    }
                    .frame(height: height)

                // Progress fill
                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: height / 2)
                        .fill(progressGradient)
                        .frame(width: max(0, min(geometry.size.width * percentage, geometry.size.width)))
                        .shadow(
                            color: isCritical ? progressColor.opacity(0.6) : .clear,
                            radius: 8,
                            x: 0,
                            y: 0
                        )
                        // Smooth animation when percentage changes
                        .animation(
                            .spring(response: 0.25, dampingFraction: 0.8),
                            value: percentage
                        )
                }
                .frame(height: height)
            }

            // Usage label
            if showLabel {
                HStack {
                    Text(usageLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    Spacer()

                    // Percentage indicator
                    Text("\(Int(percentage * 100))%")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(progressColor)
                        .animation(.easeInOut(duration: 0.2), value: percentage)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Usage: \(characterCount) of \(characterLimit) characters")
        .accessibilityValue("\(Int(percentage * 100)) percent used")
    }
}

// MARK: - Preview

#Preview("Usage States") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        Text("Safe (45%)")
            .font(.headline)
        UsageProgressBar(
            percentage: 0.45,
            characterCount: 225_000,
            characterLimit: 500_000
        )

        Text("Warning (85%)")
            .font(.headline)
        UsageProgressBar(
            percentage: 0.85,
            characterCount: 425_000,
            characterLimit: 500_000
        )

        Text("Critical (98%)")
            .font(.headline)
        UsageProgressBar(
            percentage: 0.98,
            characterCount: 490_000,
            characterLimit: 500_000
        )

        Text("Over Limit (105%)")
            .font(.headline)
        UsageProgressBar(
            percentage: 1.05,
            characterCount: 525_000,
            characterLimit: 500_000
        )

        Text("Without Label")
            .font(.headline)
        UsageProgressBar(
            percentage: 0.65,
            characterCount: 325_000,
            characterLimit: 500_000,
            showLabel: false,
            height: 6
        )
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Dark Mode") {
    VStack(spacing: DesignSystem.Spacing.lg) {
        UsageProgressBar(
            percentage: 0.45,
            characterCount: 225_000,
            characterLimit: 500_000
        )

        UsageProgressBar(
            percentage: 0.85,
            characterCount: 425_000,
            characterLimit: 500_000
        )

        UsageProgressBar(
            percentage: 0.98,
            characterCount: 490_000,
            characterLimit: 500_000
        )
    }
    .padding()
    .frame(width: 400)
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.dark)
}

#Preview("Animated") {
    struct AnimatedPreview: View {
        @State private var percentage: Double = 0.1

        var body: some View {
            VStack(spacing: DesignSystem.Spacing.lg) {
                UsageProgressBar(
                    percentage: percentage,
                    characterCount: Int(Double(500_000) * percentage),
                    characterLimit: 500_000
                )

                Button("Animate") {
                    withAnimation {
                        percentage = Double.random(in: 0...1.1)
                    }
                }
            }
            .padding()
            .frame(width: 400)
        }
    }

    return AnimatedPreview()
}
