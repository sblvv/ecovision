import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/connection_settings.dart';
import '../navigation/app_navigator.dart';
import '../services/api_service.dart';
import '../services/connection_service.dart';
import '../services/image_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/glass.dart';
import '../widgets/leaf_loader.dart';

/// Отправка фото на сервер и ожидание результата.
/// Фото хранится в памяти экрана — при ошибке оно не теряется и запрос можно повторить.
class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({super.key, required this.imagePath});

  final String imagePath;

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  Uint8List? _prepared;
  ApiException? _error;
  bool _slow = false;
  Timer? _slowTimer;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    final attempt = ++_attempt;
    setState(() {
      _error = null;
      _slow = false;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && attempt == _attempt) setState(() => _slow = true);
    });
    try {
      _prepared ??= await ImageService.instance.prepareForUpload(widget.imagePath);
      final result = await ApiService.instance.identify(_prepared!);
      if (!mounted || attempt != _attempt) return;
      final savedPath = await ImageService.instance.savePlantPhoto(_prepared!);
      if (!mounted) return;
      await AppNavigator.showResult(context, result: result, imagePath: savedPath);
    } on ApiException catch (e) {
      if (mounted && attempt == _attempt) setState(() => _error = e);
    } catch (_) {
      if (mounted && attempt == _attempt) {
        setState(() => _error = ApiException(ApiErrorKind.server, 'Не удалось обработать фотографию. Попробуйте ещё раз.'));
      }
    } finally {
      _slowTimer?.cancel();
    }
  }

  Future<void> _switchAndRetry(BackendMode mode) async {
    final conn = ConnectionService.instance;
    if (mode == BackendMode.local && ConnectionService.validateLocal(conn.localAddress) != null) {
      final address = await _askLocalAddress();
      if (address == null) return;
      await conn.save(mode: mode, cloudUrl: conn.cloudUrl, localAddress: address);
    } else {
      await conn.switchMode(mode);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Используется: ${mode.title.toLowerCase()}')));
    _run();
  }

  Future<String?> _askLocalAddress() {
    final controller = TextEditingController(text: ConnectionService.instance.localAddress);
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.milk,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusL)),
        title: const Text('Локальный сервер', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Введите IP-адрес ноутбука, на котором запущен сервер EcoVision.',
                style: TextStyle(color: AppColors.grey, height: 1.4)),
            const SizedBox(height: 14),
            TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: '192.168.1.105:8000'),
              validator: (v) => ConnectionService.validateLocal(v ?? ''),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          TextButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(context, controller.text.trim());
            },
            child: const Text('Подключиться', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: AppColors.milk,
      body: AmbientBackground(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, pad.top + 70, 24, pad.bottom + 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: _error == null ? _loading(context) : _errorView(context, _error!),
                ),
              ),
            ),
            Positioned(
              top: pad.top + 12,
              left: 16,
              child: GlassIconButton(icon: Icons.close_rounded, tooltip: 'Отмена', onTap: () => Navigator.pop(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumb() => ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        child: Image.file(File(widget.imagePath), width: 76, height: 76, fit: BoxFit.cover, cacheWidth: 240,
            errorBuilder: (_, __, ___) => const SizedBox(width: 76, height: 76)),
      );

  Widget _loading(BuildContext context) {
    final conn = ConnectionService.instance;
    return Column(
      key: const ValueKey('loading'),
      children: [
        const Spacer(),
        const LeafLoader(),
        const SizedBox(height: 34),
        Text('Изучаем растение...',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.darkGreen)),
        const SizedBox(height: 10),
        const Text('Искусственный интеллект анализирует фотографию',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.grey, fontSize: 15)),
        const SizedBox(height: 18),
        AnimatedOpacity(
          opacity: _slow ? 1 : 0,
          duration: const Duration(milliseconds: 500),
          child: Text(
            conn.mode == BackendMode.cloud
                ? 'Сервер может просыпаться после простоя — первый запрос иногда занимает до минуты.'
                : 'Ещё немного…',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.green, fontSize: 13.5, height: 1.4),
          ),
        ),
        const Spacer(),
        Glass(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            _thumb(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Фото отправлено', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text('Сервер: ${conn.mode.title.toLowerCase()}',
                    style: const TextStyle(color: AppColors.grey, fontSize: 13)),
              ]),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _errorView(BuildContext context, ApiException e) {
    final conn = ConnectionService.instance;
    final isCloud = conn.mode == BackendMode.cloud;
    final connection = e.isConnectionProblem;
    final (icon, title) = switch (e.kind) {
      ApiErrorKind.notRecognized => (Icons.search_off_rounded, 'Растение не распознано'),
      ApiErrorKind.quota => (Icons.hourglass_empty_rounded, 'Лимит запросов'),
      ApiErrorKind.badRequest => (Icons.image_not_supported_outlined, 'Проблема с фотографией'),
      ApiErrorKind.notConfigured => (Icons.settings_ethernet_rounded, 'Сервер не настроен'),
      ApiErrorKind.server => (Icons.error_outline_rounded, 'Ошибка сервера'),
      _ => (isCloud ? Icons.cloud_off_rounded : Icons.wifi_off_rounded,
          isCloud ? 'Облачный сервер недоступен' : 'Локальный сервер недоступен'),
    };
    return Column(
      key: ValueKey('error-${e.kind}-$_attempt'),
      children: [
        const Spacer(),
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.o(0.8),
            border: Border.all(color: Colors.white),
            boxShadow: [BoxShadow(color: AppColors.darkGreen.o(0.08), blurRadius: 30, offset: const Offset(0, 12))],
          ),
          child: Icon(icon, size: 52, color: connection ? AppColors.warning : AppColors.green),
        ),
        const SizedBox(height: 26),
        Text(title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.darkGreen)),
        const SizedBox(height: 10),
        Text(e.message,
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey, fontSize: 15, height: 1.45)),
        const SizedBox(height: 12),
        const Text('Фотография сохранена — её не нужно снимать заново.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.green, fontSize: 13.5)),
        const Spacer(),
        _thumb(),
        const SizedBox(height: 20),
        PrimaryButton(label: 'Повторить', icon: Icons.refresh_rounded, onTap: _run),
        if (connection) ...[
          const SizedBox(height: 12),
          GlassButton(
            label: isCloud ? 'Переключиться на локальный сервер' : 'Вернуться к облачному серверу',
            icon: isCloud ? Icons.laptop_mac_rounded : Icons.cloud_outlined,
            onTap: () => _switchAndRetry(isCloud ? BackendMode.local : BackendMode.cloud),
          ),
        ],
        if (e.kind == ApiErrorKind.notRecognized || e.kind == ApiErrorKind.badRequest) ...[
          const SizedBox(height: 12),
          GlassButton(
            label: 'Сделать другое фото',
            icon: Icons.photo_camera_outlined,
            onTap: () {
              Navigator.pop(context);
              AppNavigator.openCamera(AppNavigator.navigatorKey.currentContext!);
            },
          ),
        ],
      ],
    );
  }
}
