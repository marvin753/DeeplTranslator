//
//  SidebarNavigationView.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import SwiftUI

/// Sidebar navigation list for the app's main sections
struct SidebarNavigationView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List(selection: $appState.selectedSidebarItem) {
            Section("Navigation") {
                ForEach(SidebarItem.allCases) { item in
                    NavigationLink(value: item) {
                        Label(item.label, systemImage: item.icon)
                    }
                    .help(item.description)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("DeepL Translator")
    }
}

#Preview {
    NavigationSplitView {
        SidebarNavigationView()
            .environmentObject(AppState.shared)
    } detail: {
        Text("Detail View")
    }
}
