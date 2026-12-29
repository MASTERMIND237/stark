import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'bar_service.dart';
import 'models.dart';

class BarApi {
  BarApi(this.service);

  final BarService service;

  Handler get handler {
    final router = Router();
    router.get(
      '/health',
      (Request request) =>
          _json({'status': 'ok', 'service': 'stark-bar-backend'}),
    );
    router.get('/backup', (Request request) => _json(service.createBackup()));
    router.get('/settings', (Request request) => _json(service.settings()));
    router.put('/settings', (Request request) async {
      final body = await _body(request);
      return _json(service.updateSettings(body));
    });
    router.post('/restore', (Request request) async {
      final body = await _body(request);
      final backup = body['backup'];
      if (backup is! Map<String, dynamic>) {
        throw const BackendException(
          'Le contenu de la sauvegarde est invalide.',
        );
      }
      return _json(service.restoreBackup(backup));
    });
    router.get('/products', (Request request) {
      final availableOnly =
          request.url.queryParameters['availableOnly'] == 'true';
      return _json({
        'data': service
            .listProducts(availableOnly: availableOnly)
            .map((item) => item.toJson())
            .toList(),
      });
    });
    router.post('/products', (Request request) async {
      final body = await _body(request);
      final product = service.createProduct(
        name: body['name'] as String? ?? '',
        category: body['category'] as String? ?? '',
        salePrice: body['salePrice'] as int? ?? -1,
        purchasePrice: body['purchasePrice'] as int? ?? 0,
        imageData: body['imageData'] as String?,
        stockUnit: body['stockUnit'] as String? ?? '',
        lowStockThreshold: body['lowStockThreshold'] as int? ?? 0,
        stockQuantity: body['stockQuantity'] as int? ?? 0,
      );
      return _json(product.toJson(), status: 201);
    });
    router.patch('/products/<id>', (Request request, String id) async {
      final body = await _body(request);
      final product = service.updateProduct(
        id,
        name: body['name'] as String?,
        category: body['category'] as String?,
        salePrice: body['salePrice'] as int?,
        purchasePrice: body['purchasePrice'] as int?,
        imageData: body['imageData'] as String?,
        stockUnit: body['stockUnit'] as String?,
        lowStockThreshold: body['lowStockThreshold'] as int?,
        isAvailable: body['isAvailable'] as bool?,
      );
      return _json(product.toJson());
    });
    router.delete(
      '/products/<id>',
      (Request request, String id) => _json(service.deleteProduct(id)),
    );
    router.post(
      '/products/<id>/restore',
      (Request request, String id) =>
          _json(service.restoreProduct(id).toJson()),
    );
    router.post('/products/<id>/restock', (Request request, String id) async {
      final body = await _body(request);
      final product = service.restock(
        id,
        body['quantity'] as int? ?? 0,
        reason: body['reason'] as String?,
      );
      return _json(product.toJson());
    });
    router.post('/products/<id>/stock-movements', (
      Request request,
      String id,
    ) async {
      final body = await _body(request);
      final product = service.adjustStock(
        id,
        body['quantity'] as int? ?? -1,
        movementType: body['movementType'] as String? ?? '',
        reason: body['reason'] as String?,
      );
      return _json(product.toJson());
    });
    router.get(
      '/inventory/movements',
      (Request request) => _json({
        'data': service.inventoryMovements(
          productId: request.url.queryParameters['productId'],
        ),
      }),
    );
    router.get('/groups', (Request request) {
      final groups = service.listGroups(
        status: request.url.queryParameters['status'] ?? 'active',
        search: request.url.queryParameters['search'],
      );
      return _json({'data': groups.map((item) => item.toJson()).toList()});
    });
    router.get(
      '/groups/<id>',
      (Request request, String id) => _json(service.groupDetails(id)),
    );
    router.get(
      '/groups/<id>/orders',
      (Request request, String id) =>
          _json({'data': service.groupDetails(id)['orders']}),
    );
    router.post('/groups', (Request request) async {
      final body = await _body(request);
      final group = service.createGroup(
        name: body['name'] as String?,
        peopleCount: body['peopleCount'] as int?,
      );
      return _json(group.toJson(), status: 201);
    });
    router.post('/groups/<id>/close', (Request request, String id) async {
      final body = await _body(request);
      return _json(
        service
            .closeGroup(
              id,
              paymentMethod: body['paymentMethod'] as String? ?? 'cash',
            )
            .toJson(),
      );
    });
    router.post(
      '/groups/<id>/reopen',
      (Request request, String id) => _json(service.reopenGroup(id).toJson()),
    );
    router.post(
      '/business-day/close',
      (Request request) => _json(service.closeBusinessDay()),
    );
    router.post('/groups/<id>/orders', (Request request, String id) async {
      final body = await _body(request);
      final rawLines = body['lines'];
      if (rawLines is! List)
        throw const BackendException('Le champ lines est obligatoire.');
      final lines = rawLines
          .map(
            (line) => OrderLineInput(
              productId: line['productId'] as String,
              quantity: line['quantity'] as int,
            ),
          )
          .toList();
      return _json(service.createOrder(id, lines), status: 201);
    });
    router.post('/orders/<id>/cancel', (Request request, String id) async {
      final body = await _body(request);
      return _json(service.cancelOrder(id, body['reason'] as String?));
    });
    router.delete(
      '/orders/<id>',
      (Request request, String id) => _json(service.undoOrder(id)),
    );
    router.post(
      '/business-day/undo',
      (Request request) => _json(service.undoCloseBusinessDay()),
    );
    router.get(
      '/dashboard',
      (Request request) => _json(
        service.dashboard(
          period: request.url.queryParameters['period'] ?? 'day',
        ),
      ),
    );
    router.get(
      '/sales-history',
      (Request request) => _json({
        'data': service.salesHistory(
          days: int.tryParse(request.url.queryParameters['days'] ?? '') ?? 30,
        ),
      }),
    );
    router.get(
      '/analytics',
      (Request request) => _json(
        service.analytics(
          period: request.url.queryParameters['period'] ?? 'day',
        ),
      ),
    );
    router.get('/sales-report', (Request request) {
      final fromText = request.url.queryParameters['from'];
      final toText = request.url.queryParameters['to'];
      final from = DateTime.tryParse(fromText ?? '');
      final to = DateTime.tryParse(toText ?? '');
      if (from == null || to == null || to.isBefore(from)) {
        throw const BackendException('Période de rapport invalide.');
      }
      return _json(service.salesReport(from: from, to: to));
    });
    router.post('/client-errors', (Request request) async {
      final body = await _body(request);
      stdout.writeln(
        '[CLIENT] ${body['message'] ?? 'Erreur frontend'}${body['context'] == null ? '' : ' · ${body['context']}'}',
      );
      return _json({'status': 'logged'});
    });
    return const Pipeline()
        .addMiddleware(_requestLogMiddleware())
        .addMiddleware(_corsMiddleware())
        .addMiddleware(_errorMiddleware())
        .addHandler(router.call);
  }

  static Middleware _requestLogMiddleware() =>
      (Handler inner) => (Request request) async {
        stdout.writeln('[HTTP] ${request.method} ${request.requestedUri}');
        final response = await inner(request);
        stdout.writeln(
          '[HTTP] ${request.method} ${request.requestedUri} -> ${response.statusCode}',
        );
        return response;
      };

  static Middleware _corsMiddleware() => createMiddleware(
    responseHandler: (response) => response.change(
      headers: {
        ...response.headers,
        'access-control-allow-origin': '*',
        'access-control-allow-methods':
            'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        'access-control-allow-headers': 'Origin, Content-Type, Accept',
      },
    ),
    requestHandler: (request) => request.method == 'OPTIONS'
        ? Response.ok(
            '',
            headers: {
              'access-control-allow-origin': '*',
              'access-control-allow-methods':
                  'GET, POST, PUT, PATCH, DELETE, OPTIONS',
              'access-control-allow-headers': 'Origin, Content-Type, Accept',
            },
          )
        : null,
  );

  static Middleware _errorMiddleware() =>
      (Handler inner) => (Request request) async {
        try {
          return await inner(request);
        } on BackendException catch (error) {
          return _json({'error': error.message}, status: error.statusCode);
        } catch (_) {
          return _json({'error': 'Erreur interne du serveur.'}, status: 500);
        }
      };

  static Future<Map<String, dynamic>> _body(Request request) async {
    final decoded = jsonDecode(await request.readAsString());
    if (decoded is! Map<String, dynamic>)
      throw const BackendException('Le corps JSON est invalide.');
    return decoded;
  }

  static Response _json(Object body, {int status = 200}) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
