//
//  APIClient.swift
//  DeepLTranslator
//
//  Created on 2025-12-03
//  macOS 14.0+
//

import Foundation

/// Thread-safe networking client for all DeepL API communication.
///
/// Architecture:
/// - Actor isolation ensures all network operations are serialized and thread-safe
/// - Singleton pattern provides global access point for API calls
/// - URLSession with configured timeouts and connectivity handling
/// - Automatic error mapping from HTTP status codes to APIError types
/// - Secure API key retrieval from Keychain (never logs key values)
///
/// Supported Operations:
/// 1. Translation (POST /v2/translate)
/// 2. Usage statistics (GET /v2/usage)
/// 3. API key validation (tries Free then Pro endpoints)
///
/// Usage:
/// ```swift
/// let client = APIClient.shared
/// let response = try await client.translate(
///     text: ["Hello"],
///     targetLanguage: .de,
///     sourceLanguage: nil,
///     apiKey: myAPIKey
/// )
/// print(response.translations.first?.text) // "Hallo"
/// ```
actor APIClient {

    // MARK: - Singleton

    /// Shared singleton instance for application-wide API access
    ///
    /// Using an actor singleton ensures:
    /// - All API calls are properly serialized (no race conditions)
    /// - URLSession resources are shared efficiently
    /// - Network state is consistent across the app
    static let shared = APIClient()

    // MARK: - Properties

    /// URLSession configured for DeepL API communication
    ///
    /// Configuration Details:
    /// - 30s request timeout: Prevents hanging on slow connections
    /// - 60s resource timeout: Allows large translations to complete
    /// - waitsForConnectivity: Automatically retries when connection is restored
    /// - Default caching and cookie policies (API doesn't use cookies)
    private let session: URLSession

    /// JSON decoder for parsing API responses
    ///
    /// Uses default configuration:
    /// - Decodes snake_case JSON keys to camelCase Swift properties (via CodingKeys)
    /// - Standard date decoding (ISO 8601 if needed)
    /// - Handles optional and missing fields gracefully
    private let decoder: JSONDecoder

    /// JSON encoder for building API request bodies
    ///
    /// Uses default configuration:
    /// - Encodes Swift camelCase properties to snake_case JSON keys (via CodingKeys)
    /// - Compact output (no pretty printing needed for API)
    private let encoder: JSONEncoder

    // MARK: - Initialization

    /// Private initializer (enforces singleton pattern)
    ///
    /// Configures URLSession with production-ready settings optimized for:
    /// - Mobile/desktop connectivity patterns
    /// - DeepL API timeout expectations
    /// - Battery efficiency (waitsForConnectivity vs. immediate failure)
    private init() {
        // Configure URLSession for reliable API communication
        let config = URLSessionConfiguration.default

        // Request timeout: Maximum time to wait for the server to start responding
        // 30s is appropriate for DeepL's typical response times (sub-second to few seconds)
        config.timeoutIntervalForRequest = 30

        // Resource timeout: Maximum total time for the entire request/response cycle
        // 60s allows for large text translations that may take longer to process
        config.timeoutIntervalForResource = 60

        // waitsForConnectivity: When true, URLSession waits for network to become available
        // instead of failing immediately. Useful for brief connectivity drops.
        // Trade-off: Slightly longer wait times vs. better user experience
        config.waitsForConnectivity = true

        self.session = URLSession(configuration: config)
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    // MARK: - Public API Methods

    /// Translates text using the DeepL API
    ///
    /// API Endpoint: POST {baseURL}/translate
    ///
    /// Request Flow:
    /// 1. Retrieve API key from Keychain
    /// 2. Build authenticated request
    /// 3. Encode TranslationRequest as JSON body
    /// 4. Send request and handle response
    /// 5. Decode TranslationResponse
    /// 6. Return translated text
    ///
    /// Character Counting:
    /// - DeepL counts each character in the input text (including whitespace/newlines)
    /// - Multiple texts are concatenated for billing purposes
    /// - Translation uses your API quota
    ///
    /// - Parameters:
    ///   - text: Array of text strings to translate (typically one string)
    ///   - targetLanguage: Target Language enum value (e.g., .de, .enUS)
    ///   - sourceLanguage: Optional source language (nil for auto-detect, recommended)
    ///   - apiKey: The APIKey model containing endpoint info
    /// - Returns: TranslationResponse with translated text and detected source language
    /// - Throws: APIError on failure (network, auth, quota, decoding, etc.)
    func translate(
        text: [String],
        targetLanguage: Language,
        sourceLanguage: Language?,
        apiKey: APIKey
    ) async throws -> TranslationResponse {
        // Build the translation request payload
        let translationRequest = TranslationRequest(
            text: text,
            targetLang: targetLanguage.rawValue,
            sourceLang: sourceLanguage?.baseCode // Use base code for source (EN not EN-US)
        )

        // Validate the request before sending (catches obvious errors early)
        if let validationError = translationRequest.validate() {
            throw APIError.badRequest(message: validationError)
        }

        // Build the HTTP request with authentication
        var request = try buildRequest(
            endpoint: "translate",
            apiKey: apiKey,
            method: "POST"
        )

        // Set Content-Type header for JSON body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Encode the request body as JSON
        do {
            request.httpBody = try encoder.encode(translationRequest)
        } catch {
            // Encoding should never fail for our models, but handle defensively
            throw APIError.badRequest(message: "Failed to encode translation request")
        }

        // Perform the request and decode the response
        return try await performRequest(request, responseType: TranslationResponse.self)
    }

    /// Fetches current character usage statistics for an API key
    ///
    /// API Endpoint: GET {baseURL}/usage
    ///
    /// Request Flow:
    /// 1. Retrieve API key from Keychain
    /// 2. Build authenticated GET request
    /// 3. Send request and handle response
    /// 4. Decode UsageResponse
    /// 5. Return character count and limit
    ///
    /// Usage Data:
    /// - Free API: Shows usage against 500,000 char/month limit
    /// - Pro API: Shows usage against your subscription limit
    /// - Resets monthly on your billing date
    /// - Includes all translations since last reset
    ///
    /// - Parameter apiKey: The API key to check usage for
    /// - Returns: UsageResponse with character count and limit
    /// - Throws: APIError on failure (network, auth, decoding, etc.)
    func fetchUsage(apiKey: APIKey) async throws -> UsageResponse {
        // Build the HTTP GET request with authentication
        let request = try buildRequest(
            endpoint: "usage",
            apiKey: apiKey,
            method: "GET"
        )

        // Perform the request and decode the response
        return try await performRequest(request, responseType: UsageResponse.self)
    }

    /// Validates an API key and determines if it's Free or Pro tier
    ///
    /// Validation Strategy:
    /// 1. Try the Free API endpoint (api-free.deepl.com) first
    ///    - If 200 OK: Valid Free API key
    ///    - If 403 Forbidden: Not a valid Free key, try Pro
    /// 2. Try the Pro API endpoint (api.deepl.com) if Free failed
    ///    - If 200 OK: Valid Pro API key
    ///    - If 403 Forbidden: Invalid key entirely
    ///
    /// Why This Approach:
    /// - We can't tell key type from the key string alone (no reliable suffix pattern)
    /// - Making usage requests is the only reliable validation method
    /// - Free keys fail immediately on Pro endpoint (403)
    /// - Pro keys fail immediately on Free endpoint (403)
    /// - A single valid response tells us both validity AND tier
    ///
    /// - Parameter keyValue: The raw API key string to validate
    /// - Returns: Tuple of (isValid: Bool, isFreeAPI: Bool)
    ///   - (true, true): Valid Free API key
    ///   - (true, false): Valid Pro API key
    ///   - (false, true): Invalid key (defaulting to Free endpoint)
    func validateKey(_ keyValue: String) async throws -> (isValid: Bool, isFreeAPI: Bool) {
        // Step 1: Try Free API endpoint first
        // Most users will have Free keys, so this succeeds immediately for them
        do {
            let freeURL = URL(string: "https://api-free.deepl.com/v2/usage")!
            var request = URLRequest(url: freeURL)
            request.httpMethod = "GET"
            request.setValue("DeepL-Auth-Key \(keyValue)", forHTTPHeaderField: "Authorization")
            request.timeoutInterval = 10 // Quick validation timeout

            let (_, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            // If Free API responds with 200, it's a valid Free key
            if httpResponse.statusCode == 200 {
                print("[APIClient] API key validated successfully (Free tier)")
                return (isValid: true, isFreeAPI: true)
            }

            // If not 403, something else is wrong (rate limit, server error, etc.)
            // We still try Pro endpoint below as a fallback
        } catch {
            // Network errors, timeouts, etc. - log and try Pro endpoint
            print("[APIClient] Free endpoint failed: \(error.localizedDescription), trying Pro endpoint")
        }

        // Step 2: Try Pro API endpoint
        // Either the Free endpoint returned 403 (wrong tier) or had an error
        do {
            let proURL = URL(string: "https://api.deepl.com/v2/usage")!
            var request = URLRequest(url: proURL)
            request.httpMethod = "GET"
            request.setValue("DeepL-Auth-Key \(keyValue)", forHTTPHeaderField: "Authorization")
            request.timeoutInterval = 10 // Quick validation timeout

            let (_, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            // If Pro API responds with 200, it's a valid Pro key
            if httpResponse.statusCode == 200 {
                print("[APIClient] API key validated successfully (Pro tier)")
                return (isValid: true, isFreeAPI: false)
            }

            // If Pro API also rejects (403), the key is invalid
            if httpResponse.statusCode == 403 {
                print("[APIClient] API key validation failed - invalid key")
                return (isValid: false, isFreeAPI: true) // Default to Free endpoint for invalid keys
            }

            // Some other error (rate limit, server error, etc.)
            // Transient errors - return invalid instead of throwing
            print("[APIClient] Pro endpoint returned unexpected status: \(httpResponse.statusCode)")
            return (isValid: false, isFreeAPI: true)

        } catch let error as APIError {
            // If it's already an APIError, rethrow it
            print("[APIClient] Validation failed with APIError: \(error.localizedDescription)")
            throw error
        } catch {
            // Wrap other errors as network errors
            print("[APIClient] Validation failed with network error: \(error.localizedDescription)")
            throw APIError.from(networkError: error)
        }
    }

    // MARK: - Private Helper Methods

    /// Performs an HTTP request and decodes the response into the specified type
    ///
    /// Request Flow:
    /// 1. Execute URLRequest via URLSession
    /// 2. Validate HTTP response status code
    /// 3. Map non-200 status codes to appropriate APIError
    /// 4. Decode response data into Codable type
    /// 5. Return decoded object
    ///
    /// Error Handling:
    /// - Network errors (no connection, timeout, etc.) → APIError.networkError
    /// - HTTP errors (400, 403, 456, etc.) → Specific APIError cases
    /// - Decoding errors → APIError.decodingError
    /// - Invalid responses → APIError.invalidResponse
    ///
    /// - Parameters:
    ///   - request: The configured URLRequest to execute
    ///   - responseType: The Codable type to decode the response into
    /// - Returns: Decoded response object of type T
    /// - Throws: APIError on any failure
    private func performRequest<T: Decodable>(
        _ request: URLRequest,
        responseType: T.Type
    ) async throws -> T {
        // Execute the network request
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch {
            // Network-level errors (no connection, timeout, DNS failure, etc.)
            throw APIError.from(networkError: error)
        }

        // Validate response size to prevent memory exhaustion attacks
        let maxResponseSize = 10_485_760 // 10MB
        guard data.count <= maxResponseSize else {
            throw APIError.invalidResponse
        }

        // Validate we received an HTTP response (not FTP, file://, etc.)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        // Check HTTP status code
        // 200-299 range indicates success
        guard (200...299).contains(httpResponse.statusCode) else {
            // Map error status codes to specific APIError cases
            throw mapHTTPError(statusCode: httpResponse.statusCode, data: data)
        }

        // Decode the JSON response into our model
        do {
            let decodedResponse = try decoder.decode(T.self, from: data)
            return decodedResponse
        } catch {
            // JSON decoding failed (malformed JSON, missing fields, type mismatch, etc.)
            throw APIError.from(decodingError: error)
        }
    }

    /// Builds a base URL request with authentication headers
    ///
    /// Request Configuration:
    /// 1. Constructs URL from apiKey.baseURL + endpoint
    /// 2. Retrieves actual key value from Keychain (secure storage)
    /// 3. Sets Authorization header with DeepL's required format
    /// 4. Sets HTTP method (GET or POST)
    /// 5. Returns configured URLRequest ready for use
    ///
    /// Security:
    /// - API key is retrieved from Keychain at request time (never cached)
    /// - Key value is never logged or included in error messages
    /// - Uses HTTPS for all communication (enforced by URL scheme)
    ///
    /// - Parameters:
    ///   - endpoint: The API endpoint path (e.g., "translate", "usage")
    ///   - apiKey: The APIKey model containing the baseURL and ID for Keychain lookup
    ///   - method: HTTP method (GET or POST), defaults to GET
    /// - Returns: Configured URLRequest with authentication
    /// - Throws: APIError.noAPIKeyConfigured if key retrieval fails
    private func buildRequest(
        endpoint: String,
        apiKey: APIKey,
        method: String = "GET"
    ) throws -> URLRequest {
        // Construct the full URL by appending endpoint to base URL
        // baseURL already includes the /v2/ path (e.g., https://api-free.deepl.com/v2/)
        let url = apiKey.baseURL.appendingPathComponent(endpoint)

        // Create the URL request
        var request = URLRequest(url: url)
        request.httpMethod = method

        // Retrieve the actual API key value from Keychain
        // This is the only place we access the sensitive key string
        let keyValue: String
        do {
            keyValue = try KeychainService.shared.retrieveKey(forID: apiKey.id)
        } catch KeychainError.itemNotFound {
            // The key was not found in Keychain (most common case)
            throw APIError.noAPIKeyConfigured
        } catch {
            // Other keychain errors (access denied, corrupted data, etc.)
            throw APIError.networkError(underlying: error)
        }

        // Set the Authorization header with DeepL's required format
        // Format: "DeepL-Auth-Key {YOUR_API_KEY}"
        // Note: DeepL uses a custom header format (not Bearer token)
        request.setValue("DeepL-Auth-Key \(keyValue)", forHTTPHeaderField: "Authorization")

        // CRITICAL SECURITY: Never log the keyValue variable
        // The key is highly sensitive and must not appear in logs

        return request
    }

    /// Maps HTTP status codes to appropriate APIError types
    ///
    /// Status Code Mapping:
    /// - 400: Bad Request → .badRequest (with server's error message if available)
    /// - 403: Forbidden → .authenticationFailed (invalid/expired API key)
    /// - 456: Quota Exceeded → .quotaExceeded (DeepL-specific status code)
    /// - Others: → .unknownError (with status code for debugging)
    ///
    /// Error Message Extraction:
    /// - Attempts to parse response body as JSON
    /// - Looks for "message" field in error response
    /// - Falls back to empty message if parsing fails
    /// - Never throws during error message extraction (best-effort)
    ///
    /// - Parameters:
    ///   - statusCode: The HTTP status code from the response
    ///   - data: Optional response body data (may contain error message JSON)
    /// - Returns: Appropriate APIError case for the status code
    private func mapHTTPError(statusCode: Int, data: Data?) -> APIError {
        // Try to extract error message from response body
        // DeepL API returns errors in this format:
        // {"message": "Value for 'target_lang' not supported."}
        var errorMessage = ""

        if let data = data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = json["message"] as? String {
            errorMessage = message
        }

        // Map status codes to APIError cases
        switch statusCode {
        case 400:
            // Bad Request: Invalid parameters, malformed JSON, unsupported language, etc.
            return .badRequest(message: errorMessage)

        case 403:
            // Forbidden: Invalid API key, revoked key, wrong endpoint for key type
            return .authenticationFailed

        case 456:
            // Quota Exceeded: DeepL-specific status code for character limit reached
            // This is NOT a standard HTTP status code (400-series custom code)
            return .quotaExceeded

        default:
            // Any other status code (429, 500, 502, 503, etc.)
            // Include the status code for debugging/logging
            return .unknownError(statusCode: statusCode)
        }
    }
}

// MARK: - Actor Safety Notes

/// Thread Safety Architecture:
///
/// Why Actor:
/// - All network operations are naturally sequential (request/response cycle)
/// - Shared URLSession state must be protected from concurrent access
/// - Actor ensures proper isolation without manual locks/queues
///
/// Isolation Benefits:
/// - `translate()`, `fetchUsage()`, and `validateKey()` can be called from any thread
/// - Swift's actor system automatically synchronizes access
/// - No risk of race conditions or data corruption
/// - Compiler enforces proper async/await usage
///
/// Performance Considerations:
/// - Actor serialization only affects API client state, not actual network requests
/// - URLSession handles its own internal concurrency for multiple requests
/// - Multiple callers can queue requests; they execute efficiently in sequence
/// - For most apps, API requests are infrequent enough that serialization is fine
///
/// Alternative Designs (not used):
/// - Non-isolated class with manual locking: More complex, error-prone
/// - Multiple instances: Would duplicate URLSession resources
/// - DispatchQueue serialization: Legacy approach, actors are better

// MARK: - API Documentation References

/// DeepL API Documentation:
/// https://developers.deepl.com/docs/api-reference
///
/// Key Endpoints:
/// - POST /v2/translate: Translate text
/// - GET /v2/usage: Get usage statistics
///
/// Authentication:
/// - Header: Authorization: DeepL-Auth-Key [YOUR_KEY]
///
/// Rate Limits:
/// - Not explicitly documented, but 429 errors indicate rate limiting
/// - Reasonable usage patterns are typically fine
///
/// Error Codes:
/// - 400: Bad request (invalid parameters)
/// - 403: Authentication failed (invalid key)
/// - 456: Quota exceeded (character limit reached)
/// - 429: Too many requests (rate limited)
/// - 5xx: Server errors (temporary)
