//
//  SidebarContentView.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import SwiftUI

/// Routes to the appropriate content view based on the selected sidebar item
///
/// **Navigation Logic**:
/// - Always displays content based on `selectedSidebarItem`
/// - Users can navigate between Translator, Settings, and History
/// - Sidebar can be toggled to show/hide the navigation menu
struct SidebarContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        switch appState.selectedSidebarItem {
        case .translator:
            TranslatorContentView()
        case .settings:
            SettingsContentView()
        case .history:
            HistoryContentView()
        }
    }
}

#Preview {
    SidebarContentView()
        .environmentObject(AppState.shared)
}
