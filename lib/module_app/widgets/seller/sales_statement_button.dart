import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/seller_application_service.dart';

/// Downloads the seller's Sales Statement PDF and opens the share sheet.
class SalesStatementButton extends StatefulWidget {
  const SalesStatementButton({
    super.key,
    required this.start,
    required this.end,
    this.service = const SellerApplicationService(),
  });

  final String start, end;
  final SellerApplicationService service;

  @override
  State<SalesStatementButton> createState() => _SalesStatementButtonState();
}

class _SalesStatementButtonState extends State<SalesStatementButton> {
  bool _busy = false;

  String _day(String value) => value.length >= 10 ? value.substring(0, 10) : value;

  Future<void> _download() async {
    final messenger = ScaffoldMessenger.of(context);
    final start = _day(widget.start), end = _day(widget.end);
    if (kIsWeb) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Download the statement from the mobile app.')),
      );
      return;
    }
    if (start.isEmpty || end.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Select a sales period first.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await widget.service.salesStatement(start, end);
      final folder = await getTemporaryDirectory();
      final file = File(
        '${folder.path}/campushub-sales-statement-$start-to-$end.pdf',
      );
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'CampusHub Sales Statement',
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Unable to download statement. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey('seller-sales-statement-button'),
          onPressed: _busy ? null : _download,
          style: OutlinedButton.styleFrom(
            foregroundColor: navy,
            side: const BorderSide(color: navy),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: navy),
                )
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(_busy ? 'Preparing Statement…' : 'Download Statement'),
        ),
      ),
    );
  }
}
