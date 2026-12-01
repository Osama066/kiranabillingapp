import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../services/bill_utils.dart';
import '../state/store_controller.dart';

Future<void> showCheckoutSheet({
  required BuildContext context,
  required StoreController store,
  required VoidCallback onGoToSettings,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CheckoutSheet(
      store: store,
      onGoToSettings: onGoToSettings,
    ),
  );
}

Future<void> showReceiptPreviewDialog({
  required BuildContext context,
  required String receiptText,
  String? customerPhone,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.receipt_long, color: Color(0xFF1D4ED8)),
          SizedBox(width: 8),
          Text('Bill Receipt'),
        ],
      ),
      content: SingleChildScrollView(
        child: Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: SelectableText(
            receiptText,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: receiptText));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Receipt copied to clipboard')),
              );
            }
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy'),
        ),
        TextButton.icon(
          onPressed: () async {
            await SharePlus.instance.share(
              ShareParams(text: receiptText, subject: 'Kirana Bill Receipt'),
            );
          },
          icon: const Icon(Icons.share, size: 18),
          label: const Text('Share'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
          ),
          onPressed: () async {
            await launchWhatsAppReceipt(
              message: receiptText,
              phone: customerPhone,
            );
          },
          icon: const Icon(Icons.chat, size: 18),
          label: const Text('WhatsApp'),
        ),
      ],
    ),
  );
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({
    required this.store,
    required this.onGoToSettings,
  });

  final StoreController store;
  final VoidCallback onGoToSettings;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  String _mode = 'UPI'; // 'UPI' or 'CASH'
  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  double _cashGiven = 0;

  @override
  void dispose() {
    _cashController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _setCash(double value) {
    setState(() {
      _cashGiven = value;
      _cashController.text = value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toStringAsFixed(2);
    });
  }

  String _buildCurrentReceipt() {
    final total = widget.store.cartTotal;
    final change = _mode == 'CASH' && _cashGiven >= total
        ? _cashGiven - total
        : null;
    return formatReceiptText(
      settings: widget.store.settings,
      items: widget.store.cart,
      total: total,
      billNumber: widget.store.nextBillNumber,
      paymentMode: _mode,
      cashReceived: _mode == 'CASH' && _cashGiven > 0 ? _cashGiven : null,
      changeReturned: change,
    );
  }

  Future<void> _sendWhatsApp() async {
    final receipt = _buildCurrentReceipt();
    await launchWhatsAppReceipt(
      message: receipt,
      phone: _phoneController.text.trim(),
    );
  }

  Future<void> _completeBill() async {
    final total = widget.store.cartTotal;
    final change = _mode == 'CASH' && _cashGiven >= total
        ? double.parse((_cashGiven - total).toStringAsFixed(2))
        : null;
    final bill = await widget.store.completeBill(
      paymentMode: _mode,
      cashReceived: _mode == 'CASH' && _cashGiven > 0 ? _cashGiven : null,
      changeReturned: change,
      customerPhone: _phoneController.text.trim(),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF059669),
        content: Text(
          'Bill #${bill.billNumber} completed (${formatRupees(bill.total)} via ${bill.paymentMode})',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final total = store.cartTotal;
    final settings = store.settings;
    final hasUpi = settings.upiId.trim().isNotEmpty;
    final change = _cashGiven - total;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.shopName,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Bill #${store.nextBillNumber} • ${store.cartItemCount} item${store.cartItemCount == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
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
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Text(
                    formatRupees(total),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF059669),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'UPI',
                  icon: Icon(Icons.qr_code_2),
                  label: Text('Exact UPI QR'),
                ),
                ButtonSegment<String>(
                  value: 'CASH',
                  icon: Icon(Icons.payments_outlined),
                  label: Text('Cash & Change'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (sel) => setState(() => _mode = sel.first),
            ),
            const SizedBox(height: 16),
            if (_mode == 'UPI') ...[
              if (!hasUpi)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.qr_code_scanner,
                        size: 40,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Add your Shop UPI ID to generate exact-amount QR codes',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onGoToSettings();
                        },
                        icon: const Icon(Icons.settings),
                        label: const Text('Set UPI ID in Settings'),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: QrImageView(
                          data: buildUpiUri(
                            upiId: settings.upiId,
                            shopName: settings.shopName,
                            amount: total,
                            note: 'Bill #${store.nextBillNumber}',
                          ),
                          version: QrVersions.auto,
                          size: 196,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'EXACT AMOUNT ${formatRupees(total)}',
                          style: const TextStyle(
                            color: Color(0xFF1D4ED8),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'UPI ID: ${settings.upiId}',
                        style: const TextStyle(
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Scan with GPay, PhonePe, Paytm or BHIM',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Cash Received from Customer',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: Text('Exact ${formatRupees(total)}'),
                          onPressed: () => _setCash(total),
                        ),
                        for (final note in [50.0, 100.0, 200.0, 500.0, 2000.0])
                          ActionChip(
                            label: Text('₹${note.toInt()}'),
                            backgroundColor: _cashGiven == note
                                ? const Color(0xFFDBEAFE)
                                : null,
                            onPressed: () => _setCash(note),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _cashController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Custom Cash Amount (₹)',
                        prefixText: '₹ ',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) {
                        setState(() {
                          _cashGiven = double.tryParse(val.trim()) ?? 0;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_cashGiven > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: change >= 0
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: change >= 0
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFFFCA5A5),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              change >= 0 ? 'WAPAS (Change)' : 'Balance Short',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: change >= 0
                                    ? const Color(0xFF047857)
                                    : const Color(0xFFB91C1C),
                              ),
                            ),
                            Text(
                              formatRupees(change.abs()),
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 22,
                                color: change >= 0
                                    ? const Color(0xFF047857)
                                    : const Color(0xFFB91C1C),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Customer WhatsApp No. (optional)',
                hintText: '10-digit mobile number',
                prefixText: '+91 ',
                prefixIcon: Icon(Icons.phone_android),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showReceiptPreviewDialog(
                      context: context,
                      receiptText: _buildCurrentReceipt(),
                      customerPhone: _phoneController.text.trim(),
                    ),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('Receipt'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _sendWhatsApp,
                    icon: const Icon(Icons.chat),
                    label: const Text('Send on WhatsApp'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _completeBill,
              icon: const Icon(Icons.check_circle),
              label: const Text(
                'Mark Paid & New Bill',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1D4ED8),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
