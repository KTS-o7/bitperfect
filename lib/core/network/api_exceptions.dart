/// Base class for all BitPerfect API exceptions.
abstract class ApiException implements Exception {
  const ApiException(this.message);

  /// Human-readable description of the error.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The server returned an error HTTP status code (e.g. 401, 5xx).
class ServerException extends ApiException {
  const ServerException({
    required this.statusCode,
    required String message,
    required this.serverUrl,
  }) : super(message);

  /// HTTP status code returned by the server.
  final int statusCode;

  /// The base URL of the server that returned this error.
  final String serverUrl;

  /// `true` when the status code indicates a server-side problem (5xx).
  bool get isServerError => statusCode >= 500 && statusCode < 600;

  /// `true` when the status code indicates an auth problem (401/403).
  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() =>
      'ServerException(statusCode: $statusCode, server: $serverUrl, message: $message)';
}

/// The server returned HTTP 429 — too many requests.
///
/// The affected [serverUrl] should be deprioritised for a cool-down period.
class RateLimitException extends ApiException {
  const RateLimitException({
    required this.serverUrl,
    this.retryAfterSeconds,
  }) : super('Rate limited by $serverUrl');

  /// The base URL of the rate-limiting server.
  final String serverUrl;

  /// Value of the `Retry-After` header, if provided by the server.
  final int? retryAfterSeconds;

  @override
  String toString() =>
      'RateLimitException(server: $serverUrl, retryAfter: ${retryAfterSeconds}s)';
}

/// Every server instance was tried and none responded successfully.
class AllServersDownException extends ApiException {
  const AllServersDownException({
    this.lastError,
  }) : super(
          'All server instances are unreachable or returned errors',
        );

  /// The last error encountered while trying the final server, if available.
  final Object? lastError;

  @override
  String toString() =>
      'AllServersDownException(lastError: $lastError)';
}

/// Failed to decode the base64 manifest returned by the `/track/` endpoint.
class ManifestDecodeException extends ApiException {
  const ManifestDecodeException({
    required String message,
    this.rawManifest,
  }) : super(message);

  /// The raw manifest string that could not be decoded, for debugging.
  final String? rawManifest;

  @override
  String toString() =>
      'ManifestDecodeException(message: $message)';
}

/// A generic network-level error (DNS failure, timeout, socket closed, etc.).
class NetworkException extends ApiException {
  const NetworkException({
    required String message,
    this.originalError,
  }) : super(message);

  /// The underlying error/exception from the HTTP client, if available.
  final Object? originalError;

  @override
  String toString() =>
      'NetworkException(message: $message, originalError: $originalError)';
}
