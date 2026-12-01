import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../services/bill_utils.dart';
import '../state/store_controller.dart';
import 'checkout_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});

  final StoreController store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _shopNameCtrl;
  late final TextEditingController _upiCtrl;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.store.settings;
    _shopNameCtrl = TextEditingController(text: s.shopName);
    _upiCtrl = TextEditingController(text: s.upiId);
    _phoneCtrl = TextEditingController(text: s.shopPhone);
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _upiCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    final name = _shopNameCtrl.text.trim().isEmpty
        ? 'Sharma Kirana'
        : _shopNameCtrl.text.trim();
    await widget.store.updateSettings(
      widget.store.settings.copyWith(
        shopName: name,
        upiId: _upiCtrl.text.trim(),
        shopPhone: _phoneCtrl.text.trim(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF059669),
        content: Text('Shop settings saved'),
      ),
    );
  }

  Future<void> _showTestOneRupeeQr() async {
    final upi = _upiCtrl.text.trim();
    if (upi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your UPI ID first to test ₹1 QR')),
      );
      return;
    }
    await _saveSettings();
    if (!mounted) return;
    final uri = buildUpiUri(
      upiId: upi,
      shopName: _shopNameCtrl.text.trim().isEmpty
          ? 'Sharma Kirana'
          : _shopNameCtrl.text.trim(),
      amount: 1.0,
      note: 'ScanBill Rs 1 Test',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified_outlined, color: Color(0xFF059669)),
            SizedBox(width: 8),
            Text('Test ₹1 UPI Payment'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: QrImageView(
                data: uri,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'UPI: $upi',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Scan this QR with another phone and send ₹1 to verify your UPI ID before billing customers.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackupFile() async {
    try {
      final jsonStr = widget.store.exportBackupJson();
      final dir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final file = File('${dir.path}/scanbill_backup_$stamp.json');
      await file.writeAsString(jsonStr);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: 'ScanBill Backup ($stamp)',
          text: 'ScanBill shop catalog & settings backup',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup export failed: $e')),
      );
    }
  }

  Future<void> _copyBackupJson() async {
    final jsonStr = widget.store.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup JSON copied to clipboard')),
    );
  }

  Future<void> _restoreFromFile() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select ScanBill Backup JSON',
        type: FileType.any,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final raw = utf8.decode(bytes);

      final counts = await widget.store.importBackupJson(raw);
      _syncControllers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF059669),
          content: Text(
            'Restored ${counts.products} products, ${counts.looseItems} loose items, ${counts.bills} bills',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Restore failed: $e'),
        ),
      );
    }
  }

  Future<void> _restoreFromPasteDialog() async {
    final ctrl = TextEditingController();
    final jsonText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste Backup JSON'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: '{"app": "ScanBill", ...}',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (jsonText == null || jsonText.isEmpty) return;
    try {
      final counts = await widget.store.importBackupJson(jsonText);
      _syncControllers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF059669),
          content: Text(
            'Restored ${counts.products} products, ${counts.looseItems} loose items, ${counts.bills} bills',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Invalid backup JSON: $e'),
        ),
      );
    }
  }

  void _syncControllers() {
    final s = widget.store.settings;
    _shopNameCtrl.text = s.shopName;
    _upiCtrl.text = s.upiId;
    _phoneCtrl.text = s.shopPhone;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final bills = store.recentBills;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Today's Quick Summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "TODAY'S SALES",
                      style: TextStyle(
                        color: Color(0xFFBFDBFE),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupees(store.todaySalesTotal),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      '${store.todayBillsCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'Bills Today',
                      style: TextStyle(
                        color: Color(0xFFDBEAFE),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Shop Settings Card
        _SectionCard(
          title: 'Shop Setup & UPI',
          icon: Icons.storefront,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _shopNameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Shop Name',
                  hintText: 'Sharma Kirana',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _upiCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Shop UPI ID',
                  hintText: 'sharma@okaxis',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Shop Phone (optional, shown on receipt)',
                  hintText: '9876543210',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Scanner Beep Sound',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                value: store.settings.soundEnabled,
                onChanged: (v) => store.updateSettings(
                  store.settings.copyWith(soundEnabled: v),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showTestOneRupeeQr,
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Test ₹1 UPI'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saveSettings,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Settings'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Data Backup & Restore Card
        _SectionCard(
          title: 'Backup & Restore Data',
          icon: Icons.backup_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Currently saved: ${store.products.length} barcodes, ${store.looseItems.length} loose items, ${store.recentBills.length} bills.',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _exportBackupFile,
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Export JSON'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copyBackupJson,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy JSON'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _restoreFromFile,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Restore File'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _restoreFromPasteDialog,
                      icon: const Icon(Icons.paste),
                      label: const Text('Paste JSON'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Recent Bills History
        _SectionCard(
          title: 'Recent Bills (${bills.length})',
          icon: Icons.receipt_long,
          child: bills.isEmpty
              ? const Text(
                  'Completed bills will appear here so you can preview or resend them on WhatsApp.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                )
              : Column(
                  children: [
                    for (final b in bills.take(15))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: b.paymentMode == 'UPI'
                              ? const Color(0xFFDBEAFE)
                              : const Color(0xFFECFDF5),
                          child: Icon(
                            b.paymentMode == 'UPI'
                                ? Icons.qr_code_2
                                : Icons.payments_outlined,
                            color: b.paymentMode == 'UPI'
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFF059669),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          'Bill #${b.billNumber} • ${formatRupees(b.total)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${DateFormat('dd MMM, hh:mm a').format(b.createdAt)} • ${b.items.length} item${b.items.length == 1 ? '' : 's'} (${b.paymentMode})',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          final text = formatReceiptText(
                            settings: store.settings,
                            items: b.items,
                            total: b.total,
                            billNumber: b.billNumber,
                            timestamp: b.createdAt,
                            paymentMode: b.paymentMode,
                            cashReceived: b.cashReceived,
                            changeReturned: b.changeReturned,
                          );
                          showReceiptPreviewDialog(
                            context: context,
                            receiptText: text,
                            customerPhone: b.customerPhone,
                          );
                        },
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF1D4ED8), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
