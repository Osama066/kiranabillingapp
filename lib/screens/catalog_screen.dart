import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/bill_utils.dart';
import '../state/store_controller.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.store,
    required this.onAddedToBill,
  });

  final StoreController store;
  final VoidCallback onAddedToBill;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  String _tab = 'PACKAGED'; // 'PACKAGED' or 'LOOSE'
  String _query = '';

  Future<void> _showProductDialog({PackagedProduct? existing}) async {
    final barcodeCtrl = TextEditingController(text: existing?.barcode ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null
          ? (existing.price == existing.price.roundToDouble()
              ? existing.price.toInt().toString()
              : existing.price.toStringAsFixed(2))
          : '',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<PackagedProduct>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Barcode Product' : 'Edit Product'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: barcodeCtrl,
                readOnly: existing != null,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Barcode',
                  hintText: '8901058000290',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter barcode' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Product Name',
                  hintText: 'Maggi 70g',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Price (₹)',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final p = double.tryParse((v ?? '').trim());
                  if (p == null || p <= 0) return 'Enter valid price';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(ctx).pop(
                PackagedProduct(
                  barcode: barcodeCtrl.text.trim(),
                  name: nameCtrl.text.trim(),
                  price: double.parse(priceCtrl.text.trim()),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    barcodeCtrl.dispose();
    nameCtrl.dispose();
    priceCtrl.dispose();

    if (saved != null) {
      await widget.store.upsertProduct(saved);
    }
  }

  Future<void> _showLooseItemDialog({LooseItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final rateCtrl = TextEditingController(
      text: existing != null
          ? (existing.ratePerKg == existing.ratePerKg.roundToDouble()
              ? existing.ratePerKg.toInt().toString()
              : existing.ratePerKg.toStringAsFixed(2))
          : '',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<LooseItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Khula Saaman' : 'Edit Loose Rate'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Item Name',
                  hintText: 'e.g. Toor Dal, Chawal, Cheeni',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter item name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: rateCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Rate per kg (₹)',
                  prefixText: '₹ ',
                  suffixText: '/ kg',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final r = double.tryParse((v ?? '').trim());
                  if (r == null || r <= 0) return 'Enter valid rate';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(ctx).pop(
                LooseItem(
                  id: existing?.id ??
                      'loose_${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  ratePerKg: double.parse(rateCtrl.text.trim()),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    rateCtrl.dispose();

    if (saved != null) {
      await widget.store.upsertLooseItem(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final allProducts = store.products;
    final filteredProducts = _query.trim().isEmpty
        ? allProducts
        : allProducts.where((p) {
            final q = _query.trim().toLowerCase();
            return p.name.toLowerCase().contains(q) ||
                p.barcode.toLowerCase().contains(q);
          }).toList();
    final looseItems = store.looseItems;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment<String>(
                  value: 'PACKAGED',
                  icon: const Icon(Icons.qr_code_2),
                  label: Text('Barcodes (${allProducts.length})'),
                ),
                ButtonSegment<String>(
                  value: 'LOOSE',
                  icon: const Icon(Icons.scale),
                  label: Text('Khula (${looseItems.length})'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (sel) => setState(() => _tab = sel.first),
            ),
          ),
          if (_tab == 'PACKAGED') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search product name or barcode...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: filteredProducts.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 48,
                              color: Colors.blueGrey.shade300,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No saved barcodes yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Scan any packet once on the Bill screen to save it automatically, or load sample kirana items to test.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await store.loadSampleKiranaProducts();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Loaded 5 sample kirana products',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.auto_awesome),
                              label: const Text('Load 5 Sample Kirana Items'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                      itemCount: filteredProducts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final p = filteredProducts[i];
                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: ListTile(
                            title: Text(
                              p.name,
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              p.barcode,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatRupees(p.price),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  tooltip: 'Add to current bill',
                                  icon: const Icon(
                                    Icons.add_shopping_cart,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                  onPressed: () {
                                    store.addPackagedToCart(p);
                                    widget.onAddedToBill();
                                  },
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) {
                                    if (action == 'edit') {
                                      _showProductDialog(existing: p);
                                    } else if (action == 'delete') {
                                      store.deleteProduct(p.barcode);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ] else ...[
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                itemCount: looseItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (ctx, i) {
                  final item = looseItems[i];
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFFEF3C7),
                        child: const Icon(
                          Icons.scale,
                          color: Color(0xFFD97706),
                        ),
                      ),
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${formatRupees(item.ratePerKg)} per ${item.unit}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () =>
                                _showLooseItemDialog(existing: item),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Color(0xFFDC2626),
                            ),
                            onPressed: () => store.deleteLooseItem(item.id),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tab == 'PACKAGED') {
            _showProductDialog();
          } else {
            _showLooseItemDialog();
          }
        },
        backgroundColor: const Color(0xFF1D4ED8),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(_tab == 'PACKAGED' ? 'Add Product' : 'Add Loose Item'),
      ),
    );
  }
}
