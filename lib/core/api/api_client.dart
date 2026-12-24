import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// A failed API call. [code] is the backend's machine-readable error code
/// (`VALIDATION_FAILED`, `CONFLICT`, ...), or [networkError] / [badResponse]
/// when no envelope came back.
class ApiException implements Exception {
  final int? status;
  final String code;
  final String message;

  /// Field -> message, for validation errors.
  final Map<String, String> fields;

  static const networkError = 'NETWORK_ERROR';
  static const badResponse = 'BAD_RESPONSE';

  /// The backend's code for a valid login that hasn't completed registration.
  static const notRegistered = 'USER_NOT_REGISTERED';

  ApiException({
    required this.code,
    required this.message,
    this.status,
    this.fields = const {},
  });

  bool get isUnauthorized => status == 401;
  bool get isNotFound => status == 404;
  bool get isConflict => status == 409;
  bool get isNetwork => code == networkError;
  bool get isNotRegistered => code == notRegistered;

  /// A message fit to show the user, including field errors.
  String get userMessage {
    if (fields.isEmpty) return message;
    return '$message: ${fields.entries.map((e) => '${e.key} ${e.value}').join(', ')}';
  }

  @override
  String toString() => 'ApiException($status $code): $userMessage';
}

/// Talks to the pt_backend REST API.
///
/// Every response is the backend envelope
/// `{success, code, message, data, errors}`; the methods return `data` and
/// throw [ApiException] on failure. Auth headers come from [headersProvider]
/// (set by the auth service), so switching auth provider doesn't touch
/// callers.
class ApiClient {
  /// The production server. For local development, override at build time
  /// with `--dart-define=API_BASE_URL=http://10.0.2.2:8080` (10.0.2.2 is the
  /// host machine as seen from the Android emulator).
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue:
        'https://ptserver.redriver-772e9bcb.southindia.azurecontainerapps.io',
  );

  static const _timeout = Duration(seconds: 20);

  final http.Client _http = http.Client();

  /// Extra headers for every request (the `Authorization` bearer token).
  Future<Map<String, String>> Function()? headersProvider;

  /// Called when the caller isn't signed in (401 from the server, or no
  /// usable session for [headersProvider]), e.g. to sign out.
  void Function()? onUnauthorized;

  /// Called when the server says the signed-in login has no registered user
  /// (403 USER_NOT_REGISTERED), e.g. to show profile completion.
  void Function()? onNotRegistered;

  /// Whether the server answers its health check.
  Future<bool> ping() async {
    try {
      await get('/health');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// [timeout] overrides the default 20 s, e.g. for a bulk sync while the
  /// server may still be starting up.
  Future<dynamic> get(String path, {Map<String, String?>? query, Duration? timeout}) =>
      _send('GET', path, query: query, timeout: timeout);

  Future<dynamic> post(String path, [Object? body, Duration? timeout]) =>
      _send('POST', path, body: body, timeout: timeout);

  Future<dynamic> put(String path, [Object? body]) =>
      _send('PUT', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String?>? query,
    Object? body,
    Duration? timeout,
  }) async {
    final limit = timeout ?? _timeout;
    final params = <String, String>{
      for (final e in (query ?? const <String, String?>{}).entries)
        if (e.value != null) e.key: e.value!,
    };
    final uri = Uri.parse('$baseUrl$path')
        .replace(queryParameters: params.isEmpty ? null : params);

    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (headersProvider != null) {
      try {
        request.headers.addAll(await headersProvider!());
      } on ApiException catch (e) {
        if (e.isUnauthorized) onUnauthorized?.call();
        rethrow;
      }
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(limit),
      ).timeout(limit);
    } on TimeoutException {
      throw ApiException(
        code: ApiException.networkError,
        message: 'The server took too long to respond',
      );
    } on SocketException {
      throw ApiException(
        code: ApiException.networkError,
        message: "Can't reach the server. Check your connection",
      );
    } on http.ClientException {
      throw ApiException(
        code: ApiException.networkError,
        message: "Can't reach the server. Check your connection",
      );
    }

    Map<String, dynamic> envelope;
    try {
      envelope = jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        status: response.statusCode,
        code: ApiException.badResponse,
        message: 'Unexpected response from the server (${response.statusCode})',
      );
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        envelope['success'] == true) {
      return envelope['data'];
    }

    final error = ApiException(
      status: response.statusCode,
      code: envelope['code'] as String? ?? ApiException.badResponse,
      message: envelope['message'] as String? ?? 'Something went wrong',
      fields: (envelope['errors'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, v.toString())) ??
          const {},
    );
    if (error.isUnauthorized) onUnauthorized?.call();
    if (error.isNotRegistered) onNotRegistered?.call();
    throw error;
  }
}

// ---------------------------------------------------------------------------
// JSON helpers shared by the API models
// ---------------------------------------------------------------------------

/// A backend date-only value (`2026-11-28T00:00:00Z`, midnight UTC) as a
/// local date with the same year, month and day. Converting it to local time
/// instead would shift it a day west of UTC.
DateTime parseApiDate(String value) {
  final d = DateTime.parse(value);
  return DateTime(d.year, d.month, d.day);
}

DateTime? parseApiDateOrNull(Object? value) =>
    value == null ? null : parseApiDate(value as String);

/// A backend timestamp, in local time.
DateTime parseApiTimestamp(String value) => DateTime.parse(value).toLocal();

/// A date as the backend expects it: `yyyy-MM-dd`.
String apiDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

double toDouble(Object? value) => (value as num? ?? 0).toDouble();

List<Map<String, dynamic>> asJsonList(Object? value) =>
    ((value as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>();

/// Page size the app asks paginated endpoints for. The backend allows up to
/// 1000.
const int pageLimit = 30;

/// Query parameters for one page of a paginated endpoint.
Map<String, String> pageQuery(int page, {int limit = pageLimit}) => {
  'page': '$page',
  'limit': '$limit',
};

/// One page of a paginated endpoint:
/// `{items, meta: {page, limit, totalPages, totalRecords}}`.
class Paged<T> {
  final List<T> items;
  final int page;
  final int limit;
  final int totalPages;
  final int totalRecords;

  const Paged({
    required this.items,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.totalRecords,
  });

  /// Whether there are pages after this one.
  bool get hasMore => page < totalPages;

  factory Paged.fromApi(
    Object? data,
    T Function(Map<String, dynamic> json) parseItem,
  ) {
    final json = data as Map<String, dynamic>;
    final meta = json['meta'] as Map<String, dynamic>;
    return Paged(
      items: asJsonList(json['items']).map(parseItem).toList(),
      page: meta['page'] as int,
      limit: meta['limit'] as int,
      totalPages: meta['totalPages'] as int,
      totalRecords: meta['totalRecords'] as int,
    );
  }
}
