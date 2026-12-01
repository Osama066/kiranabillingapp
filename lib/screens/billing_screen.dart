import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/models.dart';
import '../services/bill_utils.dart';
import '../state/store_controller.dart';
import 'checkout_sheet.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({
    super.key,
    required this.store,
    required this.onGoToCatalog,
    required this.onGoToSettings,
  });

  final StoreController store;
  final VoidCallback onGoToCatalog;
  final VoidCallback onGoToSettings;

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 350,
    facing: CameraFacing.back,
  );

  bool _scannerExpanded = true;
  bool _scannerPaused = false;
  bool _torchOn = false;
  bool _dialogOpen = false;
  String? _lastScannedCode;
  DateTime? _lastScannedAt;
  String? _beepBannerText;
  Timer? _bannerTimer;

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _scannerController.dispose();
    super.dispose();
  }

  void _showBeepBanner(String text) {
    _bannerTimer?.cancel();
    setState(() => _beepBannerText = text);
    _bannerTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _beepBannerText = null);
    });
  }

  Future<void> _handleBarcodeDetected(BarcodeCapture capture) async {
    if (_scannerPaused || _dialogOpen) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw == null || raw.isEmpty) continue;
      await _processBarcode(raw, fromCamera: true);
      break;
    }
  }

  Future<void> _processBarcode(String rawCode, {bool fromCamera = false}) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    if (fromCamera) {
      final now = DateTime.now();
      if (_lastScannedCode == code &&
          _lastScannedAt != null &&
          now.difference(_lastScannedAt!) < const Duration(milliseconds: 1800)) {
        return;
      }
      _lastScannedCode = code;
      _lastScannedAt = now;
    }

    await BeepService.instance.playBeep(
      enabled: widget.store.settings.soundEnabled,
    );

    final existing = widget.store.findByBarcode(code);
    if (existing != null) {
      widget.store.addPackagedToCart(existing);
      _showBeepBanner('BEEP! +1 ${existing.name} (${formatRupees(existing.price)})');
      return;
    }

    if (!mounted) return;
    _dialogOpen = true;
    await _showLearnBarcodeSheet(code);
    _dialogOpen = false;
  }

  Future<void> _showLearnBarcodeSheet(String barcode) async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<PackagedProduct>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'New Barcode — Save Once',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Code: $barcode',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Product Name',
                  hintText: 'e.g. Maggi 70g, Parle-G Biscuit',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter product name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Price (₹)',
                  prefixText: '₹ ',
                  hintText: 'e.g. 14',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final p = double.tryParse((v ?? '').trim());
                  if (p == null || p <= 0) return 'Enter valid price';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.of(ctx).pop(
                    PackagedProduct(
                      barcode: barcode,
                      name: nameCtrl.text.trim(),
                      price: double.parse(priceCtrl.text.trim()),
                    ),
                  );
                },
                icon: const Icon(Icons.save_alt),
                label: const Text('Save & Add to Bill'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    nameCtrl.dispose();
    priceCtrl.dispose();

    if (saved != null) {
      await widget.store.upsertProduct(saved);
      widget.store.addPackagedToCart(saved);
      _showBeepBanner('Saved & Added: ${saved.name} (${formatRupees(saved.price)})');
    }
  }

  Future<void> _showManualOrTestBarcodeSheet() async {
    final codeCtrl = TextEditingController();
    _dialogOpen = true;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Manual / Test Barcode Scan',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Type a torn barcode or tap a demo barcode to test scanning on an emulator.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: codeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Enter Barcode Number',
                      hintText: '8901234567893',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) Navigator.of(ctx).pop(v.trim());
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    if (codeCtrl.text.trim().isNotEmpty) {
                      Navigator.of(ctx).pop(codeCtrl.text.trim());
                    }
                  },
                  child: const Text('Scan'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Quick Demo Barcodes',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final demo in const [
                  ('8901058000290', 'Maggi (8901...290)'),
                  ('8901719110016', 'Biscuit (8901...016)'),
                  ('8901030865213', 'Soap (8901...213)'),
                  ('8901234567893', 'New Item (8901...893)'),
                ])
                  ActionChip(
                    avatar: const Icon(Icons.qr_code, size: 16),
                    label: Text(demo.$2),
                    onPressed: () => Navigator.of(ctx).pop(demo.$1),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    _dialogOpen = false;

    if (picked != null && picked.isNotEmpty) {
      await _processBarcode(picked);
    }
  }

  Future<void> _showLooseItemSheet(LooseItem item) async {
    String mode = 'WEIGHT'; // 'WEIGHT' or 'AMOUNT'
    double grams = 500;
    double rupees = 50;
    final customCtrl = TextEditingController(text: '500');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final calculatedPrice = mode == 'WEIGHT'
              ? (grams / 1000.0) * item.ratePerKg
              : rupees;
          final calculatedGrams = mode == 'WEIGHT'
              ? grams
              : (item.ratePerKg > 0 ? (rupees / item.ratePerKg) * 1000.0 : 0.0);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.scale,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Rate: ${formatRupees(item.ratePerKg)} / ${item.unit}',
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                      value: 'WEIGHT',
                      icon: Icon(Icons.monitor_weight_outlined),
                      label: Text('By Weight (g/kg)'),
                    ),
                    ButtonSegment<String>(
                      value: 'AMOUNT',
                      icon: Icon(Icons.currency_rupee),
                      label: Text('By Amount (₹)'),
                    ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (sel) {
                    setModalState(() {
                      mode = sel.first;
                      customCtrl.text = mode == 'WEIGHT'
                          ? grams.round().toString()
                          : rupees.round().toString();
                    });
                  },
                ),
                const SizedBox(height: 14),
                if (mode == 'WEIGHT') ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final g in [100.0, 250.0, 500.0, 750.0, 1000.0, 2000.0])
                        ChoiceChip(
                          label: Text(formatWeight(g)),
                          selected: grams == g,
                          onSelected: (_) => setModalState(() {
                            grams = g;
                            customCtrl.text = g.round().toString();
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Custom Weight (grams)',
                      suffixText: 'g',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      setModalState(() {
                        grams = double.tryParse(v.trim()) ?? 0;
                      });
                    },
                  ),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in [10.0, 20.0, 50.0, 100.0, 200.0])
                        ChoiceChip(
                          label: Text('₹${r.toInt()}'),
                          selected: rupees == r,
                          onSelected: (_) => setModalState(() {
                            rupees = r;
                            customCtrl.text = r.toInt().toString();
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Custom Amount (₹)',
                      prefixText: '₹ ',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      setModalState(() {
                        rupees = double.tryParse(v.trim()) ?? 0;
                      });
                    },
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Weight: ${formatWeight(calculatedGrams)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF065F46),
                        ),
                      ),
                      Text(
                        formatRupees(calculatedPrice),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: calculatedPrice <= 0
                      ? null
                      : () async {
                          await BeepService.instance.playBeep(
                            enabled: widget.store.settings.soundEnabled,
                          );
                          final displayName = mode == 'WEIGHT'
                              ? '${item.name} ${formatWeight(grams)}'
                              : '${item.name} ${formatRupees(rupees)} ka';
                          final subtitle =
                              '${formatWeight(calculatedGrams)} @ ${formatRupees(item.ratePerKg)}/${item.unit}';
                          widget.store.addLooseToCart(
                            item: item,
                            displayName: displayName,
                            price: calculatedPrice,
                            subtitle: subtitle,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          _showBeepBanner(
                            'Added: $displayName (${formatRupees(calculatedPrice)})',
                          );
                        },
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(
                    'Add to Bill (${formatRupees(calculatedPrice)})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    customCtrl.dispose();
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      setState(() => _torchOn = !_torchOn);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final cart = store.cart;
    final looseItems = store.looseItems;

    return Column(
      children: [
        // Top Compact Barcode Scanner Section
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          color: const Color(0xFF0F172A),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.qr_code_scanner,
                      color: Color(0xFF60A5FA),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _scannerExpanded
                            ? (_scannerPaused ? 'Scanner Paused' : 'Camera Scanner Ready')
                            : 'Camera Scanner Hidden',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showManualOrTestBarcodeSheet,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF93C5FD),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.dialpad, size: 16),
                      label: const Text('Manual / Test'),
                    ),
                    IconButton(
                      tooltip: _scannerExpanded ? 'Hide camera' : 'Show camera',
                      visualDensity: VisualDensity.compact,
                      color: Colors.white70,
                      icon: Icon(
                        _scannerExpanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                      ),
                      onPressed: () =>
                          setState(() => _scannerExpanded = !_scannerExpanded),
                    ),
                  ],
                ),
              ),
              if (_scannerExpanded)
                SizedBox(
                  height: 168,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_scannerPaused)
                        MobileScanner(
                          controller: _scannerController,
                          onDetect: _handleBarcodeDetected,
                          errorBuilder: (ctx, error) => Container(
                            color: const Color(0xFF1E293B),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.videocam_off_outlined,
                                  color: Colors.white70,
                                  size: 32,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Camera unavailable (${error.errorCode.name})',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FilledButton.tonalIcon(
                                  onPressed: _showManualOrTestBarcodeSheet,
                                  icon: const Icon(Icons.dialpad, size: 16),
                                  label: const Text('Use Manual / Demo Barcode'),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          color: const Color(0xFF1E293B),
                          child: const Center(
                            child: Text(
                              'Scanner Paused — tap Play to resume',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                      // Center scan frame & red laser line
                      IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 240,
                            height: 92,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _beepBannerText != null
                                    ? const Color(0xFF34D399)
                                    : Colors.white.withValues(alpha: 0.75),
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Container(
                                height: 2,
                                margin: const EdgeInsets.symmetric(horizontal: 10),
                                color: _beepBannerText != null
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFFEF4444).withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Bottom-right quick camera controls
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Row(
                          children: [
                            _ScannerPillButton(
                              icon: _torchOn ? Icons.flash_on : Icons.flash_off,
                              onTap: _toggleTorch,
                            ),
                            const SizedBox(width: 6),
                            _ScannerPillButton(
                              icon: _scannerPaused
                                  ? Icons.play_arrow
                                  : Icons.pause,
                              onTap: () => setState(
                                () => _scannerPaused = !_scannerPaused,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _ScannerPillButton(
                              icon: store.settings.soundEnabled
                                  ? Icons.volume_up
                                  : Icons.volume_off,
                              onTap: () => store.updateSettings(
                                store.settings.copyWith(
                                  soundEnabled: !store.settings.soundEnabled,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Beep feedback toast overlay
                      if (_beepBannerText != null)
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF059669),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _beepBannerText!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // Khula Saaman (Loose Items) Quick Strip
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.scale_outlined,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Khula Saaman (Loose Items)',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: widget.onGoToCatalog,
                    child: const Text(
                      'Edit Rates',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: looseItems.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final item = looseItems[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _showLooseItemSheet(item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: Color(0xFF92400E),
                              ),
                            ),
                            Text(
                              '${formatRupees(item.ratePerKg)}/${item.unit}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Current Bill Cart Header + List
        Expanded(
          child: cart.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shopping_basket_outlined,
                          size: 52,
                          color: Colors.blueGrey.shade300,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Bill is empty',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Scan a packet barcode above, tap Manual/Test, or pick a Khula Saaman item to start billing.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 8, 4),
                      child: Row(
                        children: [
                          Text(
                            'Current Bill #${store.nextBillNumber} (${store.cartItemCount} item${store.cartItemCount == 1 ? '' : 's'})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: store.clearCart,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.delete_sweep, size: 18),
                            label: const Text('Clear'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        itemCount: cart.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final item = cart[i];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.isLoose
                                            ? (item.subtitle ?? 'Loose item')
                                            : '${formatRupees(item.unitPrice)} each',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!item.isLoose)
                                  Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(Icons.remove, size: 16),
                                          onPressed: () =>
                                              store.decrementCartQty(item.id),
                                        ),
                                        Text(
                                          '${item.quantity}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(Icons.add, size: 16),
                                          onPressed: () =>
                                              store.incrementCartQty(item.id),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    color: const Color(0xFFDC2626),
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () =>
                                        store.removeCartItem(item.id),
                                  ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 68,
                                  child: Text(
                                    formatRupees(item.lineTotal),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),

        // Sticky Checkout Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TOTAL (${store.cartItemCount} item${store.cartItemCount == 1 ? '' : 's'})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  Text(
                    formatRupees(store.cartTotal),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF059669),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FilledButton.icon(
                  onPressed: cart.isEmpty
                      ? null
                      : () => showCheckoutSheet(
                            context: context,
                            store: store,
                            onGoToSettings: widget.onGoToSettings,
                          ),
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text(
                    'Pay / UPI QR',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScannerPillButton extends StatelessWidget {
  const _ScannerPillButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
