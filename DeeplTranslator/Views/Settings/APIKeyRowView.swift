//
//  APIKeyRowView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Single API key row with status, usage stats, and action buttons.

import SwiftUI

/// Single API key row with status, usage, and actions
///
/// **Architecture**:
/// This is a reusable component that displays a single API key in a card-like row.
/// It encapsulates all the visual information and actions for one key.
///
/// **Visual Hierarchy**:
/// ```
/// ┌─────────────────────────────────────────────────────┐
/// │ 🟢 My API Key (Active)                              │
/// │    Free API • Created Jan 15, 2024                  │
/// │    ████████████░░░░ 85% (425,000 / 500,000)        │
/// │                                                     │
/// │           [Activate]  [Edit]  [Delete]             │
/// └─────────────────────────────────────────────────────┘
/// ```
///
/// **Key Features**:
/// - Active status indicator (green dot when active, gray otherwise)
/// - Key label as prominent title
/// - API tier badge (Free/Pro with color coding)
/// - Created date for reference
/// - Usage progress bar (only when usage data available)
/// - Action buttons (Activate, Edit, Delete)
/// - Glass card background with hover effects
/// - Smooth animations for all state changes
///
/// **Interaction States**:
/// - **Active key**: Shows green dot, hides Activate button, has accent border
/// - **Inactive key**: Shows gray dot, shows Activate button, standard border
/// - **Hover**: Reveals action buttons with smooth transition
/// - **Usage loaded**: Shows progress bar and statistics
/// - **Usage loading**: Shows placeholder or loading state
///
/// **Actions**:
/// - **Activate**: Makes this key the active one for translations
/// - **Edit**: Opens sheet to edit the key's label
/// - **Delete**: Shows confirmation dialog before deletion
struct APIKeyRowView: View {

    // MARK: - Properties

    /// The API key to display
    let apiKey: APIKey

    /// Optional usage data for this key
    let usage: UsageResponse?

    /// Callback when user taps Activate
    var onActivate: () -> Void

    /// Callback when user taps Edit
    var onEdit: () -> Void

    /// Callback when user taps Delete
    var onDelete: () -> Void

    /// Callback when user taps Update Key (for invalid/expired keys)
    var onUpdateKey: (() -> Void)?

    // MARK: - State

    /// Tracks hover state for showing/hiding action buttons
    @State private var isHovered: Bool = false

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            // Header row with status and label
            headerRow

            // Metadata row (tier, created date)
            metadataRow

            // Usage progress bar (if data available)
            if let usage = usage {
                UsageProgressBar(
                    percentage: Double(usage.characterCount) / Double(usage.characterLimit),
                    characterCount: usage.characterCount,
                    characterLimit: usage.characterLimit,
                    showLabel: true,
                    height: 8
                )
            }

            // Action buttons (shown on hover or always on mobile)
            if isHovered || apiKey.isActive {
                actionButtons
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                .stroke(borderColor, lineWidth: apiKey.isActive ? 2 : 1)
        )
        .shadow(
            color: isHovered ? DesignSystem.Shadows.md.color : DesignSystem.Shadows.sm.color,
            radius: isHovered ? DesignSystem.Shadows.md.radius : DesignSystem.Shadows.sm.radius,
            x: 0,
            y: isHovered ? DesignSystem.Shadows.md.y : DesignSystem.Shadows.sm.y
        )
        .onHover { hovering in
            withAnimation(DesignSystem.Animation.fast) {
                isHovered = hovering
            }
        }
    }

    // MARK: - Subviews

    /// Header row with active indicator and label
    private var headerRow: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Active status indicator
            Circle()
                .fill(apiKey.isActive ? DesignSystem.Colors.success : DesignSystem.Colors.textTertiary.opacity(0.5))
                .frame(width: 10, height: 10)
                .overlay(
                    Circle()
                        .stroke(DesignSystem.Colors.background, lineWidth: 2)
                )
                .shadow(
                    color: apiKey.isActive ? DesignSystem.Colors.success.opacity(0.5) : .clear,
                    radius: 4,
                    x: 0,
                    y: 0
                )

            // Key label
            Text(apiKey.label)
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            // Active badge
            if apiKey.isActive {
                Text("(Active)")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.success)
            }

            Spacer()

            // Menu button (for future expansion)
            Button {
                // Could show context menu
            } label: {
                Image(systemName: "ellipsis")
                    .font(DesignSystem.Typography.body)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
            .buttonStyle(.plain)
            .opacity(isHovered ? 1 : 0)
        }
    }

    /// Metadata row with tier and created date
    private var metadataRow: some View {
        HStack(spacing: DesignSystem.Spacing.xs) {
            // Tier badge
            tierBadge

            Text("•")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            // Created date
            Text("Created \(apiKey.createdAt, format: .dateTime.month().day().year())")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

            // Last used (if available)
            if let lastUsed = apiKey.lastUsedAt {
                Text("•")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)

                Text("Last used \(lastUsed, style: .relative)")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
        }
    }

    /// Tier badge (Free or Pro)
    private var tierBadge: some View {
        HStack(spacing: DesignSystem.Spacing.xxxs) {
            Image(systemName: apiKey.isFreeAPI ? "gift.fill" : "star.fill")
                .font(.system(size: 9))

            Text("\(apiKey.tierName) API")
                .font(DesignSystem.Typography.caption)
        }
        .padding(.horizontal, DesignSystem.Spacing.xs)
        .padding(.vertical, DesignSystem.Spacing.xxxs)
        .background(tierBadgeColor.opacity(0.2))
        .foregroundStyle(tierBadgeColor)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.xs))
    }

    /// Action buttons (Activate, Edit, Delete)
    private var actionButtons: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Activate button (only show if not active)
            if !apiKey.isActive {
                Button {
                    onActivate()
                } label: {
                    HStack(spacing: DesignSystem.Spacing.xxs) {
                        Image(systemName: "checkmark.circle")
                            .font(DesignSystem.Typography.caption)

                        Text("Activate")
                            .font(DesignSystem.Typography.callout)
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            Spacer()

            // Update Key button (for replacing invalid/expired keys)
            if let onUpdateKey = onUpdateKey {
                Button {
                    onUpdateKey()
                } label: {
                    HStack(spacing: DesignSystem.Spacing.xxs) {
                        Image(systemName: "key.badge.plus")
                            .font(DesignSystem.Typography.caption)

                        Text("Update Key")
                            .font(DesignSystem.Typography.callout)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(DesignSystem.Colors.warning)
                .hoverEffect(scale: 1.05)
            }

            // Edit button
            Button {
                onEdit()
            } label: {
                HStack(spacing: DesignSystem.Spacing.xxs) {
                    Image(systemName: "pencil")
                        .font(DesignSystem.Typography.caption)

                    Text("Edit")
                        .font(DesignSystem.Typography.callout)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignSystem.Colors.accent)
            .hoverEffect(scale: 1.05)

            // Delete button
            Button {
                onDelete()
            } label: {
                HStack(spacing: DesignSystem.Spacing.xxs) {
                    Image(systemName: "trash")
                        .font(DesignSystem.Typography.caption)

                    Text("Delete")
                        .font(DesignSystem.Typography.callout)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignSystem.Colors.error)
            .hoverEffect(scale: 1.05)
        }
    }

    // MARK: - Computed Properties

    /// Background for the card - uses regularMaterial for better contrast in light mode
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
            .fill(.regularMaterial)
    }

    /// Border color based on active state and hover
    private var borderColor: Color {
        if apiKey.isActive {
            return DesignSystem.Colors.accent
        } else if isHovered {
            return DesignSystem.Colors.glassBorder.opacity(0.5)
        } else {
            return DesignSystem.Colors.glassBorder
        }
    }

    /// Color for tier badge
    private var tierBadgeColor: Color {
        apiKey.isFreeAPI ? Color.blue : Color.purple
    }
}

// MARK: - Previews

#Preview("API Key Row - Active Free") {
    APIKeyRowView(
        apiKey: APIKey(
            label: "Personal Free Account",
            isFreeAPI: true,
            isActive: true,
            createdAt: Calendar.current.date(byAdding: .month, value: -2, to: Date()) ?? Date(),
            lastUsedAt: Calendar.current.date(byAdding: .hour, value: -3, to: Date())
        ),
        usage: UsageResponse(
            characterCount: 425_000,
            characterLimit: 500_000
        ),
        onActivate: {},
        onEdit: {},
        onDelete: {}
    )
    .padding()
    .frame(width: 550)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("API Key Row - Inactive Pro") {
    APIKeyRowView(
        apiKey: APIKey(
            label: "Work Pro Account",
            isFreeAPI: false,
            isActive: false,
            createdAt: Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date(),
            lastUsedAt: nil
        ),
        usage: UsageResponse(
            characterCount: 12_345,
            characterLimit: 1_000_000
        ),
        onActivate: {},
        onEdit: {},
        onDelete: {}
    )
    .padding()
    .frame(width: 550)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("API Key Row - Critical Usage") {
    APIKeyRowView(
        apiKey: APIKey(
            label: "Client Project Key",
            isFreeAPI: true,
            isActive: false,
            createdAt: Date(),
            lastUsedAt: Date()
        ),
        usage: UsageResponse(
            characterCount: 490_000,
            characterLimit: 500_000
        ),
        onActivate: {},
        onEdit: {},
        onDelete: {}
    )
    .padding()
    .frame(width: 550)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("API Key Row - No Usage Data") {
    APIKeyRowView(
        apiKey: APIKey(
            label: "Backup Key",
            isFreeAPI: true,
            isActive: false,
            createdAt: Date(),
            lastUsedAt: nil
        ),
        usage: nil,
        onActivate: {},
        onEdit: {},
        onDelete: {}
    )
    .padding()
    .frame(width: 550)
    .background(Color(nsColor: .windowBackgroundColor))
}

#Preview("API Key Row - Dark Mode") {
    VStack(spacing: DesignSystem.Spacing.md) {
        APIKeyRowView(
            apiKey: APIKey(
                label: "Active Key",
                isFreeAPI: true,
                isActive: true,
                createdAt: Date(),
                lastUsedAt: Date()
            ),
            usage: UsageResponse(
                characterCount: 250_000,
                characterLimit: 500_000
            ),
            onActivate: {},
            onEdit: {},
            onDelete: {}
        )

        APIKeyRowView(
            apiKey: APIKey(
                label: "Inactive Key",
                isFreeAPI: false,
                isActive: false,
                createdAt: Date(),
                lastUsedAt: nil
            ),
            usage: nil,
            onActivate: {},
            onEdit: {},
            onDelete: {}
        )
    }
    .padding()
    .frame(width: 550)
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.dark)
}

#Preview("API Key Row - Interactive") {
    struct InteractivePreview: View {
        @State private var isActive = false

        var body: some View {
            VStack {
                APIKeyRowView(
                    apiKey: APIKey(
                        label: "Test Key",
                        isFreeAPI: true,
                        isActive: isActive,
                        createdAt: Date(),
                        lastUsedAt: Date()
                    ),
                    usage: UsageResponse(
                        characterCount: 300_000,
                        characterLimit: 500_000
                    ),
                    onActivate: {
                        withAnimation {
                            isActive = true
                        }
                    },
                    onEdit: {
                        print("Edit tapped")
                    },
                    onDelete: {
                        print("Delete tapped")
                    }
                )

                Text("Hover over the card to see action buttons")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(width: 550)
        }
    }

    return InteractivePreview()
        .background(Color(nsColor: .windowBackgroundColor))
}
