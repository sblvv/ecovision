import 'package:flutter/material.dart';

import '../models/connection_settings.dart';
import '../services/connection_service.dart';
import '../theme/app_colors.dart';

Color statusColor(ConnectionStatus s) => switch (s) {
      ConnectionStatus.online => AppColors.green,
      ConnectionStatus.checking || ConnectionStatus.waking => AppColors.warning,
      ConnectionStatus.offline => AppColors.danger,
      ConnectionStatus.notConfigured => AppColors.danger,
      ConnectionStatus.unknown => AppColors.grey,
    };

class StatusDot extends StatefulWidget {
  const StatusDot({super.key, required this.status, this.size = 9});

  final ConnectionStatus status;
  final double size;

  @override
  State<StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<StatusDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  bool get _pulsing => widget.status == ConnectionStatus.checking || widget.status == ConnectionStatus.waking;

  @override
  void initState() {
    super.initState();
    if (_pulsing) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pulsing && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!_pulsing && _c.isAnimating) {
      _c
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = statusColor(widget.status);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _pulsing ? _c.value : 1.0;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: color.o(0.55 + 0.45 * t),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: color.o(0.45 * t), blurRadius: 8, spreadRadius: 1)],
          ),
        );
      },
    );
  }
}

/// Компактный индикатор: режим + статус. Нажатие ведёт в настройки.
class ConnectionChip extends StatelessWidget {
  const ConnectionChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final conn = ConnectionService.instance;
    return ListenableBuilder(
      listenable: conn,
      builder: (context, _) {
        final label = conn.mode == BackendMode.cloud ? 'Облако' : 'Локально';
        return Semantics(
          button: true,
          label: 'Подключение: $label, ${conn.status.label}',
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.o(0.7),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white),
                boxShadow: [BoxShadow(color: AppColors.darkGreen.o(0.06), blurRadius: 14, offset: const Offset(0, 4))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusDot(status: conn.status),
                  const SizedBox(width: 8),
                  Icon(conn.mode == BackendMode.cloud ? Icons.cloud_outlined : Icons.laptop_mac_rounded,
                      size: 16, color: AppColors.darkGreen),
                  const SizedBox(width: 5),
                  Text(label,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.darkGreen)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
