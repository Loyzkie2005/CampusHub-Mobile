import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/api_config.dart';
import '../../session/session_service.dart';
import '../../widgets/facilities/booking_widgets.dart';

/// Shows the official Booking Slip PDF (same template and signatures as the
/// admin web slip) from `GET /api/mobile/bookings/<id>/slip/`.
class BookingSlipPdfScreen extends StatefulWidget {
  const BookingSlipPdfScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<BookingSlipPdfScreen> createState() => _BookingSlipPdfScreenState();
}

class _BookingSlipPdfScreenState extends State<BookingSlipPdfScreen> {
  PdfControllerPinch? _controller;
  Uint8List? _bytes;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await SessionService.loadChatToken();
      if (token == null || token.isEmpty) {
        throw Exception('Please log in again to view the booking slip.');
      }
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.effectiveBaseUrl}/api/mobile/bookings/${Uri.encodeComponent(widget.bookingId)}/slip/',
            ),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/pdf',
            },
          )
          .timeout(const Duration(seconds: 30));
      final isPdf =
          (response.headers['content-type'] ?? '').contains('pdf') ||
          (response.bodyBytes.length > 4 &&
              String.fromCharCodes(response.bodyBytes.take(4)) == '%PDF');
      if (response.statusCode != 200 || !isPdf) {
        throw Exception(
          response.statusCode == 409
              ? 'The booking slip is available after approval.'
              : 'Unable to load the booking slip. Please retry.',
        );
      }
      final bytes = response.bodyBytes;
      final controller = PdfControllerPinch(
        document: PdfDocument.openData(bytes),
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      _controller?.dispose();
      setState(() {
        _bytes = bytes;
        _controller = controller;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _share() async {
    final bytes = _bytes;
    if (bytes == null) return;
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/${widget.bookingId}-slip.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path)], text: 'Booking Slip');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEEF0F8),
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: bookingNavy,
      title: const Text('Booking Slip'),
      actions: [
        if (_bytes != null)
          IconButton(
            key: const ValueKey('booking-slip-share'),
            tooltip: 'Save or Share PDF',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _share,
          ),
      ],
    ),
    body: _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: bookingNavy, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
          )
        : _loading || _controller == null
        ? const Center(child: CircularProgressIndicator())
        : PdfViewPinch(
            key: const ValueKey('booking-slip-pdf'),
            controller: _controller!,
            padding: 12,
          ),
  );
}
