class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.salePrice,
    required this.purchasePrice,
    required this.imageData,
    required this.stockUnit,
    required this.stockQuantity,
    required this.lowStockThreshold,
    required this.isAvailable,
  });

  final String id;
  final String name;
  final String category;
  final int salePrice;
  final int purchasePrice;
  final String? imageData;
  final String stockUnit;
  final int stockQuantity;
  final int lowStockThreshold;
  final bool isAvailable;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'salePrice': salePrice,
    'purchasePrice': purchasePrice,
    'imageData': imageData,
    'stockUnit': stockUnit,
    'stockQuantity': stockQuantity,
    'lowStockThreshold': lowStockThreshold,
    'isAvailable': isAvailable,
  };
}

class Group {
  const Group({
    required this.id,
    required this.displayNumber,
    required this.name,
    required this.peopleCount,
    required this.status,
    required this.totalAmount,
    required this.createdAt,
  });

  final String id;
  final int displayNumber;
  final String? name;
  final int? peopleCount;
  final String status;
  final int totalAmount;
  final String createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'displayNumber': displayNumber,
    'name': name,
    'peopleCount': peopleCount,
    'status': status,
    'totalAmount': totalAmount,
    'createdAt': createdAt,
  };
}

class OrderLineInput {
  const OrderLineInput({required this.productId, required this.quantity});

  final String productId;
  final int quantity;
}

class BackendException implements Exception {
  const BackendException(this.message, {this.statusCode = 400});

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
