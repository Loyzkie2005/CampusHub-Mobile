import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Six visible OTP cards with one canonical value; pasted codes are distributed.
class SixDigitCodeInput extends StatefulWidget {
  const SixDigitCodeInput({
    super.key,
    required this.onChanged,
    this.enabled = true,
    this.invalid = false,
  });
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool invalid;

  @override
  State<SixDigitCodeInput> createState() => _SixDigitCodeInputState();
}

class _SixDigitCodeInputState extends State<SixDigitCodeInput> {
  static const _navy = Color(0xFF1A1851);
  static const _gold = Color(0xFFFCB315);
  static const _border = Color(0xFFE2E8F0);
  static const _filledSurface = Color(0xFFF7F8FC);

  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focus = List.generate(6, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    for (final node in _focus) {
      node.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focus) {
      node
        ..removeListener(_onFocusChange)
        ..dispose();
    }
    super.dispose();
  }

  void _changed(int index, String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      final start = digits.length == 6 ? 0 : index;
      for (var i = 0; i < digits.length && start + i < 6; i++) {
        _controllers[start + i].text = digits[i];
      }
      _focus[(start + digits.length).clamp(0, 5)].requestFocus();
    } else {
      _controllers[index].text = digits;
      if (digits.isNotEmpty && index < 5) _focus[index + 1].requestFocus();
      if (digits.isEmpty && index > 0) _focus[index - 1].requestFocus();
    }
    setState(() {});
    widget.onChanged(_controllers.map((c) => c.text).join());
  }

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(6, (index) {
      final isFocused = _focus[index].hasFocus;
      final isFilled = _controllers[index].text.isNotEmpty;
      final borderColor = widget.invalid
          ? const Color(0xFFB42318)
          : isFocused
          ? _gold
          : isFilled
          ? _navy
          : _border;
      final borderWidth = widget.invalid
          ? 1.8
          : isFocused
          ? 2.0
          : isFilled
          ? 1.4
          : 1.0;

      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(right: index < 5 ? 8 : 0),
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.backspace &&
                  _controllers[index].text.isEmpty &&
                  index > 0) {
                _focus[index - 1].requestFocus();
                _controllers[index - 1].clear();
                setState(() {});
                widget.onChanged(_controllers.map((c) => c.text).join());
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Semantics(
              label: 'Verification code digit ${index + 1} of 6',
              child: AnimatedContainer(
                key: ValueKey('otp-card-$index'),
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: isFocused
                      ? Colors.white
                      : isFilled
                      ? _filledSurface
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor, width: borderWidth),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: isFocused ? 0.10 : 0.05),
                      blurRadius: isFocused ? 8 : 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focus[index],
                  autofocus: index == 0,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 2,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                  onChanged: (value) => _changed(index, value),
                ),
              ),
            ),
          ),
        ),
      );
    }),
  );
}
