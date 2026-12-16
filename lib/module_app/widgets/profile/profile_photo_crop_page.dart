import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../services/profile_photo_service.dart';
import 'profile_widgets.dart';

class ProfilePhotoCropPage extends StatefulWidget {
  const ProfilePhotoCropPage({
    super.key,
    required this.bytes,
    required this.kind,
  });

  final Uint8List bytes;
  final ProfilePhotoKind kind;

  @override
  State<ProfilePhotoCropPage> createState() => _ProfilePhotoCropPageState();
}

class _ProfilePhotoCropPageState extends State<ProfilePhotoCropPage> {
  ui.Image? _image;
  bool _saving = false;
  String? _error;
  int _turns = 0;
  double _zoom = 1;
  double _gestureZoom = 1;
  Offset _position = Offset.zero;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(widget.bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (descriptor.width * descriptor.height > 20000000) {
            throw const FormatException('Photo exceeds 20 megapixels.');
          }
          final codec = await descriptor.instantiateCodec();
          try {
            if (codec.frameCount != 1) {
              throw const FormatException('Animated photos are not supported.');
            }
            final frame = await codec.getNextFrame();
            if (mounted) {
              setState(() => _image = frame.image);
            } else {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to open this photo. Choose another.');
      }
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  _PhotoFrame _frame(ui.Image image) =>
      _PhotoFrame(image, _turns, _zoom, _position);

  Future<void> _apply(ui.Image source) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final recorder = ui.PictureRecorder();
    final kind = widget.kind;
    final size = Size(kind.width.toDouble(), kind.height.toDouble());
    _frame(source).paint(Canvas(recorder), size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(kind.width, kind.height);
      try {
        final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
        if (encoded == null) throw StateError('Image encoding failed.');
        if (mounted) {
          Navigator.pop(
            context,
            encoded.buffer.asUint8List(
              encoded.offsetInBytes,
              encoded.lengthInBytes,
            ),
          );
        }
      } finally {
        image.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Unable to save this crop. Try again.';
        });
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final isAvatar = widget.kind == ProfilePhotoKind.avatar;
    return ProfileTheme(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isAvatar ? 'Adjust profile picture' : 'Adjust cover photo',
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: image == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final aspect = widget.kind.aspectRatio;
                    final width = math
                        .min(
                          constraints.maxWidth - 40,
                          constraints.maxHeight * .64 * aspect,
                        )
                        .clamp(1.0, 420.0);
                    final size = Size(width, width / aspect);
                    final frame = _frame(image);
                    return Column(
                      children: [
                        const SizedBox(height: 12),
                        Center(
                          child: SizedBox.fromSize(
                            size: size,
                            child: Semantics(
                              label: isAvatar
                                  ? 'Circular profile picture preview'
                                  : 'Wide cover photo preview',
                              image: true,
                              child: GestureDetector(
                                onScaleStart: _saving
                                    ? null
                                    : (_) {
                                        _gestureZoom = _zoom;
                                        _position = frame.clampPosition(size);
                                      },
                                onScaleUpdate: _saving
                                    ? null
                                    : (details) {
                                        setState(() {
                                          _zoom = (_gestureZoom * details.scale)
                                              .clamp(1.0, 3.0);
                                          _position += Offset(
                                            details.focalPointDelta.dx /
                                                size.width,
                                            details.focalPointDelta.dy /
                                                size.height,
                                          );
                                          _position = _frame(
                                            image,
                                          ).clampPosition(size);
                                        });
                                      },
                                child: ClipRect(
                                  child: CustomPaint(
                                    key: const ValueKey(
                                      'profile-photo-crop-preview',
                                    ),
                                    size: size,
                                    painter: _PhotoPreviewPainter(
                                      frame,
                                      circular: isAvatar,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            heightFactor: 1,
                            child: SizedBox(
                              width: width < 240 ? 240 : width,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  0,
                                  12,
                                  0,
                                  12,
                                ),
                                children: [
                                  const Text(
                                    'Drag to position the photo. Pinch or use the slider to zoom.',
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Zoom',
                                    style: ProfileStyle.text(14, weight: 600),
                                  ),
                                  Slider(
                                    value: _zoom,
                                    min: 1,
                                    max: 3,
                                    semanticFormatterCallback: (value) =>
                                        'Zoom ${(value * 100).round()} percent',
                                    onChanged: _saving
                                        ? null
                                        : (value) {
                                            setState(() {
                                              _zoom = value;
                                              _position = _frame(
                                                image,
                                              ).clampPosition(size);
                                            });
                                          },
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: _saving
                                            ? null
                                            : () {
                                                setState(() {
                                                  _turns = (_turns + 1) % 4;
                                                  _position = Offset.zero;
                                                });
                                              },
                                        icon: const Icon(Icons.rotate_right),
                                        label: const Text('Rotate'),
                                      ),
                                      TextButton(
                                        onPressed: _saving
                                            ? null
                                            : () {
                                                setState(() {
                                                  _turns = 0;
                                                  _zoom = 1;
                                                  _position = Offset.zero;
                                                });
                                              },
                                        child: const Text('Reset'),
                                      ),
                                    ],
                                  ),
                                  if (_error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(_error!),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: _saving || image == null
                      ? null
                      : () => _apply(image),
                  child: Text(_saving ? 'Preparing photo…' : 'Apply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoFrame {
  const _PhotoFrame(this.image, this.turns, this.zoom, this.position);

  final ui.Image image;
  final int turns;
  final double zoom;
  final Offset position;

  Size get _rotatedSize => turns.isEven
      ? Size(image.width.toDouble(), image.height.toDouble())
      : Size(image.height.toDouble(), image.width.toDouble());

  double _scale(Size size) {
    final rotated = _rotatedSize;
    return math.max(size.width / rotated.width, size.height / rotated.height) *
        zoom;
  }

  Offset clampPosition(Size size) {
    final scale = _scale(size);
    final rotated = _rotatedSize;
    final x = math.max(0.0, (rotated.width * scale / size.width - 1) / 2);
    final y = math.max(0.0, (rotated.height * scale / size.height - 1) / 2);
    return Offset(position.dx.clamp(-x, x), position.dy.clamp(-y, y));
  }

  void paint(Canvas canvas, Size size) {
    final offset = clampPosition(size);
    final scale = _scale(size);
    final center = Offset(
      (0.5 + offset.dx) * size.width,
      (0.5 + offset.dy) * size.height,
    );
    canvas.drawColor(Colors.white, BlendMode.src);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(turns * math.pi / 2);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: image.width * scale,
        height: image.height * scale,
      ),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }
}

class _PhotoPreviewPainter extends CustomPainter {
  const _PhotoPreviewPainter(this.frame, {required this.circular});

  final _PhotoFrame frame;
  final bool circular;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    frame.paint(canvas, size);
    if (circular) {
      final mask = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Offset.zero & size);
      canvas.drawPath(mask, Paint()..color = const Color(0x99000000));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoPreviewPainter oldDelegate) =>
      frame.image != oldDelegate.frame.image ||
      frame.turns != oldDelegate.frame.turns ||
      frame.zoom != oldDelegate.frame.zoom ||
      frame.position != oldDelegate.frame.position ||
      circular != oldDelegate.circular;
}
