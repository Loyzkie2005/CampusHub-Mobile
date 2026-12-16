import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/app_typography.dart';

const _navy = Color(0xFF1A1851);
const _ink = Color(0xFF17172A);
const _lightNavy = Color(0xFFEEF0F8);
const _border = Color(0xFFE2E8F0);
const _red = Color(0xFFB42318);

/// Confirm pop-up with a camera proof photo, used for "Order Received" (buyer,
/// photo optional) and "Complete Order" (seller, photo required).
/// Returns true when [onSubmit] finished without an error.
Future<bool> showOrderProofDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
  required bool photoRequired,
  required Future<void> Function(Uint8List? photo) onSubmit,
  bool showPhoto = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _OrderProofDialog(
      icon: icon,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      photoRequired: photoRequired,
      onSubmit: onSubmit,
      showPhoto: showPhoto,
    ),
  );
  return result == true;
}

class _OrderProofDialog extends StatefulWidget {
  const _OrderProofDialog({
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.photoRequired,
    required this.onSubmit,
    this.showPhoto = true,
  });

  final IconData icon;
  final String title, message, confirmLabel;
  final bool photoRequired, showPhoto;
  final Future<void> Function(Uint8List? photo) onSubmit;

  @override
  State<_OrderProofDialog> createState() => _OrderProofDialogState();
}

class _OrderProofDialogState extends State<_OrderProofDialog> {
  Uint8List? _photo;
  bool _busy = false;
  String? _error;

  TextStyle _text(double size, {Color color = _ink, FontWeight? weight}) =>
      TextStyle(
        fontFamily: AppTypography.family,
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.4,
      );

  Future<void> _takePhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 70,
        maxWidth: 1280,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() {
          _photo = bytes;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open the camera. Try again.');
      }
    }
  }

  Future<void> _submit() async {
    if (widget.photoRequired && _photo == null) {
      setState(() => _error = 'Take a proof photo first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_photo);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 28),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _lightNavy,
            ),
            child: Icon(widget.icon, size: 26, color: _navy),
          ),
          const SizedBox(height: 14),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: _text(17, color: _navy, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: _text(13),
          ),
          // Photo box (seller proof only): tap to take or retake the photo.
          if (widget.showPhoto) ...[
          const SizedBox(height: 16),
          Material(
            color: _lightNavy,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('order-proof-photo'),
              onTap: _busy ? null : _takePhoto,
              child: SizedBox(
                height: _photo == null ? 88 : 160,
                width: double.infinity,
                child: _photo == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.photo_camera_outlined,
                            color: _navy,
                            size: 24,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.photoRequired
                                ? 'Take Proof Photo *'
                                : 'Add Photo (Optional)',
                            style: _text(
                              13,
                              color: _navy,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(_photo!, fit: BoxFit.cover),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _navy,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Retake',
                                style: _text(
                                  12,
                                  color: Colors.white,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: _text(12.5, color: _red, weight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _navy,
                    side: const BorderSide(color: _border),
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('order-proof-confirm'),
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(widget.confirmLabel),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
