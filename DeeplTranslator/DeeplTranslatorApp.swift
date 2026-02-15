//
//  DeeplTranslatorApp.swift
//  DeeplTranslator
//
//  Created by Marvin Barsal on 03.12.25.
//

import SwiftUI

@main
struct DeeplTranslatorApp: App {
    /// Centralized application state managing API keys, translations, and UI state
    /// Using @StateObject ensures proper lifecycle management and prevents recreating the state
    @StateObject private var appState = AppState.shared

    var body: some Scene {
        // Main translator window with integrated sidebar
        WindowGroup {
            MainWindowView()
                .environmentObject(appState)
        }
        .defaultSize(width: 1100, height: 700)  // Wider for sidebar
        .commands {
            // Inspector toggle command with Cmd+Option+S
            CommandGroup(replacing: .sidebar) {
                Button("Toggle Inspector") {
                    withAnimation {
                        appState.isSidebarVisible.toggle()
                    }
                }
                .keyboardShortcut("s", modifiers: [.command, .option])
            }

            // Navigation commands
            CommandMenu("Navigation") {
                Button("Translator") {
                    appState.isSidebarVisible = true
                    appState.selectedSidebarItem = .translator
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Settings") {
                    appState.isSidebarVisible = true
                    appState.selectedSidebarItem = .settings
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("History") {
                    appState.isSidebarVisible = true
                    appState.selectedSidebarItem = .history
                }
                .keyboardShortcut("3", modifiers: .command)
            }
        }
    }
}
