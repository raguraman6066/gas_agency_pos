import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class BookingInvoiceButton extends StatefulWidget {
  const BookingInvoiceButton({
    super.key,
    this.compact = false,
    required this.orderNumber,
    required this.buildInvoice,
  });

  final bool compact;
  final String orderNumber;
  final Future<Uint8List> Function() buildInvoice;

  @override
  State<BookingInvoiceButton> createState() => _BookingInvoiceButtonState();
}

class _BookingInvoiceButtonState extends State<BookingInvoiceButton> {
  bool _downloading = false;

  Future<void> _download() async {
    setState(() => _downloading = true);
    final orderNumber = widget.orderNumber.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    final name = 'invoice-$orderNumber';
    try {
      final bytes = await widget.buildInvoice();
      if (!mounted) return;
      final saved = await FileSaver.instance.saveAs(
        name: name,
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (kIsWeb && saved == null) {
        throw StateError('The browser did not start the download.');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not download the invoice. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _downloading ? null : _download;
    final label = _downloading ? 'Preparing invoice…' : 'Download invoice';
    final icon = _downloading
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.receipt_long_outlined, size: 18);
    if (widget.compact) {
      return IconButton(tooltip: label, onPressed: onPressed, icon: icon);
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
    );
  }
}
