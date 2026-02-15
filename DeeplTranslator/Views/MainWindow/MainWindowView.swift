//
//  MainWindowView.swift
//  DeeplTranslator
//
//  Updated by Claude Code
//  macOS 14.0+
//
//  Main window view with sidebar navigation and content routing
//

import SwiftUI

/// Main window view with inspector-based right-side navigation
///
/// **Architecture**:
/// - SwiftUI Inspector modifier for native right-side panel
/// - SidebarNavigationView for navigation items (in inspector)
/// - SidebarContentView for routed content (main area)
/// - Centralized modals (onboarding, alerts, toasts)
///
/// **Layout**:
/// ```
/// ┌──────────────────────────┬─────────┐
/// │ Content Area             │ 🔍      │
/// │ (Translator/Settings)    │ ┌─────┐ │
/// │                          │ │ 🌐  │ │
/// │                          │ │ ⚙️  │ │
/// │                          │ │ 📊  │ │
/// │                          │ └─────┘ │
/// └──────────────────────────┴─────────┘
/// ```
///
/// **Features**:
/// - Right-side inspector panel with native macOS behavior
/// - Collapsible/expandable with smooth animations
/// - User-resizable inspector (200-300pt width)
/// - Keyboard shortcut toggle (Cmd+Option+S or Cmd+Option+I)
/// - Onboarding modal for first launch
/// - Error alerts with key-switching suggestions
/// - Toast notifications for user feedback
///
/// **State Management**:
/// - Uses AppState @EnvironmentObject for centralized state
/// - Inspector visibility controlled via AppState.isSidebarVisible
/// - All state modifications on MainActor
///
/// **Usage**:
/// ```swift
/// MainWindowView()
///     .environmentObject(AppState.shared)
///     .frame(minWidth: 900, minHeight: 600)
/// ```
struct MainWindowView: View {

    // MARK: - Environment & State

    /// Central application state containing all navigation and translation logic
    /// Injected via @EnvironmentObject from the parent scene
    @EnvironmentObject var appState: AppState

    // MARK: - Body

    var body: some View {
        SidebarContentView()
            .inspector(isPresented: $appState.isSidebarVisible) {
                SidebarNavigationView()
                    .inspectorColumnWidth(
                        min: 200,
                        ideal: 250,
                        max: 300
                    )
            }
            // Toolbar with inspector toggle button
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        withAnimation {
                            appState.isSidebarVisible.toggle()
                        }
                    } label: {
                        Label("Toggle Inspector", systemImage: "sidebar.right")
                    }
                    .help("Toggle Inspector (⌘⌥S)")
                }
            }
            // Show onboarding modal when no API keys exist
            .sheet(isPresented: $appState.showOnboarding) {
                OnboardingView()
                    .environmentObject(appState)
                    .frame(width: 600, height: 550)
            }
            // Show error alerts when errors occur
            .alert(
                "Translation Error",
                isPresented: $appState.showError,
                presenting: appState.currentError
            ) { error in
                // Alert actions
                Button("OK", role: .cancel) {
                    appState.currentError = nil
                }

                // Show "Switch Key" button if quota exceeded and alternatives exist
                if error.suggestsKeySwitch, let alternative = appState.suggestAlternativeKey() {
                    Button("Switch to '\(alternative.label)'") {
                        appState.setActiveKey(alternative)
                        appState.currentError = nil
                    }
                }
            } message: { error in
                Text(error.errorDescription ?? "An error occurred")
            }
            // Toast overlay for temporary notifications
            .overlay(alignment: .bottom) {
                if let message = appState.toastMessage {
                    toastView(message: message)
                        .padding(.bottom, DesignSystem.Spacing.xl)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(DesignSystem.Animation.spring, value: appState.toastMessage)
                }
            }
    }

    // MARK: - Toast View

    /// Toast notification view for temporary messages
    ///
    /// **Design**:
    /// - Glass morphism background
    /// - Centered at bottom of window
    /// - Auto-dismisses after 3 seconds
    /// - Slide-in/fade animation
    ///
    /// **Examples**:
    /// - "Copied to clipboard"
    /// - "Languages swapped"
    /// - "Switched to 'Work API Key'"
    ///
    /// - Parameter message: The message to display
    /// - Returns: Toast notification view
    private func toastView(message: String) -> some View {
        Text(message)
            .font(DesignSystem.Typography.callout)
            .foregroundColor(DesignSystem.Colors.textPrimary)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .glassBackground(cornerRadius: DesignSystem.CornerRadius.full)
            .shadow(DesignSystem.Shadows.lg)
    }
}

// MARK: - SwiftUI Previews

#Preview("Main Window - Sidebar Navigation") {
    MainWindowView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            return state
        }())
        .frame(width: 1100, height: 700)
}

#Preview("Main Window - With Translation") {
    MainWindowView()
        .environmentObject({
            let state = AppState.shared
            state.addMockAPIKey(label: "Preview Key", isFree: true)
            state.sourceText = "Hello, world!"
            state.mockTranslate(result: "Hallo, Welt!")
            return state
        }())
        .frame(width: 1100, height: 700)
}
