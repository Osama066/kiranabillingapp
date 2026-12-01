import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

class StoreController extends ChangeNotifier {
  static const _kSettingsKey = 'scanbill_settings_v1';
  static const _kProductsKey = 'scanbill_products_v1';
  static const _kLooseItemsKey = 'scanbill_loose_items_v1';
  static const _kBillsKey = 'scanbill_bills_v1';
  static const _kBillCounterKey = 'scanbill_bill_counter_v1';

  ShopSettings _settings = ShopSettings.defaults();
  final Map<String, PackagedProduct> _products = {};
  final List<LooseItem> _looseItems = [];
  final List<CartItem> _cart = [];
  final List<SavedBill> _recentBills = [];
  int _nextBillNumber = 101;
  bool _loaded = false;

  ShopSettings get settings => _settings;
  bool get loaded => _loaded;
  int get nextBillNumber => _nextBillNumber;

  List<PackagedProduct> get products {
    final list = _products.values.toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  List<LooseItem> get looseItems => List.unmodifiable(_looseItems);
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<SavedBill> get recentBills => List.unmodifiable(_recentBills);

  double get cartTotal =>
      _cart.fold<double>(0, (sum, item) => sum + item.lineTotal);

  int get cartItemCount =>
      _cart.fold<int>(0, (sum, item) => sum + item.quantity);

  double get todaySalesTotal {
    final now = DateTime.now();
    return _recentBills
        .where(
          (b) =>
              b.createdAt.year == now.year &&
              b.createdAt.month == now.month &&
              b.createdAt.day == now.day,
        )
        .fold<double>(0, (sum, b) => sum + b.total);
  }

  int get todayBillsCount {
    final now = DateTime.now();
    return _recentBills
        .where(
          (b) =>
              b.createdAt.year == now.year &&
              b.createdAt.month == now.month &&
              b.createdAt.day == now.day,
        )
        .length;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final settingsRaw = prefs.getString(_kSettingsKey);
    if (settingsRaw != null) {
      try {
        _settings = ShopSettings.fromJson(
          jsonDecode(settingsRaw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final productsRaw = prefs.getString(_kProductsKey);
    _products.clear();
    if (productsRaw != null) {
      try {
        final decoded = jsonDecode(productsRaw) as List<dynamic>;
        for (final entry in decoded) {
          final p = PackagedProduct.fromJson(entry as Map<String, dynamic>);
          if (p.barcode.isNotEmpty) {
            _products[p.barcode] = p;
          }
        }
      } catch (_) {}
    }

    final looseRaw = prefs.getString(_kLooseItemsKey);
    _looseItems.clear();
    if (looseRaw != null) {
      try {
        final decoded = jsonDecode(looseRaw) as List<dynamic>;
        for (final entry in decoded) {
          final item = LooseItem.fromJson(entry as Map<String, dynamic>);
          if (item.name.isNotEmpty) {
            _looseItems.add(item);
          }
        }
      } catch (_) {}
    }

    if (_looseItems.isEmpty) {
      _looseItems.addAll(_defaultLooseItems());
    }

    final billsRaw = prefs.getString(_kBillsKey);
    _recentBills.clear();
    if (billsRaw != null) {
      try {
        final decoded = jsonDecode(billsRaw) as List<dynamic>;
        for (final entry in decoded) {
          _recentBills.add(SavedBill.fromJson(entry as Map<String, dynamic>));
        }
      } catch (_) {}
    }

    _nextBillNumber = prefs.getInt(_kBillCounterKey) ?? 101;
    _loaded = true;
    notifyListeners();
  }

  List<LooseItem> _defaultLooseItems() => const [
        LooseItem(id: 'loose_dal', name: 'Toor Dal', ratePerKg: 160),
        LooseItem(id: 'loose_chawal', name: 'Chawal', ratePerKg: 60),
        LooseItem(id: 'loose_cheeni', name: 'Cheeni', ratePerKg: 44),
        LooseItem(id: 'loose_atta', name: 'Atta', ratePerKg: 40),
      ];

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSettingsKey, jsonEncode(_settings.toJson()));
    await prefs.setString(
      _kProductsKey,
      jsonEncode(_products.values.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _kLooseItemsKey,
      jsonEncode(_looseItems.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _kBillsKey,
      jsonEncode(_recentBills.take(60).map((e) => e.toJson()).toList()),
    );
    await prefs.setInt(_kBillCounterKey, _nextBillNumber);
  }

  PackagedProduct? findByBarcode(String barcode) => _products[barcode.trim()];

  Future<void> updateSettings(ShopSettings updated) async {
    _settings = updated;
    notifyListeners();
    await _persist();
  }

  Future<void> upsertProduct(PackagedProduct product) async {
    final clean = product.copyWith(
      barcode: product.barcode.trim(),
      name: product.name.trim(),
    );
    if (clean.barcode.isEmpty || clean.name.isEmpty) return;
    _products[clean.barcode] = clean;
    notifyListeners();
    await _persist();
  }

  Future<void> deleteProduct(String barcode) async {
    _products.remove(barcode.trim());
    notifyListeners();
    await _persist();
  }

  Future<void> loadSampleKiranaProducts() async {
    const samples = [
      PackagedProduct(
        barcode: '8901058000290',
        name: 'Maggi 70g',
        price: 14,
      ),
      PackagedProduct(
        barcode: '8901719110016',
        name: 'Biscuit 100g',
        price: 10,
      ),
      PackagedProduct(
        barcode: '8901030865213',
        name: 'Soap',
        price: 38,
      ),
      PackagedProduct(
        barcode: '8904043901015',
        name: 'Tata Salt 1kg',
        price: 28,
      ),
      PackagedProduct(
        barcode: '8901052010233',
        name: 'Tata Tea 250g',
        price: 165,
      ),
    ];
    for (final p in samples) {
      _products.putIfAbsent(p.barcode, () => p);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> upsertLooseItem(LooseItem item) async {
    final idx = _looseItems.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      _looseItems[idx] = item;
    } else {
      _looseItems.add(item);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> deleteLooseItem(String id) async {
    _looseItems.removeWhere((e) => e.id == id);
    notifyListeners();
    await _persist();
  }

  void addPackagedToCart(PackagedProduct product) {
    final idx = _cart.indexWhere(
      (item) => !item.isLoose && item.barcode == product.barcode,
    );
    if (idx >= 0) {
      final existing = _cart[idx];
      _cart[idx] = existing.copyWith(
        quantity: existing.quantity + 1,
        unitPrice: product.price,
        name: product.name,
      );
    } else {
      _cart.insert(
        0,
        CartItem(
          id: 'pkg_${product.barcode}',
          name: product.name,
          unitPrice: product.price,
          quantity: 1,
          isLoose: false,
          barcode: product.barcode,
        ),
      );
    }
    notifyListeners();
  }

  void addLooseToCart({
    required LooseItem item,
    required String displayName,
    required double price,
    required String subtitle,
  }) {
    final roundedPrice = double.parse(price.toStringAsFixed(2));
    _cart.insert(
      0,
      CartItem(
        id: 'loose_${item.id}_${DateTime.now().microsecondsSinceEpoch}',
        name: displayName,
        unitPrice: roundedPrice,
        quantity: 1,
        isLoose: true,
        subtitle: subtitle,
      ),
    );
    notifyListeners();
  }

  void incrementCartQty(String id) {
    final idx = _cart.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    _cart[idx] = _cart[idx].copyWith(quantity: _cart[idx].quantity + 1);
    notifyListeners();
  }

  void decrementCartQty(String id) {
    final idx = _cart.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final current = _cart[idx];
    if (current.quantity <= 1) {
      _cart.removeAt(idx);
    } else {
      _cart[idx] = current.copyWith(quantity: current.quantity - 1);
    }
    notifyListeners();
  }

  void removeCartItem(String id) {
    _cart.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  Future<SavedBill> completeBill({
    required String paymentMode,
    double? cashReceived,
    double? changeReturned,
    String? customerPhone,
  }) async {
    final bill = SavedBill(
      id: 'bill_${DateTime.now().millisecondsSinceEpoch}',
      billNumber: _nextBillNumber,
      createdAt: DateTime.now(),
      items: List<CartItem>.from(_cart),
      total: double.parse(cartTotal.toStringAsFixed(2)),
      paymentMode: paymentMode,
      cashReceived: cashReceived,
      changeReturned: changeReturned,
      customerPhone: customerPhone?.trim().isEmpty == true
          ? null
          : customerPhone?.trim(),
    );
    _recentBills.insert(0, bill);
    if (_recentBills.length > 60) {
      _recentBills.removeRange(60, _recentBills.length);
    }
    _nextBillNumber++;
    _cart.clear();
    notifyListeners();
    await _persist();
    return bill;
  }

  String exportBackupJson() {
    final payload = {
      'app': 'ScanBill',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': _settings.toJson(),
      'nextBillNumber': _nextBillNumber,
      'products': _products.values.map((e) => e.toJson()).toList(),
      'looseItems': _looseItems.map((e) => e.toJson()).toList(),
      'recentBills': _recentBills.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<({int products, int looseItems, int bills})> importBackupJson(
    String rawJson,
  ) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format');
    }

    if (decoded['settings'] is Map<String, dynamic>) {
      _settings = ShopSettings.fromJson(
        decoded['settings'] as Map<String, dynamic>,
      );
    }

    if (decoded['products'] is List<dynamic>) {
      _products.clear();
      for (final item in decoded['products'] as List<dynamic>) {
        if (item is Map<String, dynamic>) {
          final p = PackagedProduct.fromJson(item);
          if (p.barcode.isNotEmpty && p.name.isNotEmpty) {
            _products[p.barcode] = p;
          }
        }
      }
    }

    if (decoded['looseItems'] is List<dynamic>) {
      final importedLoose = <LooseItem>[];
      for (final item in decoded['looseItems'] as List<dynamic>) {
        if (item is Map<String, dynamic>) {
          final li = LooseItem.fromJson(item);
          if (li.name.isNotEmpty) {
            importedLoose.add(li);
          }
        }
      }
      if (importedLoose.isNotEmpty) {
        _looseItems
          ..clear()
          ..addAll(importedLoose);
      }
    }

    if (decoded['recentBills'] is List<dynamic>) {
      _recentBills.clear();
      for (final item in decoded['recentBills'] as List<dynamic>) {
        if (item is Map<String, dynamic>) {
          _recentBills.add(SavedBill.fromJson(item));
        }
      }
    }

    if (decoded['nextBillNumber'] is num) {
      _nextBillNumber = (decoded['nextBillNumber'] as num).toInt();
    }

    notifyListeners();
    await _persist();
    return (
      products: _products.length,
      looseItems: _looseItems.length,
      bills: _recentBills.length,
    );
  }
}
