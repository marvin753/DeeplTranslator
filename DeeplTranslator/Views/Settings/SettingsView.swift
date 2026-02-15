//
//  SettingsView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Main settings window with tabbed navigation for API key management and usage statistics.

import SwiftUI

/// Main settings window with native macOS tabs
///
/// **Architecture**:
/// This is the root settings view that uses TabView to organize settings into logical sections.
/// Each tab represents a major settings category with its own focused UI.
///
/// **Tab Organization**:
/// - API Keys: Manage multiple DeepL API keys, add/remove/activate keys
/// - Usage: View character usage statistics and quota information
///
/// **macOS Native Patterns**:
/// - Uses TabView with automatic tab style for macOS-native appearance
/// - Persists selected tab using @SceneStorage for state restoration
/// - Minimum window size enforced for comfortable content display
/// - Native toolbar styling and window chrome
///
/// **State Management**:
/// - Receives AppState through environment for centralized state
/// - Tab selection persisted across app launches
/// - Window size preferences handled by AppKit
///
/// **Usage**:
/// ```swift
/// .sheet(isPresented: $showSettings) {
///     SettingsView()
///         .frame(minWidth: 500, minHeight: 400)
/// }
/// ```
struct SettingsView: View {

    // MARK: - Environment

    /// App state for API key and usage management
    @EnvironmentObject var appState: AppState

    // MARK: - Scene Storage

    /// Persists the selected tab across app launches
    ///
    /// **State Restoration**: macOS saves this value when the settings window closes,
    /// and restores it when reopened. This provides a seamless user experience.
    ///
    /// **Default**: 0 (API Keys tab)
    @SceneStorage("settingsSelectedTab") private var selectedTab: Int = 0

    // MARK: - Body

    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: API Key Management
            // Allows users to add, remove, edit, and activate API keys
            APIKeyListView()
                .tabItem {
                    Label("API Keys", systemImage: "key.fill")
                }
                .tag(0)

            // Tab 2: Usage Statistics
            // Shows character usage, quota information, and billing cycle details
            UsageView()
                .tabItem {
                    Label("Usage", systemImage: "chart.bar.fill")
                }
                .tag(1)
        }
        // Native macOS tab style with tabs at the top
        .tabViewStyle(.automatic)
        // Enforce minimum size for comfortable content display
        .frame(minWidth: 500, minHeight: 400)
        // Add subtle background that adapts to light/dark mode
        .background(DesignSystem.Colors.background)
    }
}

// MARK: - Usage View

/// Placeholder usage statistics view
///
/// **Future Implementation**:
/// This view will display:
/// - Current active key's usage stats
/// - Progress bar showing quota consumption
/// - Billing cycle information
/// - Historical usage trends
/// - Quota warnings and alerts
///
/// **Design Pattern**:
/// Similar structure to APIKeyListView with cards and glass styling
private struct UsageView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject var usageTracker = UsageTracker.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
                // Header
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("Usage Statistics")
                        .font(DesignSystem.Typography.title)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    Text("Monitor your API character usage and quota limits")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.lg)

                // Active key usage card
                if let activeKey = appState.activeAPIKey {
                    activeKeyUsageCard(for: activeKey)
                } else {
                    emptyStateCard
                }

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Usage card for the active API key
    private func activeKeyUsageCard(for key: APIKey) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            // Key info header
            HStack {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                    Text(key.label)
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    HStack(spacing: DesignSystem.Spacing.xs) {
                        // Tier badge
                        Text(key.tierName)
                            .font(DesignSystem.Typography.caption)
                            .padding(.horizontal, DesignSystem.Spacing.xs)
                            .padding(.vertical, DesignSystem.Spacing.xxxs)
                            .background(
                                key.isFreeAPI
                                    ? Color.blue.opacity(0.2)
                                    : Color.purple.opacity(0.2)
                            )
                            .foregroundStyle(
                                key.isFreeAPI
                                    ? Color.blue
                                    : Color.purple
                            )
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.xs))

                        Text("Active")
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.success)
                    }
                }

                Spacer()

                // Refresh button
                Button {
                    Task {
                        await usageTracker.refreshUsage(for: key)
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(DesignSystem.Typography.body)
                }
                .buttonStyle(.plain)
                .disabled(usageTracker.isRefreshing)
            }

            Divider()

            // Usage stats
            if let usage = usageTracker.getUsage(for: key.id) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                    // Progress bar
                    UsageProgressBar(
                        percentage: usageTracker.usagePercentage(for: key.id),
                        characterCount: usage.characterCount,
                        characterLimit: usage.characterLimit,
                        showLabel: true,
                        height: 12
                    )

                    // Additional info
                    HStack {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxxs) {
                            Text("Remaining")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)

                            Text(usage.formattedRemaining)
                                .font(DesignSystem.Typography.callout)
                                .foregroundStyle(DesignSystem.Colors.textPrimary)
                        }

                        Spacer()

                        if let lastRefresh = usageTracker.lastRefreshDate {
                            VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xxxs) {
                                Text("Last Updated")
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                                Text(lastRefresh, style: .relative)
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                            }
                        }
                    }

                    // Warning message if quota is low
                    if usage.isQuotaLow {
                        HStack(spacing: DesignSystem.Spacing.xs) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(DesignSystem.Typography.caption)

                            Text(usage.isQuotaExceeded
                                ? "Quota exceeded. Consider switching to another key or upgrading."
                                : "Approaching quota limit. Consider switching to another key.")
                                .font(DesignSystem.Typography.callout)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(usage.isQuotaExceeded ? DesignSystem.Colors.error : DesignSystem.Colors.warning)
                        .padding(DesignSystem.Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            (usage.isQuotaExceeded ? DesignSystem.Colors.error : DesignSystem.Colors.warning)
                                .opacity(0.1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
                    }
                }
            } else {
                // Loading state
                HStack {
                    if usageTracker.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)

                        Text("Loading usage data...")
                            .font(DesignSystem.Typography.callout)
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                    } else {
                        Text("No usage data available")
                            .font(DesignSystem.Typography.callout)
                            .foregroundStyle(DesignSystem.Colors.textSecondary)

                        Spacer()

                        Button("Refresh") {
                            Task {
                                await usageTracker.refreshUsage(for: key)
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(.vertical, DesignSystem.Spacing.md)
            }
        }
        .padding(DesignSystem.Spacing.md)
        .cardStyle()
        .padding(.horizontal, DesignSystem.Spacing.lg)
    }

    /// Empty state when no API key is active
    private var emptyStateCard: some View {
        VStack(spacing: DesignSystem.Spacing.md) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 48))
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            Text("No Active API Key")
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Text("Add and activate an API key to view usage statistics.")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(DesignSystem.Spacing.xxl)
        .cardStyle()
        .padding(.horizontal, DesignSystem.Spacing.lg)
    }
}

// MARK: - Previews

#Preview("Settings View - API Keys Tab") {
    SettingsView()
        .frame(width: 600, height: 500)
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Personal Free Key", isFree: true)
            state.addMockAPIKey(label: "Work Pro Key", isFree: false)
            return state
        }())
}

#Preview("Settings View - Usage Tab") {
    SettingsView()
        .frame(width: 600, height: 500)
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Test Key", isFree: true)
            return state
        }())
        .onAppear {
            // Simulate usage data
            Task {
                if let key = AppState.shared.activeAPIKey {
                    await UsageTracker.shared.refreshUsage(for: key)
                }
            }
        }
}

#Preview("Settings View - Empty State") {
    SettingsView()
        .frame(width: 600, height: 500)
        .environmentObject(AppState.shared)
}
