//
//  APIKeyListView.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  List view for managing multiple DeepL API keys with add, edit, activate, and delete actions.

import SwiftUI

/// List view for managing multiple API keys
///
/// **Architecture**:
/// This view provides a complete CRUD interface for API key management:
/// - **C**reate: Add new keys via APIKeyInputView sheet
/// - **R**ead: Display all saved keys with their status and usage
/// - **U**pdate: Edit key labels inline
/// - **D**elete: Remove keys with confirmation dialog
///
/// **Key Management Features**:
/// - View all saved API keys in a scrollable list
/// - Each key displays: label, tier, usage stats, active status
/// - Add new keys through a modal sheet
/// - Edit key labels inline with text field
/// - Activate/deactivate keys (only one can be active)
/// - Delete keys with safety confirmation
/// - Empty state guidance when no keys exist
///
/// **UX Considerations**:
/// - Visual distinction between active and inactive keys
/// - Usage progress bars for quick quota assessment
/// - Hover effects reveal action buttons
/// - Confirmation before destructive delete action
/// - Helpful tips about multiple key benefits
/// - Smooth animations for state changes
///
/// **Safety Features**:
/// - Prevents deletion of the last key (would break app)
/// - Auto-activates another key when deleting active key
/// - Confirmation dialog before deletion
/// - Clear visual feedback for all actions
struct APIKeyListView: View {

    // MARK: - Environment

    /// App state for key management operations
    @EnvironmentObject var appState: AppState

    /// Usage tracker for displaying quota information
    @ObservedObject var usageTracker = UsageTracker.shared

    // MARK: - State

    /// Controls the Add Key sheet presentation
    @State private var showAddKey: Bool = false

    /// The key currently being deleted (for confirmation dialog)
    @State private var keyToDelete: APIKey? = nil

    /// Controls the delete confirmation dialog
    @State private var showDeleteConfirm: Bool = false

    /// The key being edited (nil when not editing)
    @State private var editingKey: APIKey? = nil

    /// Temporary text for label editing
    @State private var editLabelText: String = ""

    /// Controls the edit label sheet
    @State private var showEditSheet: Bool = false

    /// Controls the update key sheet
    @State private var showUpdateKeySheet: Bool = false

    /// The key being updated (for replacing invalid key value)
    @State private var keyToUpdate: APIKey? = nil

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with title and add button
            header

            Divider()

            // Key list or empty state
            if appState.apiKeys.isEmpty {
                emptyState
            } else {
                keyList
            }

            // Helpful tip section
            if !appState.apiKeys.isEmpty {
                Divider()
                tipSection
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignSystem.Colors.background)
        // Add Key sheet
        .sheet(isPresented: $showAddKey) {
            APIKeyInputView(
                isPresented: $showAddKey,
                onSuccess: { _ in
                    // Sheet auto-dismisses, key is added to AppState
                }
            )
            .environmentObject(appState)
        }
        // Edit Label sheet
        .sheet(isPresented: $showEditSheet) {
            if let key = editingKey {
                editLabelSheet(for: key)
                    .frame(width: 450, height: 320)
            }
        }
        // Delete confirmation sheet
        .sheet(isPresented: $showDeleteConfirm) {
            if let key = keyToDelete {
                deleteConfirmationSheet(for: key)
                    .frame(width: 450, height: 300)
            }
        }
        // Update API Key sheet
        .sheet(isPresented: $showUpdateKeySheet) {
            if let key = keyToUpdate {
                UpdateAPIKeySheet(apiKey: key)
                    .frame(width: 480, height: 450)
                    .environmentObject(appState)
            }
        }
    }

    // MARK: - Subviews

    /// Header with title and add key button
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text("API Keys")
                    .font(DesignSystem.Typography.title)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("Manage your DeepL API keys")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            Spacer()

            // Add Key button
            Button {
                showAddKey = true
            } label: {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Image(systemName: "plus")
                        .font(DesignSystem.Typography.caption)

                    Text("Add Key")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(DesignSystem.Spacing.lg)
    }

    /// Scrollable list of API keys
    private var keyList: some View {
        ScrollView {
            VStack(spacing: DesignSystem.Spacing.md) {
                ForEach(appState.apiKeys) { key in
                    APIKeyRowView(
                        apiKey: key,
                        usage: usageTracker.getUsage(for: key.id),
                        onActivate: {
                            withAnimation(DesignSystem.Animation.spring) {
                                appState.setActiveKey(key)
                            }
                        },
                        onEdit: {
                            editingKey = key
                            editLabelText = key.label
                            showEditSheet = true
                        },
                        onDelete: {
                            keyToDelete = key
                            showDeleteConfirm = true
                        },
                        onUpdateKey: {
                            keyToUpdate = key
                            showUpdateKeySheet = true
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(DesignSystem.Spacing.lg)
        }
    }

    /// Empty state when no keys exist
    private var emptyState: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            Spacer()

            // Large icon
            Image(systemName: "key.slash")
                .font(.system(size: 64))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .symbolRenderingMode(.hierarchical)

            VStack(spacing: DesignSystem.Spacing.xs) {
                Text("No API Keys")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("Add a DeepL API key to start translating.")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // Add Key button
            Button {
                showAddKey = true
            } label: {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Image(systemName: "plus.circle.fill")

                    Text("Add API Key")
                }
            }
            .buttonStyle(PrimaryButtonStyle())

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Helpful tip section at bottom
    private var tipSection: some View {
        HStack(alignment: .top, spacing: DesignSystem.Spacing.sm) {
            Image(systemName: "lightbulb.fill")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.warning)
                .symbolRenderingMode(.hierarchical)

            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxxs) {
                Text("Tip: Multiple Keys")
                    .font(DesignSystem.Typography.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("Add multiple API keys to automatically switch between them when one reaches its monthly limit.")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.warning.opacity(0.1))
    }

    /// Edit label sheet content
    private func editLabelSheet(for key: APIKey) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
            // Header
            HStack {
                Text("Edit Label")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Spacer()

                Button {
                    showEditSheet = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(DesignSystem.Typography.title2)
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.plain)
                .hoverEffect(scale: 1.1)
            }

            // Current key info
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                Text("Current API Key")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                HStack {
                    Text(key.label)
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    Text("•")
                        .foregroundStyle(DesignSystem.Colors.textTertiary)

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
                }
            }

            Divider()

            // Label input field
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                Text("New Label")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                TextField("Enter a label", text: $editLabelText)
                    .textFieldStyle(.plain)
                    .font(DesignSystem.Typography.body)
                    .padding(DesignSystem.Spacing.sm)
                    .background(DesignSystem.Colors.tertiaryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))
                    .onSubmit {
                        saveLabel()
                    }
            }

            Spacer()

            // Action buttons
            HStack(spacing: DesignSystem.Spacing.sm) {
                Button("Cancel") {
                    showEditSheet = false
                }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Save") {
                    saveLabel()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(editLabelText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DesignSystem.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignSystem.Colors.background)
    }

    /// Delete confirmation sheet content
    private func deleteConfirmationSheet(for key: APIKey) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
            // Header
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(DesignSystem.Typography.title)
                    .foregroundStyle(DesignSystem.Colors.error)

                Text("Delete API Key?")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Spacer()

                Button {
                    showDeleteConfirm = false
                    keyToDelete = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(DesignSystem.Typography.title2)
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.plain)
                .hoverEffect(scale: 1.1)
            }

            Divider()

            // Key info being deleted
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text("You are about to delete:")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                HStack {
                    Image(systemName: "key.fill")
                        .foregroundStyle(DesignSystem.Colors.accent)

                    Text(key.label)
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    Text("•")
                        .foregroundStyle(DesignSystem.Colors.textTertiary)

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
                }
            }
            .padding(DesignSystem.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DesignSystem.Colors.error.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm))

            // Warning message
            Text("This action cannot be undone. The API key will be permanently removed from your saved keys.")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            // Action buttons
            HStack(spacing: DesignSystem.Spacing.sm) {
                Button("Cancel") {
                    showDeleteConfirm = false
                    keyToDelete = nil
                }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    do {
                        try appState.removeAPIKey(key)
                        showDeleteConfirm = false
                        keyToDelete = nil
                    } catch {
                        appState.showToast("Failed to delete key: \(error.localizedDescription)")
                    }
                } label: {
                    HStack(spacing: DesignSystem.Spacing.xs) {
                        Image(systemName: "trash")
                            .font(DesignSystem.Typography.caption)
                        Text("Delete")
                    }
                }
                .buttonStyle(DestructiveButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DesignSystem.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignSystem.Colors.background)
    }

    // MARK: - Actions

    /// Saves the edited label
    private func saveLabel() {
        guard let key = editingKey else { return }

        let trimmed = editLabelText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        appState.updateKeyLabel(key, newLabel: trimmed)
        showEditSheet = false
        editingKey = nil
    }
}

// MARK: - Previews

#Preview("API Key List - Multiple Keys") {
    APIKeyListView()
        .frame(width: 600, height: 500)
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Personal Free Key", isFree: true)
            state.addMockAPIKey(label: "Work Pro Key", isFree: false)
            state.addMockAPIKey(label: "Client Project Key", isFree: false)
            return state
        }())
}

#Preview("API Key List - Single Key") {
    APIKeyListView()
        .frame(width: 600, height: 500)
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "My API Key", isFree: true)
            return state
        }())
}

#Preview("API Key List - Empty State") {
    APIKeyListView()
        .frame(width: 600, height: 500)
        .environmentObject(AppState.shared)
}
