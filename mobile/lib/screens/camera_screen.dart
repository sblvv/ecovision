import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../navigation/app_navigator.dart';
import '../theme/app_colors.dart';
import '../widgets/glass.dart';

/// Полноэкранная камера с фокусной рамкой, вспышкой и переходом в галерею.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  FlashMode _flash = FlashMode.off;
  bool _hasFlash = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      if (state == AppLifecycleState.resumed && _error != null) _init();
      return;
    }
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _controller = null;
      c.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      _init();
    }
  }

  Future<void> _init() async {
    setState(() => _error = null);
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() => _error = 'На устройстве не найдена камера.');
        return;
      }
      final back = _cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => _cameras.first);
      final controller = CameraController(back, ResolutionPreset.high,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await controller.initialize();
      bool hasFlash = true;
      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {
        hasFlash = false;
      }
      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {}
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _hasFlash = hasFlash && back.lensDirection == CameraLensDirection.back;
        _flash = FlashMode.off;
      });
    } on CameraException catch (e) {
      setState(() => _error = e.code == 'CameraAccessDenied' || e.code == 'CameraAccessDeniedWithoutPrompt'
          ? 'Нет доступа к камере. Разрешите его в настройках телефона или выберите фото из галереи.'
          : 'Не удалось запустить камеру. Попробуйте ещё раз или выберите фото из галереи.');
    } catch (_) {
      setState(() => _error = 'Не удалось запустить камеру.');
    }
  }

  Future<void> _toggleFlash() async {
    final c = _controller;
    if (c == null) return;
    final next = switch (_flash) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      _ => FlashMode.off,
    };
    try {
      await c.setFlashMode(next);
      HapticFeedback.selectionClick();
      setState(() => _flash = next);
    } catch (_) {
      setState(() => _hasFlash = false);
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy || c.value.isTakingPicture) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final file = await c.takePicture();
      if (!mounted) return;
      await AppNavigator.openPreview(context, file.path, replace: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сделать снимок. Попробуйте ещё раз.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gallery() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (file == null || !mounted) return;
      await AppNavigator.openPreview(context, file.path, replace: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось открыть галерею.')));
      }
    }
  }

  IconData get _flashIcon => switch (_flash) {
        FlashMode.auto => Icons.flash_auto_rounded,
        FlashMode.always => Icons.flash_on_rounded,
        _ => Icons.flash_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final c = _controller;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (c != null && c.value.isInitialized)
              _FullPreview(controller: c)
            else if (_error != null)
              _CameraError(message: _error!, onRetry: _init, onGallery: _gallery)
            else
              const Center(child: CircularProgressIndicator(color: AppColors.softGreen)),
            if (c != null && c.value.isInitialized) const IgnorePointer(child: _FocusFrame()),
            Positioned(
              top: pad.top + 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  GlassIconButton(
                      icon: Icons.close_rounded, dark: true, tooltip: 'Закрыть', onTap: () => Navigator.pop(context)),
                  const Spacer(),
                  if (_hasFlash)
                    GlassIconButton(icon: _flashIcon, dark: true, tooltip: 'Вспышка', onTap: _toggleFlash),
                ],
              ),
            ),
            if (c != null && c.value.isInitialized)
              Positioned(
                left: 0,
                right: 0,
                top: pad.top + 76,
                child: const Center(
                  child: Text('Поместите растение в рамку',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, shadows: [
                        Shadow(color: Colors.black54, blurRadius: 8),
                      ])),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + 28,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  GlassIconButton(
                      icon: Icons.photo_library_rounded, dark: true, size: 54, tooltip: 'Галерея', onTap: _gallery),
                  _ShutterButton(busy: _busy, onTap: c == null ? null : _capture),
                  const SizedBox(width: 54),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullPreview extends StatelessWidget {
  const _FullPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // previewSize приходит в альбомной ориентации; телефон в портретной.
    final ps = controller.value.previewSize;
    final previewRatio = ps == null ? controller.value.aspectRatio : ps.height / ps.width;
    final screenRatio = size.width / size.height;
    final scale = previewRatio < screenRatio ? screenRatio / previewRatio : previewRatio / screenRatio;
    return ClipRect(
      child: Transform.scale(
        scale: scale,
        child: Center(child: AspectRatio(aspectRatio: previewRatio, child: CameraPreview(controller))),
      ),
    );
  }
}

class _FocusFrame extends StatelessWidget {
  const _FocusFrame();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final side = c.maxWidth * 0.72;
      return CustomPaint(size: Size(c.maxWidth, c.maxHeight), painter: _FramePainter(side));
    });
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.side);

  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(center: size.center(const Offset(0, -20)), width: side, height: side);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(32));
    final dim = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(dim, Paint()..color = Colors.black.o(0.35));

    final p = Paint()
      ..color = AppColors.softGreen
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 34.0, r = 32.0;
    final corners = [
      (rect.topLeft, 1.0, 1.0),
      (rect.topRight, -1.0, 1.0),
      (rect.bottomLeft, 1.0, -1.0),
      (rect.bottomRight, -1.0, -1.0),
    ];
    for (final (o, dx, dy) in corners) {
      final path = Path()
        ..moveTo(o.dx, o.dy + dy * (r + l - r))
        ..lineTo(o.dx, o.dy + dy * r)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * r, o.dy)
        ..lineTo(o.dx + dx * l, o.dy);
      canvas.drawPath(path, p);
    }
    canvas.drawRRect(rrect, Paint()
      ..color = Colors.white.o(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.side != side;
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Сделать снимок',
      child: Pressable(
        onTap: busy ? null : onTap,
        scale: 0.9,
        child: Container(
          width: 82,
          height: 82,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: Container(
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.scanGradient),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Icon(Icons.eco_rounded, color: Colors.white, size: 30),
          ),
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.message, required this.onRetry, required this.onGallery});

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, color: AppColors.softGreen, size: 56),
            const SizedBox(height: 18),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.4)),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(onPressed: onRetry, child: const Text('Повторить', style: TextStyle(color: AppColors.softGreen))),
                const SizedBox(width: 12),
                FilledButton(onPressed: onGallery, child: const Text('Открыть галерею')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
