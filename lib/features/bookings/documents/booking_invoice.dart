import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/domain/models.dart';
import '../../../core/presentation/common_widgets.dart';

const _ink = PdfColor.fromInt(0xFF172C44);
const _muted = PdfColor.fromInt(0xFF546578);
const _line = PdfColor.fromInt(0xFFD9E1EA);
const _light = PdfColor.fromInt(0xFFF1F5FA);
const _invoiceCompanyName = 'KATHIRAVAN AGENCIES';
const _headerRule = pw.BorderSide(color: _ink, width: 0.75);

Future<Uint8List> buildBookingInvoice({
  required AgencySettings agency,
  required AgencyOrder order,
  required Customer? customer,
  required Product? product,
  required List<Payment> payments,
  required String paymentStatus,
}) async {
  final regular = await rootBundle.load('assets/invoice/Roboto-Regular.ttf');
  final boldFont = await rootBundle.load('assets/invoice/Roboto-Bold.ttf');
  final pdf = pw.Document(
    title: 'Invoice ${order.number}',
    author: _invoiceCompanyName,
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(boldFont),
    ),
  );
  final subtotal = order.unitPrice * order.quantity;
  final netByMethod = <String, double>{};
  for (final payment in payments) {
    final method = payment.method;
    netByMethod[method] = (netByMethod[method] ?? 0) + payment.amount;
  }
  final methods = [
    for (final entry in netByMethod.entries)
      if (entry.value > 0.001) entry.key,
  ]..sort();
  final paymentMethod = methods.isNotEmpty
      ? methods.join(' + ')
      : payments.isEmpty
      ? 'Not yet recorded'
      : 'No net payments';
  final paid = netByMethod.values.fold<double>(
    0,
    (sum, amount) => sum + amount,
  );
  final balance = (order.total - paid).clamp(0, order.total);
  final description = [
    product?.name ?? 'Gas cylinder',
    if (product != null) '${product.type} · ${product.sizeLabel} kg',
  ].join('\n');
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _ink);

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              order.number,
              style: const pw.TextStyle(color: _muted, fontSize: 9),
            ),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(color: _muted, fontSize: 9),
            ),
          ],
        ),
      ),
      build: (context) => [
        _invoiceHeading(agency, order, customer, paymentStatus, paymentMethod),
        pw.SizedBox(height: 18),
        pw.TableHelper.fromTextArray(
          headers: ['Cylinder', 'Qty', 'Unit price', 'Amount'],
          data: [
            [
              description,
              order.quantity.toString(),
              _amount(order.unitPrice),
              _amount(subtotal),
            ],
          ],
          columnWidths: const {
            0: pw.FlexColumnWidth(5),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2),
          },
          cellAlignments: const {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerRight,
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
          },
          headerStyle: bold,
          headerDecoration: const pw.BoxDecoration(color: _light),
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _line),
            bottom: pw.BorderSide(color: _line),
          ),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 8,
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 232,
            child: pw.Column(
              children: [
                _totalLine('Subtotal', subtotal),
                _totalLine('Delivery charge', order.deliveryCharge),
                _totalLine('Discount', -order.discount),
                pw.Divider(color: _line),
                _totalLine('Invoice total', order.total, emphasize: true),
                _totalLine('Payments received (net)', paid),
                pw.Container(
                  color: _light,
                  margin: const pw.EdgeInsets.only(top: 5),
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: _totalLine('Balance due', balance, emphasize: true),
                ),
              ],
            ),
          ),
        ),
        if (payments.isNotEmpty) ...[
          pw.SizedBox(height: 21),
          pw.Text('Payment history', style: bold.copyWith(fontSize: 12)),
          pw.SizedBox(height: 7),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Method', 'Reference', 'Amount'],
            data: [
              for (final payment in payments)
                [
                  _invoiceDate(payment.date),
                  payment.refundOf == null
                      ? payment.method
                      : '${payment.method} refund',
                  payment.reference,
                  _amount(payment.amount),
                ],
            ],
            headerStyle: bold,
            headerDecoration: const pw.BoxDecoration(color: _light),
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerRight,
            },
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: _line),
              bottom: pw.BorderSide(color: _line),
            ),
          ),
        ],
      ],
    ),
  );

  return pdf.save();
}

pw.Widget _invoiceHeading(
  AgencySettings agency,
  AgencyOrder order,
  Customer? customer,
  String paymentStatus,
  String paymentMethod,
) {
  final company = [
    ('Company Name', _invoiceCompanyName),
    (
      'Branch Address',
      'NO.85 PERIYAVAR SHANMUGANAR STREET, TIRUPATTUR - 635601',
    ),
    ('State', 'TAMILNADU'),
    ('Contact', '9655222463'),
    if (_agencyGstin(agency.details) case final gstin?) ('GSTIN', gstin),
  ];
  final booking = [
    ('Date', _invoiceDate(order.createdAt)),
    ('Booking order no.', order.number),
    ('Consumer no.', customer?.consumerNumber ?? ''),
    ('Payment status', paymentStatus),
    ('Payment method', paymentMethod),
  ];
  final customerAddress = [
    ('Bill To', customer?.name ?? ''),
    ('Address', customer?.address ?? ''),
    ('Area', customer?.area ?? ''),
  ];
  final customerContact = [
    ('Contact', customer?.phone ?? ''),
    if (customer?.type case final type? when type.trim().isNotEmpty)
      ('Customer type', type),
    if (customer?.gstNumber case final gstin? when gstin.trim().isNotEmpty)
      ('GSTIN', gstin),
  ];
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _ink);

  return pw.Container(
    decoration: const pw.BoxDecoration(
      border: pw.Border.fromBorderSide(_headerRule),
    ),
    child: pw.Column(
      children: [
        _headingColumns(
          _headingFields(company, labelWidth: 86),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text('INVOICE', style: bold.copyWith(fontSize: 18)),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: _ink, width: 0.5),
                columnWidths: const {
                  0: pw.FixedColumnWidth(83),
                  1: pw.FlexColumnWidth(),
                },
                children: [
                  for (final (label, value) in booking)
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          child: pw.Text(
                            label,
                            style: bold.copyWith(fontSize: 9),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          child: pw.Text(
                            value.isEmpty ? '-' : value,
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: _headerRule),
          ),
          child: _headingColumns(
            _headingFields(customerAddress, labelWidth: 86),
            _headingFields(customerContact, labelWidth: 79),
          ),
        ),
      ],
    ),
  );
}

pw.Widget _headingColumns(pw.Widget left, pw.Widget right) => pw.Table(
  border: const pw.TableBorder(verticalInside: _headerRule),
  columnWidths: const {0: pw.FlexColumnWidth(1.1), 1: pw.FlexColumnWidth()},
  children: [
    pw.TableRow(
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(9), child: left),
        pw.Padding(padding: const pw.EdgeInsets.all(9), child: right),
      ],
    ),
  ],
);

pw.Widget _headingFields(
  List<(String, String)> fields, {
  required double labelWidth,
}) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    for (final (label, value) in fields)
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: labelWidth,
              child: pw.Text(
                '$label:',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                value.trim().isEmpty ? '-' : value.trim(),
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
      ),
  ],
);

String? _agencyGstin(String text) {
  for (final line in text.split('\n')) {
    final colon = line.indexOf(':');
    if (colon < 0) continue;
    final label = line.substring(0, colon).trim().toLowerCase();
    final value = line.substring(colon + 1).trim();
    if ((label == 'gstin' || label == 'gst number') && value.isNotEmpty) {
      return value;
    }
  }
  return null;
}

pw.Widget _totalLine(String label, num amount, {bool emphasize = false}) {
  final style = pw.TextStyle(
    color: _ink,
    fontWeight: emphasize ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: style),
        pw.Text(_amount(amount), style: style),
      ],
    ),
  );
}

String _amount(num amount) {
  final formatted = amount.abs().toStringAsFixed(2);
  return '${amount < 0 ? '-' : ''}₹$formatted';
}

String _invoiceDate(DateTime date) =>
    shortDate(date.toLocal()).replaceAll('/', '-');
