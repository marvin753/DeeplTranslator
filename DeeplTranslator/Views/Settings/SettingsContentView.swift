//
//  SettingsContentView.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import SwiftUI

/// Settings view with horizontal tab navigation for inline sidebar display
struct SettingsContentView: View {
    @EnvironmentObject var appState: AppState
    @SceneStorage("settingsSelectedTab") private var selectedTab: SettingsTab = .apiKeys

    enum SettingsTab: String, CaseIterable, Identifiable {
        case apiKeys
        case usage
        case preferences

        var id: String { rawValue }

        var label: String {
            switch self {
            case .apiKeys: return "API Keys"
            case .usage: return "Usage"
            case .preferences: return "Preferences"
            }
        }

        var icon: String {
            switch self {
            case .apiKeys: return "key.fill"
            case .usage: return "chart.bar.fill"
            case .preferences: return "slider.horizontal.3"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Horizontal tab bar
            tabBar

            Divider()

            // Content based on selected tab
            ScrollView {
                tabContent
                    .padding(DesignSystem.Spacing.lg)
            }
        }
        .navigationTitle("Settings")
    }

    private var tabBar: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            ForEach(SettingsTab.allCases) { tab in
                Button {
                    withAnimation(DesignSystem.Animation.fast) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: DesignSystem.Spacing.xs) {
                        Image(systemName: tab.icon)
                            .font(DesignSystem.Typography.caption)
                        Text(tab.label)
                            .font(DesignSystem.Typography.callout)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.md)
                    .padding(.vertical, DesignSystem.Spacing.sm)
                    .background(
                        selectedTab == tab
                            ? DesignSystem.Colors.accent
                            : Color.clear
                    )
                    .foregroundColor(
                        selectedTab == tab
                            ? .white
                            : DesignSystem.Colors.textPrimary
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(DesignSystem.Spacing.md)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .apiKeys:
            APIKeyListView()
        case .usage:
            usageView
        case .preferences:
            preferencesView
        }
    }

    // Usage view extracted from SettingsView
    private var usageView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
            if let activeKey = appState.activeAPIKey {
                Text("Usage Statistics")
                    .font(DesignSystem.Typography.title2)

                if let usage = UsageTracker.shared.getUsage(for: activeKey.id) {
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                        // Characters used
                        HStack {
                            Text("Characters used:")
                                .font(DesignSystem.Typography.body)
                            Spacer()
                            Text("\(usage.characterCount)")
                                .font(DesignSystem.Typography.headline)
                        }

                        // Character limit
                        HStack {
                            Text("Character limit:")
                                .font(DesignSystem.Typography.body)
                            Spacer()
                            Text("\(usage.characterLimit)")
                                .font(DesignSystem.Typography.headline)
                        }

                        // Progress bar
                        UsageProgressBar(
                            percentage: Double(usage.characterCount) / Double(usage.characterLimit),
                            characterCount: usage.characterCount,
                            characterLimit: usage.characterLimit
                        )

                        // Remaining
                        HStack {
                            Text("Remaining:")
                                .font(DesignSystem.Typography.body)
                            Spacer()
                            Text("\(usage.characterLimit - usage.characterCount)")
                                .font(DesignSystem.Typography.headline)
                                .foregroundColor({
                                    let percentage = Double(usage.characterCount) / Double(usage.characterLimit)
                                    if usage.characterCount >= usage.characterLimit {
                                        return DesignSystem.Colors.error
                                    } else if percentage >= 0.8 {
                                        return DesignSystem.Colors.warning
                                    } else {
                                        return DesignSystem.Colors.success
                                    }
                                }())
                        }

                        // Last updated
                        if let lastUpdated = UsageTracker.shared.lastRefreshDate {
                            Text("Last updated: \(lastUpdated, style: .relative)")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                        }

                        // Refresh button
                        Button {
                            Task {
                                await UsageTracker.shared.refreshUsage(for: activeKey)
                            }
                        } label: {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                Text("Refresh Usage")
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(DesignSystem.Spacing.md)
                    .glassCard()
                } else {
                    Text("Loading usage data...")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
            } else {
                Text("No active API key")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
        }
    }

    private var preferencesView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
            Text("Translation Preferences")
                .font(DesignSystem.Typography.title2)

            VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                // Real-time translation toggle
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Toggle(isOn: Binding(
                        get: { appState.realTimeTranslationEnabled },
                        set: { appState.setRealTimeTranslation(enabled: $0) }
                    )) {
                        HStack(spacing: DesignSystem.Spacing.xs) {
                            Image(systemName: appState.realTimeTranslationEnabled ? "bolt.fill" : "bolt")
                                .foregroundColor(DesignSystem.Colors.accent)
                            Text("Real-Time Translation")
                                .font(DesignSystem.Typography.headline)
                        }
                    }
                    .toggleStyle(.switch)

                    Text("Automatically translate as you type (with 500ms debounce to reduce API calls). When disabled, use the Translate button manually.")
                        .font(DesignSystem.Typography.callout)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(DesignSystem.Spacing.md)
                .glassBackground(cornerRadius: DesignSystem.CornerRadius.lg)

                Spacer()
            }
        }
    }
}

#Preview {
    SettingsContentView()
        .environmentObject(AppState.shared)
        .frame(width: 600, height: 500)
}
