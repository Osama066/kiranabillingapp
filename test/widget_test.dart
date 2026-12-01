import 'package:flutter_test/flutter_test.dart';
import 'package:scanbill/models/models.dart';
import 'package:scanbill/services/bill_utils.dart';

void main() {
  test('UPI URI formats exact amount and encodes shop name', () {
    final uri = buildUpiUri(
      upiId: 'sharma@okaxis',
      shopName: 'Sharma Kirana',
      amount: 199,
      note: 'Bill #101',
    );
    expect(uri, contains('pa=sharma%40okaxis'));
    expect(uri, contains('pn=Sharma%20Kirana'));
    expect(uri, contains('am=199.00'));
    expect(uri, contains('cu=INR'));
  });

  test('Rupee and weight formatters format cleanly', () {
    expect(formatRupees(199), '₹199');
    expect(formatRupees(199.5), '₹199.50');
    expect(formatWeight(750), '750g');
    expect(formatWeight(1000), '1 kg');
    expect(formatWeight(1500), '1.5 kg');
  });

  test('Receipt text includes itemized products, total, and cash change', () {
    final text = formatReceiptText(
      settings: const ShopSettings(
        shopName: 'Sharma Kirana',
        upiId: 'sharma@okaxis',
      ),
      items: const [
        CartItem(
          id: '1',
          name: 'Biscuit 100g',
          unitPrice: 10,
          quantity: 2,
        ),
        CartItem(
          id: '2',
          name: 'Toor Dal 750g',
          unitPrice: 120,
          quantity: 1,
          isLoose: true,
        ),
      ],
      total: 140,
      billNumber: 101,
      paymentMode: 'CASH',
      cashReceived: 500,
      changeReturned: 360,
    );
    expect(text, contains('*SHARMA KIRANA*'));
    expect(text, contains('Biscuit 100g x2 — ₹20'));
    expect(text, contains('Toor Dal 750g — ₹120'));
    expect(text, contains('*TOTAL: ₹140*'));
    expect(text, contains('Change: ₹360'));
  });
}
