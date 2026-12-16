import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';

const _navy = Color(0xFF1A1851);
const _ink = Color(0xFF17172A);
const _gold = Color(0xFFFCB315);
const _border = Color(0xFFE2E8F0);
const _red = Color(0xFFB42318);

/// Buyer rates a received order: 5 tappable stars + optional comment.
/// Returns true when [onSubmit] finished without an error.
Future<bool> showOrderRateDialog(
  BuildContext context, {
  required String productName,
  required Future<void> Function(int stars, String comment) onSubmit,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _OrderRateDialog(productName: productName, onSubmit: onSubmit),
  );
  return result == true;
}

class _OrderRateDialog extends StatefulWidget {
  const _OrderRateDialog({required this.productName, required this.onSubmit});

  final String productName;
  final Future<void> Function(int stars, String comment) onSubmit;

  @override
  State<_OrderRateDialog> createState() => _OrderRateDialogState();
}

class _OrderRateDialogState extends State<_OrderRateDialog> {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _busy = false;
  String? _error;

  static const _labels = ['', 'Poor', 'Fair', 'Good', 'Very Good', 'Excellent'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  TextStyle _text(double size, {Color color = _ink, FontWeight? weight}) =>
      TextStyle(
        fontFamily: AppTypography.family,
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.4,
      );

  Future<void> _submit() async {
    if (_stars == 0) {
      setState(() => _error = 'Tap the stars to rate.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_stars, _comment.text.trim());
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
          Text(
            'Rate Your Order',
            textAlign: TextAlign.center,
            style: _text(17, color: _navy, weight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'How was your ${widget.productName}?',
            textAlign: TextAlign.center,
            style: _text(13),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: ValueKey('rate-star-$i'),
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _stars = i;
                          _error = null;
                        }),
                  icon: Icon(
                    i <= _stars ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 36,
                    color: i <= _stars ? _gold : _border,
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 20,
            child: Text(
              _labels[_stars],
              style: _text(13, color: _navy, weight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _comment,
            enabled: !_busy,
            maxLines: 3,
            maxLength: 500,
            style: _text(13.5, color: _navy),
            decoration: InputDecoration(
              hintText: 'Add a comment (optional)',
              hintStyle: _text(13, color: const Color(0xFF66687A)),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _navy, width: 1.6),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: _text(12.5, color: _red, weight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 14),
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
                  child: const Text('Later'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('rate-submit'),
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
                      : const Text('Submit'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
