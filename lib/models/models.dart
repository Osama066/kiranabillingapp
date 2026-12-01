class ShopSettings {
  const ShopSettings({
    required this.shopName,
    required this.upiId,
    this.shopPhone = '',
    this.soundEnabled = true,
  });

  final String shopName;
  final String upiId;
  final String shopPhone;
  final bool soundEnabled;

  factory ShopSettings.defaults() => const ShopSettings(
        shopName: 'Sharma Kirana',
        upiId: '',
        shopPhone: '',
        soundEnabled: true,
      );

  ShopSettings copyWith({
    String? shopName,
    String? upiId,
    String? shopPhone,
    bool? soundEnabled,
  }) {
    return ShopSettings(
      shopName: shopName ?? this.shopName,
      upiId: upiId ?? this.upiId,
      shopPhone: shopPhone ?? this.shopPhone,
      soundEnabled: soundEnabled ?? this.soundEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'upiId': upiId,
        'shopPhone': shopPhone,
        'soundEnabled': soundEnabled,
      };

  factory ShopSettings.fromJson(Map<String, dynamic> json) => ShopSettings(
        shopName: (json['shopName'] as String?)?.trim().isNotEmpty == true
            ? (json['shopName'] as String).trim()
            : 'Sharma Kirana',
        upiId: (json['upiId'] as String? ?? '').trim(),
        shopPhone: (json['shopPhone'] as String? ?? '').trim(),
        soundEnabled: json['soundEnabled'] as bool? ?? true,
      );
}

class PackagedProduct {
  const PackagedProduct({
    required this.barcode,
    required this.name,
    required this.price,
  });

  final String barcode;
  final String name;
  final double price;

  PackagedProduct copyWith({
    String? barcode,
    String? name,
    double? price,
  }) {
    return PackagedProduct(
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      price: price ?? this.price,
    );
  }

  Map<String, dynamic> toJson() => {
        'barcode': barcode,
        'name': name,
        'price': price,
      };

  factory PackagedProduct.fromJson(Map<String, dynamic> json) =>
      PackagedProduct(
        barcode: (json['barcode'] as String? ?? '').trim(),
        name: (json['name'] as String? ?? '').trim(),
        price: (json['price'] as num? ?? 0).toDouble(),
      );
}

class LooseItem {
  const LooseItem({
    required this.id,
    required this.name,
    required this.ratePerKg,
    this.unit = 'kg',
  });

  final String id;
  final String name;
  final double ratePerKg;
  final String unit;

  LooseItem copyWith({
    String? id,
    String? name,
    double? ratePerKg,
    String? unit,
  }) {
    return LooseItem(
      id: id ?? this.id,
      name: name ?? this.name,
      ratePerKg: ratePerKg ?? this.ratePerKg,
      unit: unit ?? this.unit,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ratePerKg': ratePerKg,
        'unit': unit,
      };

  factory LooseItem.fromJson(Map<String, dynamic> json) => LooseItem(
        id: (json['id'] as String? ?? '').trim(),
        name: (json['name'] as String? ?? '').trim(),
        ratePerKg: (json['ratePerKg'] as num? ?? 0).toDouble(),
        unit: (json['unit'] as String? ?? 'kg').trim(),
      );
}

class CartItem {
  const CartItem({
    required this.id,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    this.isLoose = false,
    this.subtitle,
    this.barcode,
  });

  final String id;
  final String name;
  final double unitPrice;
  final int quantity;
  final bool isLoose;
  final String? subtitle;
  final String? barcode;

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({
    String? id,
    String? name,
    double? unitPrice,
    int? quantity,
    bool? isLoose,
    String? subtitle,
    String? barcode,
  }) {
    return CartItem(
      id: id ?? this.id,
      name: name ?? this.name,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      isLoose: isLoose ?? this.isLoose,
      subtitle: subtitle ?? this.subtitle,
      barcode: barcode ?? this.barcode,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'isLoose': isLoose,
        'subtitle': subtitle,
        'barcode': barcode,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        unitPrice: (json['unitPrice'] as num? ?? 0).toDouble(),
        quantity: (json['quantity'] as num? ?? 1).toInt(),
        isLoose: json['isLoose'] as bool? ?? false,
        subtitle: json['subtitle'] as String?,
        barcode: json['barcode'] as String?,
      );
}

class SavedBill {
  const SavedBill({
    required this.id,
    required this.billNumber,
    required this.createdAt,
    required this.items,
    required this.total,
    required this.paymentMode,
    this.cashReceived,
    this.changeReturned,
    this.customerPhone,
  });

  final String id;
  final int billNumber;
  final DateTime createdAt;
  final List<CartItem> items;
  final double total;
  final String paymentMode; // 'UPI' or 'CASH'
  final double? cashReceived;
  final double? changeReturned;
  final String? customerPhone;

  Map<String, dynamic> toJson() => {
        'id': id,
        'billNumber': billNumber,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'total': total,
        'paymentMode': paymentMode,
        'cashReceived': cashReceived,
        'changeReturned': changeReturned,
        'customerPhone': customerPhone,
      };

  factory SavedBill.fromJson(Map<String, dynamic> json) => SavedBill(
        id: json['id'] as String? ?? '',
        billNumber: (json['billNumber'] as num? ?? 0).toInt(),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: (json['total'] as num? ?? 0).toDouble(),
        paymentMode: json['paymentMode'] as String? ?? 'UPI',
        cashReceived: (json['cashReceived'] as num?)?.toDouble(),
        changeReturned: (json['changeReturned'] as num?)?.toDouble(),
        customerPhone: json['customerPhone'] as String?,
      );
}
