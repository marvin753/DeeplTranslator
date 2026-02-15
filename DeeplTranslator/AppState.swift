//
//  AppState.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//
//  Centralized application state management for the DeepL translator app.
//  This is the single source of truth for all app state, coordinating services,
//  managing API keys, handling translations, and driving the UI.

import Foundation
import Combine
import AppKit
import SwiftUI  // For NavigationSplitViewVisibility

/// Main application state coordinator using ObservableObject pattern.
///
/// **Architecture Overview**:
/// AppState is the central hub that:
/// - Manages API key lifecycle (add, remove, activate, validate)
/// - Coordinates translation requests through APIClient
/// - Tracks usage via UsageTracker
/// - Provides reactive state updates to SwiftUI views
/// - Handles errors and user feedback
/// - Persists metadata to UserDefaults
///
/// **State Management Philosophy**:
/// - All state mutations happen on MainActor for UI safety
/// - Published properties trigger automatic UI updates
/// - Business logic is extracted to helper methods
/// - Services are accessed through their singletons
/// - Metadata stored in UserDefaults, sensitive data in Keychain
///
/// **Threading Model**:
/// - @MainActor ensures all state changes on main thread
/// - async methods coordinate with actor-isolated APIClient
/// - Combine publishers handle debouncing and subscriptions
///
/// **Usage**:
/// ```swift
/// @StateObject private var appState = AppState.shared
///
/// var body: some View {
///     TranslatorView()
///         .environmentObject(appState)
/// }
/// ```
@MainActor
final class AppState: ObservableObject {

    // MARK: - Singleton

    /// Shared singleton instance for app-wide state access
    ///
    /// Using a singleton ensures:
    /// - Single source of truth for all app state
    /// - Consistent state across all views
    /// - Simplified dependency injection
    /// - Easy access from SwiftUI environment
    static let shared = AppState()

    // MARK: - Published Properties - API Key Management

    /// All saved API keys (metadata only, actual keys in Keychain)
    ///
    /// **Data Flow**:
    /// 1. Load from UserDefaults on init
    /// 2. Verify each key exists in Keychain
    /// 3. Update array when keys are added/removed
    /// 4. Persist to UserDefaults on changes
    ///
    /// **Security**: Only stores metadata (labels, dates, settings).
    /// Actual API key strings are retrieved from Keychain at request time.
    @Published private(set) var apiKeys: [APIKey] = []

    /// Currently active API key for translations
    ///
    /// **Single Active Key Design**:
    /// Only one key is active at a time. When user switches keys:
    /// 1. Deactivate previous key in array
    /// 2. Activate new key
    /// 3. Update activeAPIKey reference
    /// 4. Stop usage tracking for old key
    /// 5. Start usage tracking for new key
    ///
    /// **nil State**: Indicates no keys configured (show onboarding)
    @Published private(set) var activeAPIKey: APIKey?

    // MARK: - Published Properties - Translation State

    /// Source text to translate (user input)
    ///
    /// **Binding**: Two-way bound to source text editor in UI
    /// **Real-Time**: When realTimeTranslationEnabled, changes trigger debounced translation
    /// **Sanitization**: Sanitized before API calls, not on assignment (preserve user input)
    @Published var sourceText: String = ""

    /// Target text (translation output, editable for bidirectional translation)
    ///
    /// **Updates**: Set by translate() method after successful API call
    /// **Editable**: User can edit to trigger reverse translation
    /// **Real-Time**: When edited, triggers reverse translation (target→source)
    /// **Clipboard**: Can be copied via copyTranslation()
    @Published var targetText: String = ""

    /// Selected source language (nil = auto-detect)
    ///
    /// **Auto-Detect**: nil means DeepL will detect source language automatically
    /// **Manual**: User can select specific language if auto-detect is wrong
    /// **API Mapping**: Converted to baseCode for API requests (EN not EN-US)
    @Published var sourceLanguage: Language? = nil

    /// Selected target language (default: English)
    ///
    /// **Required**: Must always have a value (API requires target language)
    /// **Regional Variants**: Must use specific variants (EN-US, PT-BR, etc.)
    /// **Persistence**: Saved to UserDefaults to remember user's choice
    @Published var targetLanguage: Language = .enUS

    /// Whether translation is in progress (source→target)
    ///
    /// **UI States**:
    /// - true: Show loading spinner, disable translate button
    /// - false: Enable translate button, hide spinner
    ///
    /// **Cancellation**: Set to false when translation completes or is cancelled
    @Published var isTranslating: Bool = false

    /// Whether reverse translation is in progress (target→source)
    ///
    /// **UI States**:
    /// - true: Show loading state in source editor
    /// - false: Normal state
    ///
    /// **Bidirectional**: Used when target text is edited to translate back to source
    @Published var isReverseTranslating: Bool = false

    /// Tracks which text box was last edited by user
    ///
    /// **Purpose**: Prevents infinite translation loops
    /// **Logic**: Only translate if edit came from user, not from API response
    @Published var lastEditedSide: EditSide = .source

    /// Which side of the translator was last edited
    enum EditSide {
        case source  // Left box (source text)
        case target  // Right box (target text)
    }

    /// Detected source language after auto-detect
    ///
    /// **Population**: Set by translate() when sourceLanguage is nil
    /// **Display**: Show "Detected: English" badge in UI
    /// **Reset**: Clear when sourceText changes or user sets explicit sourceLanguage
    @Published var detectedLanguage: Language?

    /// Enable real-time translation (debounced)
    ///
    /// **Behavior**:
    /// - false: User must click translate button manually
    /// - true: Typing triggers automatic translation after 500ms delay
    ///
    /// **Debouncing**: Uses Combine to prevent API spam on every keystroke
    /// **Performance**: May increase API usage, use with caution on free tier
    /// **Default**: Enabled by default for better UX, persisted to UserDefaults
    @Published var realTimeTranslationEnabled: Bool = true

    // MARK: - Published Properties - UI State

    /// Show onboarding modal for first-time setup
    ///
    /// **Trigger**: Set to true when no API keys exist
    /// **Flow**: Present modal → User adds key → Dismiss modal
    /// **Check**: Called during init via checkOnboardingNeeded()
    @Published var showOnboarding: Bool = false

    // MARK: - Sidebar Navigation State

    /// Currently selected sidebar item (translator, settings, or history)
    /// Determines which content view is displayed in the main content area
    /// Defaults to translator as the primary view
    @Published var selectedSidebarItem: SidebarItem = .translator

    /// Whether the sidebar/inspector is visible (user can toggle with Cmd+Option+S or Cmd+Option+I)
    /// Used with .inspector(isPresented:) modifier for right-side panel
    /// Defaults to false to maximize translator view screen space
    @Published var isSidebarVisible: Bool = false

    /// Translation history items (automatically cleaned up after 14 days)
    /// Managed by TranslationHistoryService
    @Published private(set) var translationHistory: [TranslationHistoryItem] = []

    /// Current error to display
    ///
    /// **Source**: Set by translate() or API key operations when errors occur
    /// **Presentation**: Shown in alert when showError becomes true
    /// **Clearing**: Set to nil when alert is dismissed
    @Published var currentError: APIError?

    /// Whether to show error alert
    ///
    /// **Binding**: Controls alert presentation in SwiftUI
    /// **Pattern**: Set to true when error occurs, SwiftUI presents alert
    /// **Reset**: SwiftUI sets to false when alert is dismissed
    @Published var showError: Bool = false

    /// Toast message to display temporarily
    ///
    /// **Auto-Dismiss**: Automatically cleared after 3 seconds via Combine
    /// **Use Cases**:
    /// - "Copied to clipboard"
    /// - "Switched to API key: Personal"
    /// - "Usage critical: 95% quota used"
    ///
    /// **Pattern**: Set string → Toast appears → Auto-clears after delay
    @Published var toastMessage: String?

    /// Whether app is fully initialized
    ///
    /// **Initialization Steps**:
    /// 1. Load API keys from UserDefaults
    /// 2. Verify Keychain access
    /// 3. Check onboarding needed
    /// 4. Setup Combine bindings
    /// 5. Set isInitialized = true
    ///
    /// **UI Usage**: Show splash screen until true, then show main UI
    @Published var isInitialized: Bool = false

    // MARK: - Services

    /// Usage tracking service for monitoring API quota
    ///
    /// **Responsibilities**:
    /// - Fetch usage stats from DeepL API
    /// - Track character usage per key
    /// - Provide warning levels (normal, warning, critical)
    /// - Auto-refresh usage data every 5 minutes
    let usageTracker = UsageTracker.shared

    // MARK: - Private Properties

    /// Keychain service for secure API key storage
    private let keychainService = KeychainService.shared

    /// Translation history service for managing translation history
    private let historyService = TranslationHistoryService.shared

    /// UserDefaults for persisting API key metadata
    private let defaults = UserDefaults.standard

    /// Storage key for API key metadata in UserDefaults
    private let keyMetadataStorageKey = "DeepLTranslator.APIKeyMetadata"

    /// Combine cancellables for subscription cleanup
    ///
    /// Stores subscriptions for:
    /// - Toast auto-dismiss timer
    /// - Real-time translation debouncer
    /// - Any other reactive bindings
    private var cancellables = Set<AnyCancellable>()

    /// Current translation task (for cancellation)
    ///
    /// **Purpose**: Store Task handle to cancel in-flight translations
    /// **Usage**: Cancel when user starts new translation or clears text
    /// **Memory**: Task is weak-captured, so no retain cycles
    private var translationTask: Task<Void, Never>?

    /// Current reverse translation task (for cancellation)
    ///
    /// **Purpose**: Store Task handle to cancel in-flight reverse translations
    /// **Usage**: Cancel when user edits target text again before previous completes
    /// **Bidirectional**: Separate from forward translation task
    private var reverseTranslationTask: Task<Void, Never>?

    // MARK: - Initialization

    /// Private initializer (enforces singleton pattern)
    ///
    /// **Initialization Sequence**:
    /// 1. loadAPIKeys() - Load metadata from UserDefaults, verify Keychain
    /// 2. checkOnboardingNeeded() - Show onboarding if no keys exist
    /// 3. setupBindings() - Configure Combine publishers
    /// 4. Set isInitialized = true - Signal app is ready
    ///
    /// **Thread Safety**: Marked @MainActor so all initialization on main thread
    private init() {
        loadAPIKeys()
        loadTranslationHistory()
        loadUserPreferences()
        checkOnboardingNeeded()
        setupBindings()
        isInitialized = true
    }

    // MARK: - API Key Management Methods

    /// Adds a new API key after validation
    ///
    /// **Flow**:
    /// 1. Validate key format (basic check)
    /// 2. Authenticate with DeepL API to verify key is valid
    /// 3. Detect whether free or pro tier
    /// 4. Save actual key to Keychain
    /// 5. Create APIKey metadata object
    /// 6. Add to apiKeys array
    /// 7. If first key, make it active
    /// 8. Persist metadata to UserDefaults
    /// 9. Start usage tracking if active
    ///
    /// **Validation**: Calls APIClient.validateKey() which tries both endpoints
    /// **Security**: API key string stored in Keychain, never in UserDefaults
    /// **UI Update**: Happens on MainActor, so UI updates automatically
    ///
    /// - Parameters:
    ///   - label: User-friendly name for the key (e.g., "Work Account")
    ///   - keyValue: The actual API key string from DeepL
    /// - Throws: APIError if validation fails or Keychain save fails
    func addAPIKey(label: String, keyValue: String) async throws {
        // 1. Validate key format (quick client-side check)
        guard keyValue.isValidAPIKeyFormat else {
            throw APIError.badRequest(message: "Invalid API key format. DeepL API keys should be 36+ characters.")
        }

        // 2. Validate with API and detect tier (with 15 second overall timeout)
        // This makes actual API calls to both Free and Pro endpoints
        // Returns (isValid, isFreeAPI) tuple
        let validationResult: (isValid: Bool, isFreeAPI: Bool) = try await withThrowingTaskGroup(of: (Bool, Bool).self) { group in
            // Task 1: Actual validation
            group.addTask {
                try await APIClient.shared.validateKey(keyValue)
            }

            // Task 2: Timeout after 15 seconds
            group.addTask {
                try await Task.sleep(nanoseconds: 15_000_000_000) // 15 seconds
                throw APIError.networkError(underlying: URLError(.timedOut))
            }

            // Return first successful result or throw first error
            guard let result = try await group.next() else {
                throw APIError.networkError(underlying: URLError(.timedOut))
            }
            group.cancelAll()
            return result
        }

        let (isValid, isFreeAPI) = validationResult
        guard isValid else {
            throw APIError.authenticationFailed
        }

        // 3. Create new APIKey instance with detected tier
        var newKey = APIKey(
            label: label.isEmpty ? "Untitled Key" : label,
            isFreeAPI: isFreeAPI,
            isActive: false  // Start inactive, activate later if needed
        )

        // 4. Save actual key to Keychain using UUID as identifier
        try keychainService.saveKey(keyValue, forID: newKey.id)

        // 5. If this is the first key, make it active automatically
        if apiKeys.isEmpty {
            newKey.isActive = true
            activeAPIKey = newKey
        }

        // 6. Add to keys array
        apiKeys.append(newKey)

        // 7. Persist metadata to UserDefaults
        persistKeyMetadata()

        // 8. Start usage tracking if this key is active
        if newKey.isActive {
            usageTracker.startAutoRefresh(for: newKey)
        }

        // 9. Dismiss onboarding if it was showing
        if showOnboarding {
            showOnboarding = false
        }

        // 10. Show success toast
        showToast("API key '\(newKey.label)' added successfully")
    }

    /// Removes an API key
    ///
    /// **Safety Checks**:
    /// - Prevent removing the only key (would break app)
    /// - If removing active key, activate another one first
    /// - Delete from Keychain AND apiKeys array
    ///
    /// **Cleanup**:
    /// - Stop usage tracking
    /// - Remove from Keychain
    /// - Remove from array
    /// - Persist updated metadata
    ///
    /// - Parameter key: The key to remove
    /// - Throws: KeychainError if deletion fails
    func removeAPIKey(_ key: APIKey) throws {
        // Safety check: Don't allow removing the last key
        // This would leave the app in an unusable state
        guard apiKeys.count > 1 else {
            showToast("Cannot remove the last API key")
            return
        }

        // If removing the active key, activate another one first
        if key.isActive, let nextKey = apiKeys.first(where: { $0.id != key.id }) {
            setActiveKey(nextKey)
        }

        // Stop usage tracking for this key
        usageTracker.stopAutoRefresh(for: key.id)

        // Delete from Keychain
        try keychainService.deleteKey(forID: key.id)

        // Remove from array
        apiKeys.removeAll { $0.id == key.id }

        // Persist updated metadata
        persistKeyMetadata()

        showToast("API key '\(key.label)' removed")
    }

    /// Sets a key as the active key for translations
    ///
    /// **Atomic Operation**:
    /// 1. Deactivate all keys
    /// 2. Activate selected key
    /// 3. Update activeAPIKey reference
    /// 4. Stop old usage tracking
    /// 5. Start new usage tracking
    /// 6. Persist changes
    ///
    /// **Usage Tracking**: Automatically manages UsageTracker subscriptions
    ///
    /// - Parameter key: The key to activate
    func setActiveKey(_ key: APIKey) {
        // Deactivate all keys first
        for index in apiKeys.indices {
            apiKeys[index].isActive = false
        }

        // Activate the selected key
        if let index = apiKeys.firstIndex(where: { $0.id == key.id }) {
            apiKeys[index].isActive = true
            activeAPIKey = apiKeys[index]

            // Stop usage tracking for all other keys
            usageTracker.stopAllAutoRefresh()

            // Start usage tracking for the new active key
            usageTracker.startAutoRefresh(for: apiKeys[index])

            // Persist the change
            persistKeyMetadata()

            showToast("Switched to '\(key.label)'")
        }
    }

    /// Updates the label of an existing key
    ///
    /// **Validation**: Ensures label is not empty after sanitization
    /// **Persistence**: Saves to UserDefaults after update
    /// **UI Update**: Automatic via @Published
    ///
    /// - Parameters:
    ///   - key: The key to update
    ///   - newLabel: The new label (will be sanitized)
    func updateKeyLabel(_ key: APIKey, newLabel: String) {
        let sanitizedLabel = newLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitizedLabel.isEmpty else {
            showToast("Label cannot be empty")
            return
        }

        // Find and update the key
        if let index = apiKeys.firstIndex(where: { $0.id == key.id }) {
            apiKeys[index].label = sanitizedLabel

            // Update activeAPIKey reference if this was the active key
            if apiKeys[index].isActive {
                activeAPIKey = apiKeys[index]
            }

            persistKeyMetadata()
            showToast("Label updated to '\(sanitizedLabel)'")
        }
    }

    /// Updates the actual API key value in Keychain
    ///
    /// **Use Case**: When an existing key becomes invalid (expired, revoked)
    /// and the user needs to enter a new key value while keeping the same label.
    ///
    /// **Flow**:
    /// 1. Validate new key format
    /// 2. Authenticate with DeepL API
    /// 3. Detect Free/Pro tier
    /// 4. Update Keychain with new key value
    /// 5. Update API tier if different
    /// 6. Persist metadata changes
    ///
    /// - Parameters:
    ///   - key: The existing APIKey to update
    ///   - newKeyValue: The new API key string from DeepL
    /// - Throws: APIError if validation fails
    func updateAPIKeyValue(_ key: APIKey, newKeyValue: String) async throws {
        // 1. Validate key format (quick client-side check)
        guard newKeyValue.isValidAPIKeyFormat else {
            throw APIError.badRequest(message: "Invalid API key format. DeepL API keys should be 36+ characters.")
        }

        // 2. Validate with API and detect tier (with 15 second overall timeout)
        let validationResult: (isValid: Bool, isFreeAPI: Bool) = try await withThrowingTaskGroup(of: (Bool, Bool).self) { group in
            // Task 1: Actual validation
            group.addTask {
                try await APIClient.shared.validateKey(newKeyValue)
            }

            // Task 2: Timeout after 15 seconds
            group.addTask {
                try await Task.sleep(nanoseconds: 15_000_000_000) // 15 seconds
                throw APIError.networkError(underlying: URLError(.timedOut))
            }

            // Return first successful result or throw first error
            guard let result = try await group.next() else {
                throw APIError.networkError(underlying: URLError(.timedOut))
            }
            group.cancelAll()
            return result
        }

        let (isValid, isFreeAPI) = validationResult
        guard isValid else {
            throw APIError.authenticationFailed
        }

        // 3. Update Keychain with new key value (using existing UUID)
        try keychainService.saveKey(newKeyValue, forID: key.id)

        // 4. Update API tier if different
        if let index = apiKeys.firstIndex(where: { $0.id == key.id }) {
            apiKeys[index].isFreeAPI = isFreeAPI

            // Update activeAPIKey reference if this was the active key
            if apiKeys[index].isActive {
                activeAPIKey = apiKeys[index]
            }

            persistKeyMetadata()
        }

        // 5. Refresh usage data with new key
        if key.isActive {
            usageTracker.stopAutoRefresh(for: key.id)
            if let updatedKey = apiKeys.first(where: { $0.id == key.id }) {
                usageTracker.startAutoRefresh(for: updatedKey)
            }
        }

        showToast("API key '\(key.label)' updated successfully")
    }

    /// Suggests an alternative key when current is exhausted
    ///
    /// **Selection Criteria**:
    /// 1. Must not be the current active key
    /// 2. Must have usage below critical threshold (95%)
    /// 3. Prefers keys with lower usage percentage
    /// 4. Free keys preferred over Pro (don't waste paid quota)
    ///
    /// **Use Cases**:
    /// - Quota exceeded error: Suggest switching
    /// - Usage critical warning: Proactively suggest
    ///
    /// - Returns: An alternative APIKey or nil if none available
    func suggestAlternativeKey() -> APIKey? {
        // Filter out current active key and exhausted keys
        let alternatives = apiKeys.filter { key in
            // Not the active key
            guard key.id != activeAPIKey?.id else { return false }

            // Has available quota (below critical threshold)
            let warningLevel = usageTracker.warningLevel(for: key.id)
            return warningLevel != .critical
        }

        // Sort by usage percentage (lowest first)
        let sorted = alternatives.sorted { key1, key2 in
            let usage1 = usageTracker.usagePercentage(for: key1.id)
            let usage2 = usageTracker.usagePercentage(for: key2.id)
            return usage1 < usage2
        }

        return sorted.first
    }

    // MARK: - Translation Methods

    /// Performs translation of source text
    ///
    /// **Flow**:
    /// 1. Validate input (not empty, API key exists)
    /// 2. Sanitize source text
    /// 3. Cancel any in-progress translation
    /// 4. Set loading state
    /// 5. Call APIClient.translate()
    /// 6. Update targetText with result
    /// 7. Update detectedLanguage if auto-detect
    /// 8. Refresh usage stats
    /// 9. Check for key switch suggestion
    /// 10. Handle errors with user feedback
    ///
    /// **Error Handling**:
    /// - Quota exceeded: Auto-switch to alternative key if available
    /// - Auth failed: Show error, suggest checking key
    /// - Network error: Show retry suggestion
    ///
    /// **Thread Safety**: All UI updates on MainActor
    func translate() async {
        // 1. Sanitize and validate input
        let text = sourceText.sanitizedForTranslation
        guard !text.isEmpty else {
            // Silently ignore empty input (not an error)
            return
        }

        // 2. Ensure we have an active API key
        guard let apiKey = activeAPIKey else {
            currentError = .noAPIKeyConfigured
            showError = true
            showOnboarding = true
            return
        }

        // 3. Cancel any in-flight translation
        translationTask?.cancel()

        // 4. Set loading state
        isTranslating = true
        currentError = nil

        // 5. Create new translation task
        translationTask = Task { @MainActor in
            do {
                // Make API call through APIClient actor
                let response = try await APIClient.shared.translate(
                    text: [text],
                    targetLanguage: targetLanguage,
                    sourceLanguage: sourceLanguage,
                    apiKey: apiKey
                )

                // Check if task was cancelled
                guard !Task.isCancelled else {
                    isTranslating = false
                    return
                }

                // 6. Update result
                if let translation = response.translations.first {
                    targetText = translation.text

                    // 7. Update detected language if auto-detect was used
                    if sourceLanguage == nil {
                        detectedLanguage = Language(rawValue: translation.detectedSourceLanguage)
                            ?? Language(fromBaseCode: translation.detectedSourceLanguage)
                    }

                    // 8. Add to translation history
                    historyService.addTranslation(
                        source: text,
                        target: translation.text,
                        sourceLang: sourceLanguage,
                        targetLang: targetLanguage
                    )
                    translationHistory = historyService.loadHistory()
                }

                // 9. Refresh usage stats in background
                Task {
                    await usageTracker.refreshUsage(for: apiKey)

                    // 9. Check if key switch needed
                    if usageTracker.shouldSuggestKeySwitch(for: apiKey.id),
                       let alternative = suggestAlternativeKey() {
                        await MainActor.run {
                            showToast("Usage critical (95%+). Consider switching to '\(alternative.label)'")
                        }
                    }
                }

                isTranslating = false

            } catch let error as APIError {
                // Handle API errors with user-friendly messages
                currentError = error
                showError = true
                isTranslating = false

                // Auto-switch on quota exceeded if alternative available
                if error.suggestsKeySwitch, let alternative = suggestAlternativeKey() {
                    showToast("Quota exhausted. Switching to '\(alternative.label)'")
                    setActiveKey(alternative)
                }

            } catch {
                // Wrap unexpected errors
                currentError = .networkError(underlying: error)
                showError = true
                isTranslating = false
            }
        }
    }

    /// Reverse translation: translates from target→source (bidirectional editing)
    ///
    /// **Direction**: Target text (right) → Source text (left)
    /// **Use Case**: User edits target text and wants to see corresponding source
    /// **API Call**: Uses targetText as source, sourceLanguage as target
    /// **State**: Uses isReverseTranslating flag, separate from regular translation
    ///
    /// **Example**:
    /// - User edits German translation to "Guten Tag"
    /// - Reverse translates to English: "Good day"
    /// - Updates source text automatically
    ///
    /// **Loop Prevention**: Only called when lastEditedSide == .target
    func reverseTranslate() async {
        // 1. Sanitize and validate input
        let text = targetText.sanitizedForTranslation
        guard !text.isEmpty else {
            return
        }

        // 2. Ensure we have an active API key
        guard let apiKey = activeAPIKey else {
            currentError = .noAPIKeyConfigured
            showError = true
            showOnboarding = true
            return
        }

        // 3. Determine reverse translation target
        // If source language is set, use it as target for reverse translation
        // If it's nil (auto-detect), we can't reverse translate reliably
        guard let reverseTarget = sourceLanguage else {
            // Can't reverse translate if source was auto-detected
            // Would need to detect what language the target is in first
            return
        }

        // 4. Cancel any in-flight reverse translation
        reverseTranslationTask?.cancel()

        // 5. Set loading state
        isReverseTranslating = true
        currentError = nil

        // 6. Create new reverse translation task
        reverseTranslationTask = Task { @MainActor in
            do {
                // Make API call (target→source direction)
                let response = try await APIClient.shared.translate(
                    text: [text],
                    targetLanguage: reverseTarget,  // Original source becomes target
                    sourceLanguage: targetLanguage, // Original target becomes source
                    apiKey: apiKey
                )

                // Check if task was cancelled
                guard !Task.isCancelled else {
                    isReverseTranslating = false
                    return
                }

                // 7. Update source text with reverse translation
                if let translation = response.translations.first {
                    sourceText = translation.text

                    // 7.1 Add reverse translation to history
                    // Source: what was in target (translated text)
                    // Target: the result (back-translated text)
                    historyService.addTranslation(
                        source: text,
                        target: translation.text,
                        sourceLang: targetLanguage,
                        targetLang: reverseTarget
                    )
                    translationHistory = historyService.loadHistory()
                }

                // 8. Refresh usage stats
                Task {
                    await usageTracker.refreshUsage(for: apiKey)
                }

                isReverseTranslating = false

            } catch let error as APIError {
                currentError = error
                showError = true
                isReverseTranslating = false

            } catch {
                currentError = .networkError(underlying: error)
                showError = true
                isReverseTranslating = false
            }
        }
    }

    /// Copies translated text to clipboard
    ///
    /// **macOS API**: Uses NSPasteboard for clipboard access
    /// **Validation**: Only copies if targetText is not empty
    /// **Feedback**: Shows toast notification on success
    func copyTranslation() {
        guard !targetText.isEmpty else {
            showToast("No translation to copy")
            return
        }

        // Copy to macOS clipboard
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(targetText, forType: .string)

        showToast("Copied to clipboard")
    }

    /// Clears source and translated text
    ///
    /// **Cleanup**:
    /// - Clear source text
    /// - Clear translated text
    /// - Clear detected language
    /// - Cancel in-progress translation
    ///
    /// **Use Case**: "Clear All" button, reset for new translation
    func clearAll() {
        // Cancel any in-progress translations
        translationTask?.cancel()
        reverseTranslationTask?.cancel()

        sourceText = ""
        targetText = ""
        detectedLanguage = nil
        isTranslating = false
        isReverseTranslating = false

        showToast("Cleared")
    }

    /// Swaps source and target languages and text
    ///
    /// **Flow**:
    /// 1. Store current values
    /// 2. Swap languages (target ↔ detected/source)
    /// 3. Swap text (source ↔ translated)
    /// 4. Optionally auto-translate again
    ///
    /// **Edge Cases**:
    /// - If no detected language, use target as new source
    /// - If languages are incompatible, show error
    /// - If translated text is empty, only swap languages
    ///
    /// **Use Case**: "Swap Languages" button for reverse translation
    func swapLanguages() {
        // Determine the current source language (detected or explicitly set)
        let currentSource = detectedLanguage ?? sourceLanguage

        // Can't swap if we don't know the source language
        guard let currentSource = currentSource else {
            showToast("Cannot swap: no source language detected")
            return
        }

        // Swap languages
        let newTarget = currentSource
        let newSource = targetLanguage

        // Update languages
        sourceLanguage = newSource
        targetLanguage = newTarget
        detectedLanguage = nil

        // Swap text if we have translated text
        if !targetText.isEmpty {
            let temp = sourceText
            sourceText = targetText
            targetText = temp
        }

        showToast("Languages swapped")
    }

    /// Cancels any in-progress translation
    ///
    /// **Use Cases**:
    /// - User clicks cancel button
    /// - User starts typing new text while translation in progress
    /// - App is closing
    func cancelTranslation() {
        translationTask?.cancel()
        translationTask = nil
        isTranslating = false
    }

    // MARK: - Private Helper Methods

    /// Loads API key metadata from UserDefaults and verifies Keychain
    ///
    /// **Process**:
    /// 1. Load metadata array from UserDefaults
    /// 2. Decode JSON to [APIKey.Metadata]
    /// 3. Convert to [APIKey] objects
    /// 4. Verify each key exists in Keychain (remove if missing)
    /// 5. Update apiKeys array
    /// 6. Set activeAPIKey to the active one
    ///
    /// **Defensive**:
    /// - Handles missing/corrupted UserDefaults data
    /// - Removes metadata for keys missing from Keychain
    /// - Ensures exactly one key is active (or none)
    private func loadAPIKeys() {
        // Load raw data from UserDefaults
        guard let data = defaults.data(forKey: keyMetadataStorageKey) else {
            // No keys saved yet (first launch or data was cleared)
            print("[AppState] No API key metadata found - first launch or data cleared")
            return
        }

        do {
            // Decode metadata array
            let metadataArray = try JSONDecoder().decode([APIKey.Metadata].self, from: data)

            // Convert to APIKey objects and verify Keychain
            var validKeys: [APIKey] = []

            for metadata in metadataArray {
                // Verify key exists in Keychain
                if keychainService.keyExists(forID: metadata.id) {
                    validKeys.append(metadata.toAPIKey())
                } else {
                    // Key metadata exists but actual key is missing from Keychain
                    // This can happen if Keychain was cleared or key was deleted externally
                    print("[AppState] Warning: Key \(metadata.id) in metadata but missing from Keychain")
                }
            }

            // Update array
            apiKeys = validKeys

            // Set active key reference
            activeAPIKey = validKeys.first(where: { $0.isActive })

            // Ensure exactly one key is active (if we have keys)
            if !validKeys.isEmpty && activeAPIKey == nil {
                // No active key, activate the first one
                if let firstKey = validKeys.first {
                    setActiveKey(firstKey)
                }
            }

            print("[AppState] Loaded \(validKeys.count) API keys successfully")

            // If we had metadata but all keys are missing from Keychain, clean up the stale metadata
            if validKeys.isEmpty && !metadataArray.isEmpty {
                print("[AppState] All keys missing from Keychain, clearing stale metadata")
                defaults.removeObject(forKey: keyMetadataStorageKey)
            }

        } catch {
            print("[AppState] Failed to decode API key metadata: \(error.localizedDescription)")
            // Clear corrupted metadata to allow fresh start
            defaults.removeObject(forKey: keyMetadataStorageKey)
            apiKeys = []
        }
    }

    /// Persists API key metadata to UserDefaults
    ///
    /// **What's Saved**: Only metadata (labels, dates, settings)
    /// **What's NOT Saved**: Actual API key strings (those stay in Keychain)
    /// **Format**: JSON array of APIKey.Metadata
    ///
    /// **Called After**:
    /// - Adding a key
    /// - Removing a key
    /// - Updating a label
    /// - Activating a different key
    private func persistKeyMetadata() {
        // Convert APIKey objects to metadata
        let metadataArray = apiKeys.map { $0.metadata }

        do {
            // Encode to JSON
            let data = try JSONEncoder().encode(metadataArray)

            // Save to UserDefaults
            defaults.set(data, forKey: keyMetadataStorageKey)

            // Force immediate write to disk
            defaults.synchronize()

            print("[AppState] Persisted \(metadataArray.count) API key(s) to UserDefaults")

        } catch {
            print("[AppState] Failed to persist API key metadata: \(error.localizedDescription)")
        }
    }

    /// Checks if onboarding is needed (no API keys)
    ///
    /// **Trigger**: Called during initialization
    /// **Condition**: Show onboarding if apiKeys array is empty
    /// **UI Flow**: Onboarding modal → User adds key → Modal dismissed
    private func checkOnboardingNeeded() {
        showOnboarding = apiKeys.isEmpty
    }

    /// Sets up Combine bindings (toast auto-dismiss, real-time translation)
    ///
    /// **Bindings Configured**:
    /// 1. Toast auto-dismiss after 3 seconds
    /// 2. Real-time translation debouncing (500ms)
    ///
    /// **Memory Management**: Subscriptions stored in cancellables set
    private func setupBindings() {
        setupToastAutoDismiss()
        setupRealTimeTranslation()
    }

    /// Configures toast message auto-dismiss after 3 seconds
    ///
    /// **Pattern**:
    /// - toastMessage set to string → Toast shows
    /// - After 3 seconds → toastMessage set to nil → Toast hides
    ///
    /// **Implementation**: Combine publisher with delay operator
    private func setupToastAutoDismiss() {
        $toastMessage
            .compactMap { $0 }  // Only emit non-nil values
            .delay(for: .seconds(3), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.toastMessage = nil
            }
            .store(in: &cancellables)
    }

    /// Handles real-time translation with debouncing
    ///
    /// **Debouncing Strategy**:
    /// - Wait 500ms after last keystroke before translating
    /// - Prevents API spam on every character typed
    /// - Cancels pending translations if user keeps typing
    ///
    /// **Conditions**:
    /// - Only active when realTimeTranslationEnabled is true
    /// - Only triggers if text actually changed
    /// - Skips empty text (no API call needed)
    ///
    /// **Performance**: Uses Combine for efficient reactive updates
    private func setupRealTimeTranslation() {
        $sourceText
            .combineLatest($realTimeTranslationEnabled)
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .filter { _, enabled in enabled }  // Only when enabled
            .map { text, _ in text }
            .removeDuplicates()  // Skip if text hasn't changed
            .sink { [weak self] text in
                guard let self = self else { return }
                // Only translate if we have actual text
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return
                }
                Task {
                    await self.translate()
                }
            }
            .store(in: &cancellables)

        // Clear translated text when source text becomes empty
        $sourceText
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self = self else { return }
                if text.isEmpty {
                    self.targetText = ""
                    self.detectedLanguage = nil
                }
            }
            .store(in: &cancellables)

        // MARK: - Reverse Translation (Target→Source)

        // Trigger reverse translation when target text is edited
        $targetText
            .combineLatest($realTimeTranslationEnabled, $lastEditedSide)
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .filter { _, enabled, side in enabled && side == .target }  // Only when enabled and target was edited
            .map { text, _, _ in text }
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self = self else { return }
                // Only reverse translate if we have actual text
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return
                }
                Task {
                    await self.reverseTranslate()
                }
            }
            .store(in: &cancellables)

        // Clear source text when target text becomes empty
        $targetText
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self = self else { return }
                if text.isEmpty && self.lastEditedSide == .target {
                    self.sourceText = ""
                }
            }
            .store(in: &cancellables)
    }

    /// Shows a temporary toast message
    ///
    /// **Duration**: 3 seconds (auto-dismissed by setupToastAutoDismiss)
    /// **UI**: Shows at bottom/top of window with animation
    /// **Multiple Toasts**: New toast replaces previous one immediately
    ///
    /// - Parameter message: The message to display
    func showToast(_ message: String) {
        toastMessage = message
    }
}

// MARK: - Convenience Methods

extension AppState {
    /// Resets all translation state (for testing or manual reset)
    ///
    /// **Does NOT**:
    /// - Remove API keys
    /// - Change active key
    /// - Clear usage data
    ///
    /// **Does Clear**:
    /// - Source and translated text
    /// - Detected language
    /// - Error states
    /// - In-progress translations
    func resetTranslationState() {
        cancelTranslation()
        sourceText = ""
        targetText = ""
        detectedLanguage = nil
        currentError = nil
        showError = false
    }

    /// Whether the app is ready to translate
    ///
    /// **Requirements**:
    /// - Has at least one API key
    /// - Has an active API key
    /// - Not currently translating
    ///
    /// **Use Case**: Enable/disable translate button
    var canTranslate: Bool {
        return activeAPIKey != nil && !isTranslating
    }

    /// Character count of current source text (sanitized)
    ///
    /// **Use Case**: Show character count in UI
    /// **Accuracy**: Uses same sanitization as translate() for accurate billing estimate
    var sourceCharacterCount: Int {
        sourceText.sanitizedForTranslation.count
    }

    /// Whether there's translated text available to copy
    var hasTranslation: Bool {
        !targetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Translation History Methods

    /// Loads translation history from persistent storage
    ///
    /// **Side Effects**:
    /// - Automatically removes expired items (14+ days old)
    /// - Updates translationHistory published property
    ///
    /// **Called**: On app initialization
    private func loadTranslationHistory() {
        translationHistory = historyService.loadHistory()
    }

    /// Loads user preferences from UserDefaults
    ///
    /// **Called**: On app initialization
    /// **Behavior**:
    /// - Loads real-time translation preference from UserDefaults
    /// - Defaults to `true` (enabled) if no saved preference exists (first launch)
    /// - Loads target language preference from UserDefaults
    /// - Defaults to English (EN-US) if no saved preference exists
    /// - Persists default values for future launches
    private func loadUserPreferences() {
        // Load real-time translation preference (default: true)
        if let savedValue = defaults.object(forKey: Constants.UserDefaultsKeys.realTimeTranslationEnabled) as? Bool {
            realTimeTranslationEnabled = savedValue
        } else {
            // First launch - default to enabled for better UX
            realTimeTranslationEnabled = true
            defaults.set(true, forKey: Constants.UserDefaultsKeys.realTimeTranslationEnabled)
        }

        // Load target language preference (default: EN-US)
        if let savedLanguageCode = defaults.string(forKey: Constants.UserDefaultsKeys.selectedTargetLanguage),
           let savedLanguage = Language(rawValue: savedLanguageCode) {
            targetLanguage = savedLanguage
        } else {
            // First launch - default to English (American)
            targetLanguage = .enUS
            defaults.set(Language.enUS.rawValue, forKey: Constants.UserDefaultsKeys.selectedTargetLanguage)
        }
    }

    /// Updates real-time translation setting and persists to UserDefaults
    ///
    /// **Usage**: Called from Settings > Preferences toggle
    ///
    /// - Parameter enabled: Whether real-time translation should be enabled
    ///
    /// **Side Effects**:
    /// - Updates `realTimeTranslationEnabled` published property
    /// - Saves setting to UserDefaults for persistence
    /// - Shows toast notification with current state
    func setRealTimeTranslation(enabled: Bool) {
        realTimeTranslationEnabled = enabled
        defaults.set(enabled, forKey: Constants.UserDefaultsKeys.realTimeTranslationEnabled)
        showToast(enabled ? "Real-time translation enabled" : "Real-time translation disabled")
    }

    /// Updates target language selection and persists to UserDefaults
    ///
    /// **Usage**: Called when user changes target language from language selector
    ///
    /// - Parameter language: The new target language
    ///
    /// **Side Effects**:
    /// - Updates `targetLanguage` published property
    /// - Saves selection to UserDefaults for persistence across app launches
    func setTargetLanguage(_ language: Language) {
        targetLanguage = language
        defaults.set(language.rawValue, forKey: Constants.UserDefaultsKeys.selectedTargetLanguage)
    }

    /// Deletes a single translation from history
    ///
    /// - Parameter item: The translation item to delete
    func deleteHistoryItem(_ item: TranslationHistoryItem) {
        historyService.deleteItem(item)
        translationHistory = historyService.loadHistory()
    }

    /// Deletes multiple translations from history
    ///
    /// - Parameter ids: Set of translation IDs to delete
    func deleteHistoryItems(_ ids: Set<UUID>) {
        historyService.deleteItems(ids)
        translationHistory = historyService.loadHistory()
    }

    /// Clears all translation history
    ///
    /// **Warning**: This permanently deletes all history.
    /// Shows a toast notification after clearing.
    func clearAllHistory() {
        historyService.deleteAll()
        translationHistory = []
        showToast("All history cleared")
    }
}

// MARK: - Debug Helpers

#if DEBUG
extension AppState {
    /// Adds a mock API key for testing (only in debug builds)
    ///
    /// **Usage**: SwiftUI Previews, UI testing, unit tests
    /// **Warning**: Does NOT validate with real API
    func addMockAPIKey(label: String = "Test Key", isFree: Bool = true) {
        let mockKey = APIKey(
            label: label,
            isFreeAPI: isFree,
            isActive: apiKeys.isEmpty
        )

        apiKeys.append(mockKey)

        if mockKey.isActive {
            activeAPIKey = mockKey
        }

        persistKeyMetadata()
    }

    /// Simulates a translation for testing UI
    func mockTranslate(result: String) {
        targetText = result
        detectedLanguage = .enUS
    }
}
#endif
