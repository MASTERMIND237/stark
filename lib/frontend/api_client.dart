import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'core/frontend_log.dart';

class StarkApiException implements Exception {
  const StarkApiException(this.message, this.statusCode);
  final String message;
  final int statusCode;
  @override
  String toString() => 'StarkApiException($statusCode): $message';
}

class StarkApiClient {
  StarkApiClient({required String baseUrl, http.Client? client})
    : baseUrl = baseUrl.replaceFirst(RegExp(r'/$'), ''),
      _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  Future<Map<String, dynamic>> health() => _get('/health');

  Future<Map<String, dynamic>> createBackup() => _get('/backup');

  Future<Map<String, dynamic>> settings() => _get('/settings');

  Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> settings) =>
      _put('/settings', settings);

  Future<Map<String, dynamic>> restoreBackup(Map<String, dynamic> backup) =>
      _post('/restore', {'backup': backup});

  Future<List<Map<String, dynamic>>> products({
    bool availableOnly = false,
  }) async {
    final response = await _get('/products?availableOnly=$availableOnly');
    return _list(response);
  }

  Future<List<Map<String, dynamic>>> groups({
    String status = 'active',
    String? search,
  }) async {
    final query = Uri(
      queryParameters: {
        'status': status,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    ).query;
    final response = await _get('/groups?$query');
    return _list(response);
  }

  Future<Map<String, dynamic>> group(String id) => _get('/groups/$id');

  Future<Map<String, dynamic>> dashboard({String period = 'day'}) =>
      _get('/dashboard?period=$period');

  Future<Map<String, dynamic>> analytics({String period = 'day'}) =>
      _get('/analytics?period=$period');

  Future<Map<String, dynamic>> salesReport({
    required DateTime from,
    required DateTime to,
  }) {
    final query = Uri(
      queryParameters: {'from': _dateOnly(from), 'to': _dateOnly(to)},
    ).query;
    return _get('/sales-report?$query');
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<List<Map<String, dynamic>>> salesHistory({int days = 30}) async =>
      _list(await _get('/sales-history?days=$days'));

  Future<Map<String, dynamic>> createGroup({String? name, int? peopleCount}) =>
      _post('/groups', {'name': name, 'peopleCount': peopleCount});

  Future<Map<String, dynamic>> createProduct({
    required String name,
    required String category,
    required int salePrice,
    int purchasePrice = 0,
    String? imageData,
    required String stockUnit,
    int lowStockThreshold = 0,
    int stockQuantity = 0,
  }) => _post('/products', {
    'name': name,
    'category': category,
    'salePrice': salePrice,
    'purchasePrice': purchasePrice,
    'imageData': imageData,
    'stockUnit': stockUnit,
    'lowStockThreshold': lowStockThreshold,
    'stockQuantity': stockQuantity,
  });

  Future<Map<String, dynamic>> createOrder(
    String groupId,
    List<Map<String, dynamic>> lines,
  ) => _post('/groups/$groupId/orders', {'lines': lines});

  Future<Map<String, dynamic>> restock(
    String productId,
    int quantity, {
    String? reason,
  }) => _post('/products/$productId/restock', {
    'quantity': quantity,
    'reason': reason,
  });

  Future<Map<String, dynamic>> updateProduct(
    String productId, {
    String? name,
    String? category,
    int? salePrice,
    int? purchasePrice,
    String? imageData,
    String? stockUnit,
    int? lowStockThreshold,
    bool? isAvailable,
  }) => _patch('/products/$productId', {
    'name': name,
    'category': category,
    'salePrice': salePrice,
    'purchasePrice': purchasePrice,
    if (imageData != null) 'imageData': imageData,
    'stockUnit': stockUnit,
    'lowStockThreshold': lowStockThreshold,
    'isAvailable': isAvailable,
  });

  Future<Map<String, dynamic>> deleteProduct(String productId) =>
      _delete('/products/$productId');

  Future<Map<String, dynamic>> restoreProduct(String productId) =>
      _post('/products/$productId/restore', {});

  Future<Map<String, dynamic>> cancelOrder(String orderId, {String? reason}) =>
      _post('/orders/$orderId/cancel', {'reason': reason});

  Future<Map<String, dynamic>> undoOrder(String orderId) =>
      _delete('/orders/$orderId');

  Future<Map<String, dynamic>> closeGroup(
    String groupId, {
    String paymentMethod = 'cash',
  }) => _post('/groups/$groupId/close', {'paymentMethod': paymentMethod});

  Future<Map<String, dynamic>> reopenGroup(String groupId) =>
      _post('/groups/$groupId/reopen', {});

  Future<Map<String, dynamic>> closeBusinessDay() =>
      _post('/business-day/close', {});

  Future<Map<String, dynamic>> undoCloseBusinessDay() =>
      _post('/business-day/undo', {});

  Future<Map<String, dynamic>> adjustStock(
    String productId, {
    required String movementType,
    required int quantity,
    String? reason,
  }) => _post('/products/$productId/stock-movements', {
    'movementType': movementType,
    'quantity': quantity,
    'reason': reason,
  });

  Future<List<Map<String, dynamic>>> inventoryMovements({
    String? productId,
  }) async => _list(
    await _get(
      '/inventory/movements${productId == null ? '' : '?productId=$productId'}',
    ),
  );

  Future<Map<String, dynamic>> _get(String path) async {
    FrontendLog.info('GET $path');
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$path'),
        headers: {'accept': 'application/json'},
      );
      return _decodeAndReport(response, path);
    } catch (error, stack) {
      FrontendLog.error('GET échoué $path', error, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    FrontendLog.info('POST $path', body);
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$path'),
        headers: {
          'content-type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode(body),
      );
      return _decodeAndReport(response, path);
    } catch (error, stack) {
      FrontendLog.error('POST échoué $path', error, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _patch(
    String path,
    Map<String, dynamic> body,
  ) async {
    FrontendLog.info('PATCH $path', body);
    try {
      final response = await _client.patch(
        Uri.parse('$baseUrl$path'),
        headers: {
          'content-type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode(body),
      );
      return _decodeAndReport(response, path);
    } catch (error, stack) {
      FrontendLog.error('PATCH échoué $path', error, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _put(
    String path,
    Map<String, dynamic> body,
  ) async {
    FrontendLog.info('PUT $path', body);
    try {
      final response = await _client.put(
        Uri.parse('$baseUrl$path'),
        headers: {
          'content-type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode(body),
      );
      return _decodeAndReport(response, path);
    } catch (error, stack) {
      FrontendLog.error('PUT échoué $path', error, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _delete(String path) async {
    FrontendLog.info('DELETE $path');
    try {
      final response = await _client.delete(
        Uri.parse('$baseUrl$path'),
        headers: {'accept': 'application/json'},
      );
      return _decodeAndReport(response, path);
    } catch (error, stack) {
      FrontendLog.error('DELETE échoué $path', error, stack);
      rethrow;
    }
  }

  Map<String, dynamic> _decodeAndReport(http.Response response, String path) {
    try {
      FrontendLog.info('${response.statusCode} $path');
      return _decode(response);
    } catch (error, stack) {
      FrontendLog.error('Réponse API invalide: $path', error, stack);
      unawaited(_reportClientError(error, path, stack));
      rethrow;
    }
  }

  Future<void> _reportClientError(
    Object error,
    String path,
    StackTrace stack,
  ) async {
    try {
      await _client.post(
        Uri.parse('$baseUrl/client-errors'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'message': error.toString(),
          'context': path,
          'stack': stack.toString(),
        }),
      );
    } catch (_) {
      // Le reporting ne doit jamais masquer l'erreur initiale.
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    final data = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StarkApiException(
        data is Map ? (data['error'] ?? 'Erreur API').toString() : 'Erreur API',
        response.statusCode,
      );
    }
    return Map<String, dynamic>.from(data as Map);
  }

  List<Map<String, dynamic>> _list(Map<String, dynamic> response) =>
      (response['data'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

  void close() => _client.close();
}
