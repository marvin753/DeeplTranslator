//
//  SidebarItem.swift
//  DeeplTranslator
//
//  Created by Claude Code
//

import Foundation

/// Represents the different sections available in the app's sidebar navigation
enum SidebarItem: String, Identifiable, CaseIterable {
    case translator
    case settings
    case history

    var id: String { rawValue }

    /// Human-readable label for the sidebar item
    var label: String {
        switch self {
        case .translator:
            return "Translator"
        case .settings:
            return "Settings"
        case .history:
            return "History"
        }
    }

    /// SF Symbol icon name for the sidebar item
    var icon: String {
        switch self {
        case .translator:
            return "doc.text"
        case .settings:
            return "gearshape"
        case .history:
            return "clock.arrow.circlepath"
        }
    }

    /// Description of what this section does
    var description: String {
        switch self {
        case .translator:
            return "Translate text between languages"
        case .settings:
            return "Manage API keys and preferences"
        case .history:
            return "View your translation history"
        }
    }
}
