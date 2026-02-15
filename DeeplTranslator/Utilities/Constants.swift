//
//  Constants.swift
//  DeepL Translator
//
//  Application-wide constants for configuration and settings.
//

import Foundation
import CoreGraphics

/// Central repository for all application constants
enum Constants {

    // MARK: - API Configuration

    /// DeepL API endpoints and configuration
    enum API {
        /// Base URL for DeepL Free API
        static let freeBaseURL = URL(string: "https://api-free.deepl.com/v2")!

        /// Base URL for DeepL Pro API
        static let proBaseURL = URL(string: "https://api.deepl.com/v2")!

        /// Translation endpoint path
        static let translatePath = "/translate"

        /// Usage statistics endpoint path
        static let usagePath = "/usage"

        /// Languages endpoint path
        static let languagesPath = "/languages"

        /// Request timeout interval in seconds
        static let timeoutInterval: TimeInterval = 30

        /// Maximum retry attempts for failed requests
        static let maxRetryAttempts = 3
    }

    // MARK: - Usage Limits

    /// Character usage monitoring and limits
    enum Usage {
        /// Warning threshold at 80% usage
        static let warningThreshold: Double = 0.8

        /// Critical threshold at 95% usage
        static let criticalThreshold: Double = 0.95

        /// Free tier character limit per month
        static let freeCharacterLimit = 500_000

        /// Usage statistics refresh interval (5 minutes)
        static let refreshInterval: TimeInterval = 300

        /// Minimum time between usage checks to prevent API spam
        static let minimumCheckInterval: TimeInterval = 60
    }

    // MARK: - Keychain

    /// Secure storage identifiers
    enum Keychain {
        /// Service identifier for keychain items
        static let serviceIdentifier = "com.deepltranslator.app"

        /// Account identifier for API key storage
        static let apiKeyAccount = "deepl_api_key"

        /// Account identifier for API type (free/pro)
        static let apiTypeAccount = "deepl_api_type"
    }

    // MARK: - User Interface

    /// UI layout and behavior constants
    enum UI {
        /// Minimum window width in points
        static let minimumWindowWidth: CGFloat = 700

        /// Minimum window height in points
        static let minimumWindowHeight: CGFloat = 500

        /// Default window width
        static let defaultWindowWidth: CGFloat = 900

        /// Default window height
        static let defaultWindowHeight: CGFloat = 600

        /// Standard animation duration
        static let animationDuration: Double = 0.25

        /// Debounce delay for real-time translation
        static let debounceDelay: Double = 0.5

        /// Text editor corner radius
        static let cornerRadius: CGFloat = 8

        /// Standard spacing between UI elements
        static let standardSpacing: CGFloat = 16

        /// Compact spacing between UI elements
        static let compactSpacing: CGFloat = 8
    }

    // MARK: - Translation Settings

    /// Translation behavior configuration
    enum Translation {
        /// Maximum characters per translation request
        static let maxCharactersPerRequest = 5000

        /// Minimum characters before triggering auto-translation
        static let minCharactersForAutoTranslate = 1

        /// Character limit warning threshold
        static let characterWarningThreshold = 4500

        /// Default source language (auto-detect)
        static let defaultSourceLanguage = "auto"

        /// Default target language
        static let defaultTargetLanguage = "EN-US"
    }

    // MARK: - UserDefaults Keys

    /// Keys for UserDefaults storage
    enum UserDefaultsKeys {
        static let selectedSourceLanguage = "selectedSourceLanguage"
        static let selectedTargetLanguage = "selectedTargetLanguage"
        static let autoTranslateEnabled = "autoTranslateEnabled"
        static let realTimeTranslationEnabled = "realTimeTranslationEnabled"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let lastUsageCheckDate = "lastUsageCheckDate"
        static let preferredFormality = "preferredFormality"
    }

    // MARK: - Error Messages

    /// User-facing error messages
    enum ErrorMessages {
        static let noAPIKey = "No API key found. Please configure your DeepL API key in settings."
        static let invalidAPIKey = "Invalid API key. Please check your credentials."
        static let networkError = "Network connection failed. Please check your internet connection."
        static let translationFailed = "Translation failed. Please try again."
        static let usageLimitReached = "Character limit reached. Please upgrade your plan or wait until next month."
        static let invalidInput = "Invalid input text. Please enter text to translate."
    }
}
