//
//  HistoryContentView.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import SwiftUI

/// Translation history view with multi-select and batch delete
///
/// **Features**:
/// - List of all past translations
/// - Auto-delete items after 14 days
/// - Multi-select mode with checkboxes
/// - Select all / Delete selected
/// - Clear all with confirmation
/// - Swipe-to-delete individual items
/// - Empty state when no history
///
/// **Data Source**: AppState.translationHistory
///
/// **UI Layout**:
/// ```
/// ┌─────────────────────────────────────┐
/// │ [Select] [Select All] [Delete (3)] │  Toolbar
/// ├─────────────────────────────────────┤
/// │ ☐ 🇺🇸 Hello → 🇩🇪 Hallo             │  List Items
/// │   2 hours ago                       │
/// ├─────────────────────────────────────┤
/// │ ☐ 🇺🇸 Good morning → 🇩🇪 Guten...  │
/// │   Yesterday                         │
/// └─────────────────────────────────────┘
/// ```
struct HistoryContentView: View {

    // MARK: - Environment & State

    @EnvironmentObject var appState: AppState

    /// Currently selected items for batch deletion
    @State private var selectedItems: Set<UUID> = []

    /// Whether we're in multi-select mode
    @State private var isEditMode = false

    /// Whether to show the clear all confirmation alert
    @State private var showClearAllAlert = false

    /// ID of currently expanded item (nil if none expanded)
    @State private var expandedItemID: UUID? = nil

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if appState.translationHistory.isEmpty {
                // Empty state
                emptyStateView
            } else {
                // Action button bar at top
                buttonBar
                    .padding(.horizontal, DesignSystem.Spacing.md)
                    .padding(.vertical, DesignSystem.Spacing.sm)

                Divider()

                // History list
                historyList
            }
        }
        .navigationTitle("History")
        .alert("Clear All History?", isPresented: $showClearAllAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Clear All", role: .destructive) {
                withAnimation {
                    appState.clearAllHistory()
                    selectedItems.removeAll()
                    isEditMode = false
                }
            }
        } message: {
            Text("This will permanently delete all \(appState.translationHistory.count) translation(s) from your history.")
        }
    }

    // MARK: - Button Bar

    /// Horizontal action button bar displayed at top of history view
    private var buttonBar: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Select/Done button
            Button(isEditMode ? "Done" : "Select") {
                withAnimation {
                    isEditMode.toggle()
                    if !isEditMode {
                        selectedItems.removeAll()
                    }
                }
            }
            .buttonStyle(.bordered)

            if isEditMode {
                // Select All button (only in edit mode)
                Button("Select All") {
                    withAnimation {
                        selectedItems = Set(appState.translationHistory.map { $0.id })
                    }
                }
                .buttonStyle(.bordered)
                .disabled(selectedItems.count == appState.translationHistory.count)

                // Delete Selected button (only when items selected)
                Button("Delete (\(selectedItems.count))") {
                    withAnimation {
                        appState.deleteHistoryItems(selectedItems)
                        selectedItems.removeAll()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(selectedItems.isEmpty)
            }

            Spacer()

            // Clear All button (always visible)
            Button("Clear All") {
                showClearAllAlert = true
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .disabled(appState.translationHistory.isEmpty)
        }
    }

    // MARK: - History List

    /// Main scrollable list of translation history items
    private var historyList: some View {
        ScrollView {
            LazyVStack(spacing: DesignSystem.Spacing.sm) {
                ForEach(appState.translationHistory) { item in
                    historyRow(for: item, isExpanded: expandedItemID == item.id)
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if isEditMode {
                                toggleSelection(for: item.id)
                            } else {
                                withAnimation(DesignSystem.Animation.fast) {
                                    expandedItemID = (expandedItemID == item.id) ? nil : item.id
                                }
                            }
                        }
                }
            }
            .padding(DesignSystem.Spacing.md)
        }
        .background(DesignSystem.Colors.background)
    }

    // MARK: - History Row

    /// Individual history item row
    ///
    /// **Layout**: Checkbox (if edit mode) | Source → Target | Date
    /// - Parameters:
    ///   - item: The history item to display
    ///   - isExpanded: Whether this item is currently expanded to show full text
    private func historyRow(for item: TranslationHistoryItem, isExpanded: Bool) -> some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            // Selection checkbox (only in edit mode)
            if isEditMode {
                Button {
                    toggleSelection(for: item.id)
                } label: {
                    Image(systemName: selectedItems.contains(item.id) ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundColor(
                            selectedItems.contains(item.id) ? DesignSystem.Colors.accent : DesignSystem.Colors.textTertiary
                        )
                }
                .buttonStyle(.plain)
            }

            // Translation content
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                // Source text with language flag
                HStack(spacing: DesignSystem.Spacing.xs) {
                    if let sourceLang = item.sourceLanguage {
                        Text(sourceLang.flagEmoji)
                            .font(DesignSystem.Typography.title2)
                    } else {
                        Image(systemName: "globe")
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.textTertiary)
                    }

                    Text(isExpanded ? item.sourceText : item.sourcePreview)
                        .font(DesignSystem.Typography.body)
                        .foregroundColor(DesignSystem.Colors.textPrimary)
                        .lineLimit(isExpanded ? nil : 1)
                }

                // Arrow
                HStack {
                    Image(systemName: "arrow.down")
                        .font(DesignSystem.Typography.caption2)
                        .foregroundColor(DesignSystem.Colors.textTertiary)
                }

                // Target text with language flag
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Text(item.targetLanguage.flagEmoji)
                        .font(DesignSystem.Typography.title2)

                    Text(isExpanded ? item.translatedText : item.translatedPreview)
                        .font(DesignSystem.Typography.body)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .lineLimit(isExpanded ? nil : 1)
                }

                // Timestamp
                Text(item.formattedDate)
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            // Close button when expanded (not in edit mode)
            if isExpanded && !isEditMode {
                Button {
                    withAnimation(DesignSystem.Animation.fast) {
                        expandedItemID = nil
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(DesignSystem.Colors.textTertiary)
                }
                .buttonStyle(.plain)
                .help("Close")
            }
        }
        .padding(DesignSystem.Spacing.md)
        .glassBackground(cornerRadius: DesignSystem.CornerRadius.md)
        .contextMenu {
            // Delete button in context menu
            Button(role: .destructive) {
                withAnimation {
                    // Clear expanded state if this item was expanded
                    if expandedItemID == item.id {
                        expandedItemID = nil
                    }
                    appState.deleteHistoryItem(item)
                    selectedItems.remove(item.id)
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            // Swipe-to-delete
            Button(role: .destructive) {
                withAnimation {
                    // Clear expanded state if this item was expanded
                    if expandedItemID == item.id {
                        expandedItemID = nil
                    }
                    appState.deleteHistoryItem(item)
                    selectedItems.remove(item.id)
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    // MARK: - Empty State

    /// Empty state shown when no history exists
    private var emptyStateView: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            Spacer()

            // Icon
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 64))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .symbolRenderingMode(.hierarchical)

            // Title and description
            VStack(spacing: DesignSystem.Spacing.xs) {
                Text("No Translation History")
                    .font(DesignSystem.Typography.title2)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("Translations you make will appear here and be automatically deleted after 14 days")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DesignSystem.Spacing.xl)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignSystem.Colors.background)
    }

    // MARK: - Helper Methods

    /// Toggles selection state for an item
    ///
    /// - Parameter id: The ID of the item to toggle
    private func toggleSelection(for id: UUID) {
        withAnimation {
            if selectedItems.contains(id) {
                selectedItems.remove(id)
            } else {
                selectedItems.insert(id)
            }
        }
    }
}

// MARK: - SwiftUI Previews

#Preview("Empty History") {
    HistoryContentView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            return state
        }())
        .frame(width: 400, height: 600)
}

#Preview("With History") {
    HistoryContentView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)

            // Add sample history items
            #if DEBUG
            TranslationHistoryService.shared.addSampleData()
            #endif

            return state
        }())
        .frame(width: 400, height: 600)
}
