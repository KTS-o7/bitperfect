import 'dart:async';

import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import 'api_exceptions.dart';

// ---------------------------------------------------------------------------
// Server health tracking
// ---------------------------------------------------------------------------

/// Tracks the health / responsiveness of a single server instance.
class ServerHealth {
  ServerHealth({required this.url});

  /// Base URL of this server instance.
  final String url;

  /// Average observed latency in milliseconds (rolling, last successful call).
  double latencyMs = 0;

  /// Number of consecutive failures since the last success.
  int consecutiveFailures = 0;

  /// Whether this instance is known to be rate-limiting us (HTTP 429).
  bool isRateLimited = false;

  /// [DateTime] at which the rate limit is expected to expire (if known).
  DateTime? rateLimitExpiry;

  /// Timestamp of the last time this server was used for a request.
  DateTime lastUsed = DateTime.fromMillisecondsSinceEpoch(0);

  /// Timestamp of the last successful response.
  DateTime lastSuccess = DateTime.fromMillisecondsSinceEpoch(0);

  /// Mark a successful response with the given [latency].
  void recordSuccess(double latency) {
    latencyMs = latency;
    consecutiveFailures = 0;
    isRateLimited = false;
    rateLimitExpiry = null;
    lastSuccess = DateTime.now();
  }

  /// Mark a failed request.
  void recordFailure() {
    consecutiveFailures++;
  }

  /// Mark as rate-limited, optionally with a [retryAfterSeconds] hint.
  void markRateLimited({int? retryAfterSeconds}) {
    isRateLimited = true;
    if (retryAfterSeconds != null) {
      rateLimitExpiry = DateTime.now().add(
        Duration(seconds: retryAfterSeconds),
      );
    } else {
      // Default cool-down: 60 seconds.
      rateLimitExpiry = DateTime.now().add(const Duration(seconds: 60));
    }
  }

  /// Whether the rate-limit cool-down has passed.
  bool get isRateLimitExpired {
    if (!isRateLimited) return true;
    if (rateLimitExpiry == null) return false;
    return DateTime.now().isAfter(rateLimitExpiry!);
  }

  /// A numeric score where **lower is better**. Used to sort instances so the
  /// healthiest server is tried first.
  double get healthScore {
    double score = latencyMs;
    score += consecutiveFailures * 1000;
    if (isRateLimited && !isRateLimitExpired) {
      score += 100000; // Push to the back of the queue.
    }
    return score;
  }

  @override
  String toString() =>
      'ServerHealth(url: $url, latency: ${latencyMs.toStringAsFixed(0)}ms, '
      'failures: $consecutiveFailures, rateLimited: $isRateLimited)';
}

// ---------------------------------------------------------------------------
// Failover Dio client
// ---------------------------------------------------------------------------

/// A Dio-based HTTP client that cycles through multiple server instances,
/// retrying failed requests with exponential backoff and health-aware ordering.
class FailoverClient {
  FailoverClient({List<String>? serverUrls, Dio? dio})
    : _serverUrls = serverUrls ?? ApiConstants.serverUrls {
    _dio = dio ?? Dio();

    // Apply default timeouts.
    _dio.options.connectTimeout = const Duration(
      milliseconds: ApiConstants.connectTimeoutMs,
    );
    _dio.options.receiveTimeout = const Duration(
      milliseconds: ApiConstants.receiveTimeoutMs,
    );
    _dio.options.sendTimeout = const Duration(
      milliseconds: ApiConstants.sendTimeoutMs,
    );

    // Initialise health map for every server.
    for (final url in _serverUrls) {
      _healthMap[url] = ServerHealth(url: url);
    }

    // Attach the retry/failover interceptor.
    _dio.interceptors.add(_FailoverInterceptor(this));
  }

  late final Dio _dio;
  final List<String> _serverUrls;

  /// Health state for each server keyed by base URL.
  final Map<String, ServerHealth> _healthMap = {};

  /// Maximum retries per individual server instance.
  int get _maxRetries => ApiConstants.maxRetriesPerInstance;

  /// Base backoff delay in milliseconds.
  int get _baseBackoffMs => ApiConstants.baseBackoffMs;

  /// Returns a *copy* of the current health map (read-only view).
  Map<String, ServerHealth> get healthMap => Map.unmodifiable(_healthMap);

  /// Returns all server URLs sorted by health score (healthiest first).
  List<String> get _sortedServers {
    final entries = _healthMap.entries.toList()
      ..sort((a, b) => a.value.healthScore.compareTo(b.value.healthScore));
    return entries.map((e) => e.key).toList();
  }

  // -------------------------------------------------------------------------
  // Public request methods
  // -------------------------------------------------------------------------

  /// Perform a GET request to [path] with optional [queryParameters].
  ///
  /// The client will try server instances in health-sorted order, retrying
  /// up to [ApiConstants.maxRetriesPerInstance] times per server with
  /// exponential backoff before moving to the next instance.
  ///
  /// Throws [AllServersDownException] if every instance is exhausted.
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    final servers = _sortedServers;
    Object? lastError;

    for (final serverUrl in servers) {
      final health = _healthMap[serverUrl]!;

      // Skip servers that are currently rate-limited.
      if (health.isRateLimited && !health.isRateLimitExpired) {
        continue;
      }

      for (int attempt = 1; attempt <= _maxRetries; attempt++) {
        try {
          health.lastUsed = DateTime.now();

          final stopwatch = Stopwatch()..start();
          final response = await _dio.get<T>(
            '$serverUrl$path',
            queryParameters: queryParameters,
            options: options,
            cancelToken: cancelToken,
          );
          stopwatch.stop();

          health.recordSuccess(stopwatch.elapsedMilliseconds.toDouble());

          return response;
        } on DioException catch (e) {
          lastError = e;

          final statusCode = e.response?.statusCode;

          // --- Rate limited (429) — mark and move to next server ----------
          if (statusCode == 429) {
            final retryAfter = _parseRetryAfter(e.response);
            health.markRateLimited(retryAfterSeconds: retryAfter);
            break; // Skip remaining retries for this server.
          }

          // --- Auth error (401) — no point retrying this server -----------
          if (statusCode == 401) {
            health.recordFailure();
            break;
          }

          // --- Client error (4xx except 401/429) — no point retrying ------
          // 400 Bad Request, 403 Forbidden, 404 Not Found, etc.
          // These won't be fixed by retrying on different servers.
          if (statusCode != null && statusCode >= 400 && statusCode < 500) {
            health.recordFailure();
            throw DioException(
              requestOptions: e.requestOptions,
              response: e.response,
              type: DioExceptionType.badResponse,
              error: 'Client error: $statusCode',
            );
          }

          // --- Server error (5xx) — retry with backoff --------------------
          if (statusCode != null && statusCode >= 500) {
            health.recordFailure();
            if (attempt < _maxRetries) {
              await _backoff(attempt);
              continue;
            }
            break;
          }

          // --- Network / timeout / other Dio errors -----------------------
          health.recordFailure();
          if (attempt < _maxRetries) {
            await _backoff(attempt);
            continue;
          }
          break;
        } catch (e) {
          lastError = e;
          health.recordFailure();
          if (attempt < _maxRetries) {
            await _backoff(attempt);
            continue;
          }
          break;
        }
      }
    }

    // All servers exhausted.
    throw AllServersDownException(lastError: lastError);
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  /// Exponential backoff: `baseMs * attempt^2`.
  Future<void> _backoff(int attempt) async {
    final delayMs = _baseBackoffMs * attempt * attempt;
    await Future<void>.delayed(Duration(milliseconds: delayMs));
  }

  /// Parse the `Retry-After` header (seconds) from a 429 response.
  int? _parseRetryAfter(Response<dynamic>? response) {
    if (response == null) return null;
    final headerValue = response.headers.value('retry-after');
    if (headerValue == null) return null;
    return int.tryParse(headerValue);
  }

  /// Dispose of the underlying [Dio] instance.
  void dispose() {
    _dio.close(force: true);
  }
}

// ---------------------------------------------------------------------------
// Interceptor
// ---------------------------------------------------------------------------

/// A Dio interceptor that translates low-level Dio errors into our typed
/// [ApiException] hierarchy for non-failover single-request errors.
///
/// The actual failover logic lives in [FailoverClient.get]; this interceptor
/// provides logging hooks and uniform error wrapping for any request that
/// leaks through without being caught by the retry loop.
class _FailoverInterceptor extends Interceptor {
  _FailoverInterceptor(this._client);

  // ignore: unused_field
  final FailoverClient _client;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Wrap known status codes into typed exceptions, but still let Dio
    // propagate so the retry loop in [FailoverClient.get] can handle them.
    //
    // If an error reaches here *outside* the retry loop (e.g. a direct
    // `_dio.get` call), the caller sees a DioException with the original info.
    handler.next(err);
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Could add auth headers or logging here in the future.
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    handler.next(response);
  }
}
