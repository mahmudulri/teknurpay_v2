import 'dart:convert';

import 'package:http/http.dart' as http;

import '../global_controller/account_guard.dart';

// The rest of package:http (Response, MultipartRequest, ...), so that this
// file replaces it: import 'package:teknurpay/helpers/api_client.dart' as http;
export 'package:http/http.dart'
    hide get, post, put, patch, delete, head, read, readBytes;

/// The HTTP calls of the app. Import this instead of package:http, so that
/// every response passes the [AccountGuard]: a deactivated account blocks the
/// app, whichever API reports it.

Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
    _guarded(http.get(url, headers: headers));

Future<http.Response> post(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) =>
    _guarded(http.post(url, headers: headers, body: body, encoding: encoding));

Future<http.Response> put(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) => _guarded(http.put(url, headers: headers, body: body, encoding: encoding));

Future<http.Response> patch(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) =>
    _guarded(http.patch(url, headers: headers, body: body, encoding: encoding));

Future<http.Response> delete(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) => _guarded(
  http.delete(url, headers: headers, body: body, encoding: encoding),
);

/// Instead of `request.send()`, for uploads and other built requests.
Future<http.StreamedResponse> send(http.BaseRequest request) =>
    _sendGuarded(request.send());

Future<http.StreamedResponse> _sendGuarded(
  Future<http.StreamedResponse> call,
) async {
  final response = await _guarded(call.then(http.Response.fromStream));
  return http.StreamedResponse(
    http.ByteStream.fromBytes(response.bodyBytes),
    response.statusCode,
    contentLength: response.bodyBytes.length,
    request: response.request,
    headers: response.headers,
    isRedirect: response.isRedirect,
    persistentConnection: response.persistentConnection,
    reasonPhrase: response.reasonPhrase,
  );
}

/// For the callers that need a client of their own (to close it, or to replace
/// it in tests).
class GuardedClient extends http.BaseClient {
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _sendGuarded(_inner.send(request));

  @override
  void close() => _inner.close();
}

Future<http.Response> _guarded(Future<http.Response> call) async {
  final response = await call;
  AccountGuard.to.inspect(response);
  return response;
}
