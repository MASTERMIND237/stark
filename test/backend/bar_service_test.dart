import 'package:flutter_test/flutter_test.dart';
import 'package:stark/backend/bar_service.dart';
import 'package:stark/backend/database.dart';
import 'package:stark/backend/models.dart';

void main() {
  late BarDatabase database;
  late BarService service;

  setUp(() {
    database = BarDatabase(':memory:');
    service = BarService(database);
  });

  tearDown(() => database.close());

  test('crée un groupe et le retrouve parmi les groupes actifs', () {
    final group = service.createGroup(name: 'Amis de Paul', peopleCount: 3);

    expect(group.status, 'active');
    expect(service.listGroups(), hasLength(1));
    expect(service.listGroups(search: 'paul').single.id, group.id);
  });

  test('crée un produit avec son stock initial et l’historise', () {
    final product = service.createProduct(name: 'Bière initiale', category: 'Boissons', salePrice: 700, stockUnit: 'bouteille', lowStockThreshold: 3, stockQuantity: 12);

    expect(product.stockQuantity, 12);
    expect(service.inventoryMovements(productId: product.id).single['quantityDelta'], 12);
  });

  test('valide une commande et déduit le stock dans la même opération', () {
    final product = service.createProduct(name: 'Bière', category: 'Boissons', salePrice: 1000, stockUnit: 'bouteille');
    final group = service.createGroup();
    service.restock(product.id, 5, reason: 'Stock initial');

    final order = service.createOrder(group.id, [OrderLineInput(productId: product.id, quantity: 1)]);
    expect(order['status'], 'validated');
    expect(service.listProducts().single.stockQuantity, 4);
  });

  test('annule une commande et restaure exactement le stock', () {
    final product = service.createProduct(name: 'Jus', category: 'Boissons', salePrice: 1500, stockUnit: 'bouteille');
    service.restock(product.id, 3);
    final group = service.createGroup();
    final order = service.createOrder(group.id, [OrderLineInput(productId: product.id, quantity: 2)]);

    service.cancelOrder(order['id']! as String);

    expect(service.listProducts().single.stockQuantity, 3);
    expect(() => service.cancelOrder(order['id']! as String), throwsA(isA<BackendException>()));
  });

  test('exclut les commandes annulées du tableau de bord', () {
    final product = service.createProduct(name: 'Eau', category: 'Boissons', salePrice: 500, stockUnit: 'bouteille');
    service.restock(product.id, 2);
    final firstGroup = service.createGroup();
    final secondGroup = service.createGroup();
    final cancelled = service.createOrder(firstGroup.id, [OrderLineInput(productId: product.id, quantity: 1)]);
    service.createOrder(secondGroup.id, [OrderLineInput(productId: product.id, quantity: 1)]);
    service.cancelOrder(cancelled['id']! as String);

    final dashboard = service.dashboard();
    expect(dashboard['orderCount'], 1);
    expect(dashboard['revenue'], 500);
  });

  test('historise un retrait et refuse un stock négatif', () {
    final product = service.createProduct(name: 'Soda', category: 'Boissons', salePrice: 700, stockUnit: 'canette');
    service.restock(product.id, 4);
    service.adjustStock(product.id, 1, movementType: 'withdrawal', reason: 'Produit endommagé');

    expect(service.listProducts().single.stockQuantity, 3);
    expect(service.inventoryMovements(productId: product.id), hasLength(2));
    expect(() => service.adjustStock(product.id, 4, movementType: 'withdrawal'), throwsA(isA<BackendException>()));
  });
}
