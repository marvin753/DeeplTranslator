import Foundation
import Combine

/// Tracks character usage per API key with persistence and warnings
///
/// This service monitors DeepL API character usage across multiple keys, providing:
/// - Persistent storage of usage data via UserDefaults
/// - Reactive UI updates through Combine's @Published properties
/// - Automatic periodic refresh to keep usage data current
/// - Warning levels to alert users when approaching limits
///
/// Usage:
/// ```swift
/// // Refresh usage for a specific key
/// await UsageTracker.shared.refreshUsage(for: apiKey)
///
/// // Start auto-refresh (5 minute intervals)
/// UsageTracker.shared.startAutoRefresh(for: apiKey)
///
/// // Check warning level
/// let level = UsageTracker.shared.warningLevel(for: keyID)
/// ```
@MainActor
final class UsageTracker: ObservableObject {
    static let shared = UsageTracker()

    // MARK: - Published Properties

    /// Usage data indexed by API key UUID
    /// Updates trigger UI refresh for any observers
    @Published private(set) var usageByKeyID: [UUID: UsageResponse] = [:]

    /// Whether currently fetching usage data from the API
    /// Use this to show loading indicators in UI
    @Published private(set) var isRefreshing: Bool = false

    /// Last successful refresh timestamp
    /// Helps determine if data is stale
    @Published private(set) var lastRefreshDate: Date?

    // MARK: - Configuration

    /// Warning threshold (80% of limit)
    /// Once usage exceeds this, show orange warning to user
    let warningThreshold: Double = 0.8

    /// Critical threshold (95% of limit)
    /// Once usage exceeds this, show red alert and suggest key switch
    let criticalThreshold: Double = 0.95

    /// Auto-refresh interval (5 minutes)
    /// Balance between data freshness and API call frequency
    let refreshInterval: TimeInterval = 300

    // MARK: - Private Properties

    /// UserDefaults instance for persisting usage data
    private let defaults = UserDefaults.standard

    /// Storage key for UserDefaults
    private let storageKey = "DeepLTranslator.UsageData"

    /// Active refresh timers indexed by API key UUID
    /// Each timer periodically fetches fresh usage data
    private var refreshTimers: [UUID: Timer] = [:]

    /// Combine cancellables for subscription management
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    private init() {
        loadPersistedUsage()
    }

    // MARK: - Public Methods

    /// Refreshes usage data from the API for a given key
    ///
    /// This method:
    /// 1. Sets isRefreshing flag for UI loading states
    /// 2. Calls APIClient to fetch current usage from DeepL
    /// 3. Updates the usageByKeyID dictionary on MainActor
    /// 4. Persists updated data to UserDefaults
    /// 5. Updates lastRefreshDate timestamp
    ///
    /// - Parameter apiKey: The API key to refresh usage for
    /// - Note: Updates usageByKeyID and persists to disk
    func refreshUsage(for apiKey: APIKey) async {
        // Set refreshing flag on main thread for UI
        await MainActor.run {
            isRefreshing = true
        }

        do {
            // Fetch usage from DeepL API via APIClient actor
            let usage = try await APIClient.shared.fetchUsage(apiKey: apiKey)

            // Update state on MainActor since we're modifying @Published properties
            await MainActor.run {
                usageByKeyID[apiKey.id] = usage
                lastRefreshDate = Date()
                isRefreshing = false

                // Persist updated usage to disk
                persistUsage()
            }
        } catch {
            // Clear refreshing flag even on error
            await MainActor.run {
                isRefreshing = false
            }
            print("Failed to refresh usage for key \(apiKey.id): \(error.localizedDescription)")
        }
    }

    /// Gets cached usage for a key
    ///
    /// Returns the most recently fetched usage data without making an API call.
    /// Use this for immediate access to usage stats in UI.
    ///
    /// - Parameter keyID: The UUID of the API key
    /// - Returns: Cached UsageResponse or nil if not available
    func getUsage(for keyID: UUID) -> UsageResponse? {
        return usageByKeyID[keyID]
    }

    /// Gets usage percentage for a key
    ///
    /// Calculates the ratio of used characters to the total limit.
    /// Values can exceed 1.0 if the user has gone over their limit.
    ///
    /// - Parameter keyID: The UUID of the API key
    /// - Returns: Percentage (0.0 to 1.0+), or 0.0 if no data available
    func usagePercentage(for keyID: UUID) -> Double {
        guard let usage = usageByKeyID[keyID] else {
            return 0.0
        }

        // Avoid division by zero for keys with no limit data
        guard usage.characterLimit > 0 else {
            return 0.0
        }

        return Double(usage.characterCount) / Double(usage.characterLimit)
    }

    /// Determines warning level for a key's usage
    ///
    /// Uses percentage thresholds to categorize usage:
    /// - normal: < 80% (green, safe to use)
    /// - warning: 80-95% (orange, approaching limit)
    /// - critical: > 95% (red, should switch keys)
    ///
    /// - Parameter keyID: The UUID of the API key
    /// - Returns: WarningLevel enum value
    func warningLevel(for keyID: UUID) -> WarningLevel {
        let percentage = usagePercentage(for: keyID)

        if percentage >= criticalThreshold {
            return .critical
        } else if percentage >= warningThreshold {
            return .warning
        } else {
            return .normal
        }
    }

    /// Returns true if usage is critical and user should switch keys
    ///
    /// When this returns true, UI should:
    /// - Display prominent warning
    /// - Suggest switching to another API key
    /// - Optionally auto-switch if multiple keys available
    ///
    /// - Parameter keyID: The UUID of the API key
    /// - Returns: Bool indicating if a key switch is recommended
    func shouldSuggestKeySwitch(for keyID: UUID) -> Bool {
        return warningLevel(for: keyID) == .critical
    }

    /// Starts periodic usage refresh for a key
    ///
    /// Creates a repeating timer that fetches fresh usage data at the specified interval.
    /// Only one timer per key is maintained - calling this multiple times will replace
    /// the existing timer.
    ///
    /// Important: Remember to call stopAutoRefresh() when the key is no longer active
    /// to avoid unnecessary API calls and timer leaks.
    ///
    /// - Parameters:
    ///   - apiKey: The API key to monitor
    ///   - interval: Refresh interval in seconds (default 5 minutes)
    func startAutoRefresh(for apiKey: APIKey, interval: TimeInterval = 300) {
        // Stop any existing timer for this key first
        stopAutoRefresh(for: apiKey.id)

        // Do an immediate refresh
        Task {
            await refreshUsage(for: apiKey)
        }

        // Create repeating timer for periodic refresh
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task {
                await self?.refreshUsage(for: apiKey)
            }
        }

        // Store timer for later cleanup
        refreshTimers[apiKey.id] = timer
    }

    /// Stops auto-refresh for a key
    ///
    /// Invalidates and removes the timer for the specified key.
    /// Call this when:
    /// - Key is deleted from the app
    /// - User switches to a different key
    /// - App enters background (to save battery)
    ///
    /// - Parameter keyID: The UUID to stop monitoring
    func stopAutoRefresh(for keyID: UUID) {
        refreshTimers[keyID]?.invalidate()
        refreshTimers.removeValue(forKey: keyID)
    }

    /// Stops all auto-refresh timers
    ///
    /// Convenience method to clean up all timers at once.
    /// Useful when:
    /// - App is terminating
    /// - User logs out
    /// - Entering background mode
    func stopAllAutoRefresh() {
        for (_, timer) in refreshTimers {
            timer.invalidate()
        }
        refreshTimers.removeAll()
    }

    // MARK: - Private Methods

    /// Persists usage data to UserDefaults
    ///
    /// Converts UsageResponse objects to a simpler StorableUsage format for efficient storage.
    /// Only stores essential data: character count, limit, and last update time.
    /// This reduces storage size and avoids persisting transient data.
    private func persistUsage() {
        // Convert UsageResponse to StorableUsage for UserDefaults
        var storableData: [String: StorableUsage] = [:]

        for (keyID, usage) in usageByKeyID {
            let storable = StorableUsage(
                characterCount: usage.characterCount,
                characterLimit: usage.characterLimit,
                lastUpdated: Date()
            )
            storableData[keyID.uuidString] = storable
        }

        // Encode and save to UserDefaults
        do {
            let encoded = try JSONEncoder().encode(storableData)
            defaults.set(encoded, forKey: storageKey)
        } catch {
            print("Failed to persist usage data: \(error.localizedDescription)")
        }
    }

    /// Loads persisted usage data from UserDefaults
    ///
    /// Called during initialization to restore previously saved usage data.
    /// This allows the app to show usage stats immediately without waiting for API calls.
    /// Data may be stale, so UI should still trigger a refresh for current data.
    private func loadPersistedUsage() {
        guard let data = defaults.data(forKey: storageKey) else {
            return
        }

        do {
            let decoded = try JSONDecoder().decode([String: StorableUsage].self, from: data)

            // Convert StorableUsage back to UsageResponse
            for (keyIDString, storable) in decoded {
                guard let keyID = UUID(uuidString: keyIDString) else {
                    continue
                }

                let usage = UsageResponse(
                    characterCount: storable.characterCount,
                    characterLimit: storable.characterLimit
                )

                usageByKeyID[keyID] = usage
            }

            // Set last refresh to when data was stored
            // Note: This may be inaccurate if we don't persist lastRefreshDate,
            // but it gives users a sense of data age
            if let firstStorable = decoded.values.first {
                lastRefreshDate = firstStorable.lastUpdated
            }
        } catch {
            print("Failed to load persisted usage data: \(error.localizedDescription)")
        }
    }

    // MARK: - Storable Usage Model

    /// Simplified usage model for UserDefaults storage
    ///
    /// This struct contains only the essential data needed for persistence.
    /// We don't store the full UsageResponse to avoid storing unnecessary data
    /// and to decouple storage format from API response structure.
    private struct StorableUsage: Codable {
        let characterCount: Int
        let characterLimit: Int
        let lastUpdated: Date
    }
}

// MARK: - Warning Level

/// Categorizes API key usage into severity levels
///
/// Used to provide visual feedback and determine when to alert users
/// about approaching their character limits.
enum WarningLevel: String, CaseIterable {
    /// Usage is below 80% of limit (safe)
    case normal

    /// Usage is between 80-95% of limit (caution)
    case warning

    /// Usage exceeds 95% of limit (urgent)
    case critical

    /// Color name for SwiftUI color assets
    ///
    /// Maps to semantic colors that should be defined in Assets catalog:
    /// - normal: green (success)
    /// - warning: orange (caution)
    /// - critical: red (danger)
    var colorName: String {
        switch self {
        case .normal: return "green"
        case .warning: return "orange"
        case .critical: return "red"
        }
    }

    /// SF Symbol name for status icon
    ///
    /// Provides consistent iconography across macOS:
    /// - normal: checkmark in circle (all good)
    /// - warning: exclamation triangle (pay attention)
    /// - critical: X in octagon (stop/danger)
    var iconName: String {
        switch self {
        case .normal: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .critical: return "xmark.octagon.fill"
        }
    }

    /// User-facing description
    ///
    /// Short text explaining the warning level for display in UI
    var description: String {
        switch self {
        case .normal: return "Usage is within normal limits"
        case .warning: return "Approaching character limit"
        case .critical: return "Near or at character limit"
        }
    }
}
