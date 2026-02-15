//
//  APIError.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Represents all possible errors that can occur when interacting with the DeepL API.
///
/// **Error Handling Strategy**:
/// This enum consolidates network errors, API errors, and parsing errors into a single
/// type for consistent error handling throughout the app.
///
/// **Design Decisions**:
/// - Conforms to `LocalizedError` for user-friendly error messages
/// - Each case maps to specific HTTP status codes or error conditions
/// - Includes associated values for detailed error context
/// - Provides computed properties for UI decisions (e.g., should suggest key switching)
///
/// **Usage Example**:
/// ```swift
/// do {
///     let response = try await translationService.translate(text)
/// } catch let error as APIError {
///     // Show user-friendly error
///     showAlert(title: "Translation Failed", message: error.errorDescription)
///
///     // Suggest key switching if quota exceeded
///     if error.suggestsKeySwitch {
///         showKeySwitchPrompt()
///     }
/// }
/// ```
enum APIError: Error {

    // MARK: - Cases

    /// HTTP 400 - Bad Request
    ///
    /// **Causes**:
    /// - Invalid request parameters (e.g., unsupported language code)
    /// - Malformed JSON in request body
    /// - Missing required fields (e.g., no target language)
    /// - Text exceeds 30,000 byte limit per entry
    ///
    /// **API Response Example**:
    /// ```json
    /// {
    ///   "message": "Value for 'target_lang' not supported."
    /// }
    /// ```
    ///
    /// **User Action**: Fix the request (usually a programming error, not user error)
    case badRequest(message: String)

    /// HTTP 403 - Forbidden (Authentication Failed)
    ///
    /// **Causes**:
    /// - Invalid API key
    /// - API key has been revoked
    /// - Missing Authorization header
    /// - Wrong endpoint for key type (e.g., free key on pro endpoint)
    ///
    /// **API Response**: Returns HTTP 403 with no body or generic message
    ///
    /// **User Action**: Check API key, re-enter it, or verify key is still active on DeepL account
    case authenticationFailed

    /// HTTP 456 - Quota Exceeded
    ///
    /// **Causes**:
    /// - Free API: Used all 500,000 characters for the month
    /// - Pro API: Exceeded subscription character limit
    /// - Billing issue (payment failed, subscription expired)
    ///
    /// **API Response Example**:
    /// ```json
    /// {
    ///   "message": "Quota Exceeded"
    /// }
    /// ```
    ///
    /// **User Actions**:
    /// - Wait until quota resets (free API, next billing cycle)
    /// - Upgrade to Pro tier (if on free)
    /// - Switch to a different API key (if multiple keys configured)
    /// - Resolve billing issues (if Pro subscription lapsed)
    case quotaExceeded

    /// Network-level error (no response received)
    ///
    /// **Causes**:
    /// - No internet connection
    /// - DNS resolution failed
    /// - Connection timeout
    /// - SSL/TLS errors
    /// - Server unreachable
    ///
    /// **Associated Value**: The underlying `URLError` or networking error
    ///
    /// **User Action**: Check internet connection, try again later
    case networkError(underlying: Error)

    /// Received HTTP response but it's not valid JSON or has unexpected structure
    ///
    /// **Causes**:
    /// - Server returned HTML error page instead of JSON
    /// - DeepL API changed response format
    /// - Response got corrupted during transmission
    /// - Server returned HTTP 200 but with invalid content
    ///
    /// **User Action**: This is usually temporary; retry the request
    case invalidResponse

    /// Received valid JSON but it doesn't match our `Codable` models
    ///
    /// **Causes**:
    /// - DeepL API added/removed/renamed fields
    /// - Unexpected data types (e.g., string instead of integer)
    /// - Missing required fields in response
    /// - Our model definitions are outdated
    ///
    /// **Associated Value**: The underlying `DecodingError` for debugging
    ///
    /// **Developer Action**: Log the error, potentially update models
    case decodingError(underlying: Error)

    /// No API key is configured in the app
    ///
    /// **Cause**: User hasn't added an API key yet (first-time setup)
    ///
    /// **User Action**: Go to Settings and add a DeepL API key
    ///
    /// **UI Flow**:
    /// - Detect this error
    /// - Show onboarding/setup screen
    /// - Prompt user to enter their API key
    case noAPIKeyConfigured

    /// HTTP error code we don't specifically handle
    ///
    /// **Causes**:
    /// - HTTP 429 (Too Many Requests - rate limiting)
    /// - HTTP 500 (Internal Server Error)
    /// - HTTP 502 (Bad Gateway)
    /// - HTTP 503 (Service Unavailable)
    /// - Any other unexpected HTTP status code
    ///
    /// **Associated Value**: The HTTP status code for debugging/logging
    ///
    /// **User Action**: Usually temporary, retry after a delay
    case unknownError(statusCode: Int)
}

// MARK: - LocalizedError Conformance

extension APIError: LocalizedError {
    /// User-facing error description
    ///
    /// **Design**:
    /// - Uses clear, non-technical language
    /// - Suggests actionable next steps when possible
    /// - Avoids exposing internal implementation details
    /// - Appropriate for display in alerts/error messages
    ///
    /// **Examples**:
    /// - `badRequest`: "The translation request was invalid. Please try again."
    /// - `quotaExceeded`: "You've reached your translation quota for this month."
    var errorDescription: String? {
        switch self {
        case .badRequest(let message):
            // Include the API's error message if it's user-friendly
            // Otherwise, fall back to generic message
            if message.isEmpty {
                return "The translation request was invalid. Please check your input and try again."
            } else {
                return "Translation failed: \(message)"
            }

        case .authenticationFailed:
            return "Authentication failed. Your API key may be invalid or expired. Please check your API key in Settings."

        case .quotaExceeded:
            return "You've reached your translation quota. Upgrade to DeepL Pro or wait until your quota resets next month."

        case .networkError(let underlyingError):
            // Check for specific network error types
            if let urlError = underlyingError as? URLError {
                switch urlError.code {
                case .notConnectedToInternet, .networkConnectionLost:
                    return "No internet connection. Please check your network and try again."
                case .timedOut:
                    return "The request timed out. Please try again."
                case .cannotFindHost, .cannotConnectToHost:
                    return "Cannot reach DeepL servers. Please check your internet connection."
                default:
                    return "Network error: \(urlError.localizedDescription)"
                }
            } else {
                return "Network error: \(underlyingError.localizedDescription)"
            }

        case .invalidResponse:
            return "Received an invalid response from the server. Please try again later."

        case .decodingError:
            return "Failed to process the server response. The API may have changed or there's a temporary issue."

        case .noAPIKeyConfigured:
            return "No API key configured. Please add your DeepL API key in Settings to start translating."

        case .unknownError(let statusCode):
            // Provide specific messages for common HTTP status codes
            switch statusCode {
            case 429:
                return "Too many requests. Please wait a moment and try again."
            case 500:
                return "DeepL server error. Please try again later."
            case 502, 503:
                return "DeepL service is temporarily unavailable. Please try again later."
            default:
                return "An unexpected error occurred (HTTP \(statusCode)). Please try again."
            }
        }
    }

    /// Failure reason (more technical detail for error logs)
    ///
    /// **Use Case**: Logging, debugging, support tickets
    var failureReason: String? {
        switch self {
        case .badRequest(let message):
            return "HTTP 400 Bad Request: \(message)"
        case .authenticationFailed:
            return "HTTP 403 Forbidden: Invalid or missing API key"
        case .quotaExceeded:
            return "HTTP 456 Quota Exceeded: Character limit reached"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse:
            return "Received non-JSON or malformed response"
        case .decodingError(let error):
            return "JSON decoding failed: \(error.localizedDescription)"
        case .noAPIKeyConfigured:
            return "No API key has been configured in the app"
        case .unknownError(let statusCode):
            return "HTTP \(statusCode): Unhandled status code"
        }
    }

    /// Suggested recovery action for the user
    ///
    /// **Use Case**: Display as a secondary message or "Learn More" section
    var recoverySuggestion: String? {
        switch self {
        case .badRequest:
            return "Verify that your text is valid and not too long (max 30,000 bytes per text)."

        case .authenticationFailed:
            return "Go to Settings → API Keys and verify your API key is correct. You can get a free API key at deepl.com/pro-api."

        case .quotaExceeded:
            return "You can upgrade to DeepL Pro for unlimited translations, or wait until your quota resets next month."

        case .networkError:
            return "Check your internet connection and firewall settings. Try again in a few moments."

        case .invalidResponse, .decodingError:
            return "This is usually a temporary issue. Try again in a few moments."

        case .noAPIKeyConfigured:
            return "Go to Settings → API Keys and add your DeepL API key. Get a free key at deepl.com/pro-api."

        case .unknownError(let statusCode) where statusCode == 429:
            return "Wait a few seconds before making another request."

        case .unknownError(let statusCode) where statusCode >= 500:
            return "DeepL's servers are experiencing issues. This is usually temporary."

        case .unknownError:
            return "Try again in a few moments. If the problem persists, contact support."
        }
    }
}

// MARK: - Error Classification

extension APIError {
    /// Whether this error suggests trying a different API key
    ///
    /// **Use Cases**:
    /// - Quota exceeded: Switch to a different key with available quota
    /// - Authentication failed: Try a backup key
    ///
    /// **UI Pattern**:
    /// ```swift
    /// if error.suggestsKeySwitch {
    ///     showAlert("Try switching to a different API key?", actions: [
    ///         .default("Switch Keys") { showKeySelector() },
    ///         .cancel()
    ///     ])
    /// }
    /// ```
    var suggestsKeySwitch: Bool {
        switch self {
        case .quotaExceeded, .authenticationFailed:
            return true
        default:
            return false
        }
    }

    /// Whether this is a temporary error that might succeed if retried
    ///
    /// **Use Cases**:
    /// - Network errors: Retry with exponential backoff
    /// - Server errors (5xx): Retry after delay
    /// - Rate limiting (429): Retry after delay
    ///
    /// **Auto-Retry Pattern**:
    /// ```swift
    /// if error.isRetryable {
    ///     DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
    ///         retryTranslation()
    ///     }
    /// }
    /// ```
    var isRetryable: Bool {
        switch self {
        case .networkError, .invalidResponse:
            return true
        case .unknownError(let code) where code >= 500 || code == 429:
            return true
        default:
            return false
        }
    }

    /// Whether this error requires user action to fix
    ///
    /// **Use Cases**:
    /// - No API key: User must add key
    /// - Authentication failed: User must fix key
    /// - Quota exceeded: User must upgrade or wait
    ///
    /// **Non-blocking errors** (false):
    /// - Network errors (temporary)
    /// - Server errors (not user's fault)
    var requiresUserAction: Bool {
        switch self {
        case .noAPIKeyConfigured, .authenticationFailed, .quotaExceeded, .badRequest:
            return true
        default:
            return false
        }
    }

    /// Whether this error indicates the API key is invalid/expired
    var isAuthenticationError: Bool {
        if case .authenticationFailed = self {
            return true
        }
        return false
    }

    /// Whether this error indicates quota/billing issues
    var isQuotaError: Bool {
        if case .quotaExceeded = self {
            return true
        }
        return false
    }

    /// Whether this is a network connectivity issue
    var isNetworkError: Bool {
        if case .networkError = self {
            return true
        }
        return false
    }
}

// MARK: - Factory Methods

extension APIError {
    /// Creates an APIError from an HTTP response
    ///
    /// **Usage** (in Service layer):
    /// ```swift
    /// let (data, response) = try await URLSession.shared.data(for: request)
    ///
    /// guard let httpResponse = response as? HTTPURLResponse else {
    ///     throw APIError.invalidResponse
    /// }
    ///
    /// guard httpResponse.statusCode == 200 else {
    ///     throw APIError.from(httpResponse: httpResponse, data: data)
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - httpResponse: The HTTP response from URLSession
    ///   - data: Response body data (may contain error message JSON)
    /// - Returns: Appropriate APIError case based on status code
    static func from(httpResponse: HTTPURLResponse, data: Data?) -> APIError {
        let statusCode = httpResponse.statusCode

        // Try to extract error message from response body
        var errorMessage = ""
        if let data = data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = json["message"] as? String {
            errorMessage = message
        }

        // Map HTTP status codes to APIError cases
        switch statusCode {
        case 400:
            return .badRequest(message: errorMessage)

        case 403:
            return .authenticationFailed

        case 456:
            return .quotaExceeded

        default:
            return .unknownError(statusCode: statusCode)
        }
    }

    /// Creates an APIError from a networking error
    ///
    /// **Usage**:
    /// ```swift
    /// do {
    ///     let (data, _) = try await URLSession.shared.data(for: request)
    /// } catch {
    ///     throw APIError.from(networkError: error)
    /// }
    /// ```
    ///
    /// - Parameter error: The underlying networking error
    /// - Returns: `.networkError` with the underlying error
    static func from(networkError error: Error) -> APIError {
        .networkError(underlying: error)
    }

    /// Creates an APIError from a decoding error
    ///
    /// **Usage**:
    /// ```swift
    /// do {
    ///     let response = try JSONDecoder().decode(TranslationResponse.self, from: data)
    /// } catch {
    ///     throw APIError.from(decodingError: error)
    /// }
    /// ```
    ///
    /// - Parameter error: The underlying DecodingError
    /// - Returns: `.decodingError` with the underlying error
    static func from(decodingError error: Error) -> APIError {
        .decodingError(underlying: error)
    }
}

// MARK: - CustomStringConvertible

extension APIError: CustomStringConvertible {
    /// Technical description for logging/debugging
    ///
    /// **Use Case**: Console logging, crash reports, debug logs
    var description: String {
        switch self {
        case .badRequest(let message):
            return "APIError.badRequest: \(message)"
        case .authenticationFailed:
            return "APIError.authenticationFailed"
        case .quotaExceeded:
            return "APIError.quotaExceeded"
        case .networkError(let error):
            return "APIError.networkError: \(error)"
        case .invalidResponse:
            return "APIError.invalidResponse"
        case .decodingError(let error):
            return "APIError.decodingError: \(error)"
        case .noAPIKeyConfigured:
            return "APIError.noAPIKeyConfigured"
        case .unknownError(let statusCode):
            return "APIError.unknownError(statusCode: \(statusCode))"
        }
    }
}
