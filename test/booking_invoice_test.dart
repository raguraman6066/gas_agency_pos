import 'package:flutter_test/flutter_test.dart';
import 'package:gas_agencies/core/data/dummy_agency_repository.dart';
import 'package:gas_agencies/core/domain/models.dart';
import 'package:gas_agencies/features/bookings/documents/booking_invoice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generates a PDF for both unpaid and part-paid bookings', () async {
    final snapshot = await DummyAgencyRepository().load();
    for (final order in snapshot.orders) {
      final payments = snapshot.payments
          .where((payment) => payment.orderId == order.id)
          .toList();
      final bytes = await buildBookingInvoice(
        agency: payments.isEmpty
            ? snapshot.settings
            : const AgencySettings(details: 'GSTIN: TEST-GSTIN'),
        order: order,
        customer: snapshot.customers.firstWhere(
          (customer) => customer.id == order.customerId,
        ),
        product: snapshot.products.firstWhere(
          (product) => product.id == order.productId,
        ),
        payments: payments,
        paymentStatus: payments.isEmpty ? 'Unpaid' : 'Part-paid',
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(
        String.fromCharCodes(bytes.skip(bytes.length - 6)),
        endsWith('%%EOF\n'),
      );
    }
  });
}
