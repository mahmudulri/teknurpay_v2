import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

import '../services/afghan_recharge_submission.dart';
import '../utils/api_endpoints.dart';
import 'qr_store.dart';
import 'qr_sync.dart';

/// An operator matched from the number's prefix.
class QrOperator {
  const QrOperator({required this.name, required this.logo});
  final String name;
  final String logo;
}

class QrSubmitResult {
  const QrSubmitResult(this.result, {this.message, this.orderId});
  final RechargeSubmissionResult result;
  final String? message;

  /// Order id from the reply, when the server sends one.
  final String? orderId;
}

/// Network calls for the Quick Recharge popup.
///
/// The popup's engine stays alive between taps, so the app's settings
/// (token, language, Afghanistan id) are read straight from the app's
/// GetStorage file on every open ([reloadAppData]) instead of through
/// GetStorage, whose in-memory copy would go stale. Read-only: the popup
/// never writes that file.
class QrApi {
  QrApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  Map<String, dynamic> _app = const {};

  /// Re-reads the app's GetStorage file. Keeps the last good copy if the
  /// file is being written at this moment.
  Future<void> reloadAppData() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}GetStorage.gs');
      final data = jsonDecode(await file.readAsString());
      if (data is Map) _app = Map<String, dynamic>.from(data);
    } catch (_) {}
  }

  String _read(String key) {
    final value = _app[key]?.toString().trim() ?? '';
    return value == 'null' ? '' : value;
  }

  String get token => _read('userToken');
  String get languageIso {
    final iso = _read('language_iso').toLowerCase();
    return iso.isEmpty ? 'en' : iso;
  }

  String get currency {
    final code = _read('currency_code');
    return code.isEmpty ? 'AFN' : code;
  }

  bool get signedIn => token.isNotEmpty;

  Map<String, String> get _publicHeaders => {
    'Accept': 'application/json',
    'Accept-Language': languageIso,
  };

  Map<String, String> get _headers => {
    ..._publicHeaders,
    'Authorization': 'Bearer $token',
  };

  // ------------------------------------------------------------ operators

  List<Map<String, dynamic>> _companies = [];

  /// Cached list first (instant), then refreshed from the server.
  Future<void> loadCompanies() async {
    _companies = await QrStore.cachedCompanies();
    try {
      final response = await _client
          .get(
            Uri.parse(
              ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.companies,
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return;
      final list = (jsonDecode(response.body)['data']?['companies'] as List?);
      if (list == null) return;
      _companies = list.map((raw) {
        final c = Map<String, dynamic>.from(raw as Map);
        return <String, dynamic>{
          'name': c['company_name']?.toString() ?? '',
          'logo': c['company_logo']?.toString() ?? '',
          'country': c['country']?['id']?.toString() ?? '',
          'prefixes': ((c['company_codes'] as List?) ?? [])
              .map((code) => code['reserved_digit']?.toString() ?? '')
              .where((p) => p.isNotEmpty)
              .toList(),
        };
      }).toList();
      await QrStore.cacheCompanies(_companies);
    } catch (_) {}
  }

  /// Same rule as the app's CompanyController: first prefix match, preferring
  /// Afghan operators when the Afghanistan id is known.
  QrOperator? matchOperator(String input, String? afghanistanId) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 2) return null;
    Iterable<Map<String, dynamic>> pool = _companies;
    if (afghanistanId != null) {
      final afghan = _companies.where((c) => c['country'] == afghanistanId);
      if (afghan.isNotEmpty) pool = afghan;
    }
    for (final company in pool) {
      for (final prefix in (company['prefixes'] as List)) {
        if (digits.startsWith(prefix.toString())) {
          return QrOperator(
            name: company['name']?.toString() ?? '',
            logo: company['logo']?.toString() ?? '',
          );
        }
      }
    }
    return null;
  }

  // ---------------------------------------------------------- Afghanistan

  String? _afghanistanId;

  Future<String?> afghanistanId() async {
    if (_afghanistanId != null) return _afghanistanId;
    final saved = _read('afghanistan_id');
    if (saved.isNotEmpty) return _afghanistanId = saved;
    try {
      final response = await _client
          .get(
            Uri.parse('${ApiEndPoints.publicUrl}countries'),
            headers: _publicHeaders,
          )
          .timeout(const Duration(seconds: 15));
      final list = (jsonDecode(response.body)['data']?['countries'] as List?);
      for (final raw in list ?? const []) {
        final code = (raw['country_telecom_code']?.toString() ?? '')
            .replaceAll(RegExp(r'\D'), '');
        final name = raw['country_name']?.toString().toLowerCase() ?? '';
        if (code == '93' || name == 'afghanistan') {
          return _afghanistanId = raw['id']?.toString();
        }
      }
    } catch (_) {}
    return null;
  }

  // -------------------------------------------------------------- balance

  Future<String?> fetchBalance() async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.dashboard,
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final balance = jsonDecode(response.body)['data']?['balance'];
      if (balance == null) return null;
      final text = balance.toString();
      await QrStore.setBalance(text, currency);
      return text;
    } catch (_) {
      return null;
    }
  }

  // --------------------------------------------------------------- submit

  /// Posts one Afghan custom recharge (same endpoint and body as the app).
  /// A timeout or unclear reply is [RechargeSubmissionResult.unknown]: the
  /// order may still have been created, so the caller warns before a resend.
  Future<QrSubmitResult> submit({
    required String countryId,
    required String number,
    required String amount,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${ApiEndPoints.baseUrl}custom-recharge'),
            body: jsonEncode({
              'country_id': countryId,
              'rechargeble_account': number,
              'amount': amount,
            }),
            headers: {
              ..._headers,
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));
      final result = AfghanRechargeSubmission.classify(response);
      String? message;
      String? orderId;
      try {
        final body = jsonDecode(response.body);
        message = AfghanRechargeSubmission.serverMessage(response);
        orderId = _orderId(body);
      } catch (_) {}
      return QrSubmitResult(result, message: message, orderId: orderId);
    } catch (_) {
      return const QrSubmitResult(RechargeSubmissionResult.unknown);
    }
  }

  /// Looks for the new order's id in the usual reply shapes.
  static String? _orderId(Object? body) {
    if (body is! Map) return null;
    final data = body['data'];
    for (final candidate in [
      data is Map ? data['order'] : null,
      data,
      body['order'],
    ]) {
      if (candidate is Map) {
        final id = candidate['id'] ?? candidate['order_id'];
        if (id != null && '$id'.isNotEmpty) return '$id';
      }
    }
    return null;
  }

  // ------------------------------------------------------- order history

  /// Newest page of the Afghan (custom recharge) order history.
  Future<List<QrOrderInfo>> fetchCustomOrders() async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              '${ApiEndPoints.baseUrl}orders?page=1&order_type=custom_recharge',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return const [];
      final list = jsonDecode(response.body)['data']?['orders'] as List?;
      return [
        for (final raw in list ?? const [])
          if (QrOrderInfo.fromJson(raw) case final order?) order,
      ];
    } catch (_) {
      return const [];
    }
  }

  void close() => _client.close();
}
