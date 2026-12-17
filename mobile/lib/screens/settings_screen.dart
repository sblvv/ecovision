import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../database/plant_database.dart';
import '../models/connection_settings.dart';
import '../navigation/main_shell.dart';
import '../services/connection_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/connection_indicator.dart';
import '../widgets/glass.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _conn = ConnectionService.instance;
  final _formKey = GlobalKey<FormState>();
  late final _cloud = TextEditingController(text: _conn.cloudUrl);
  late final _local = TextEditingController(text: _conn.localAddress);
  late BackendMode _mode = _conn.mode;
  ConnectionStatus? _testResult;
  bool _testing = false;
  bool _saving = false;

  bool get _dirty =>
      _mode != _conn.mode ||
      ConnectionService.normalizeCloud(_cloud.text) != _conn.cloudUrl ||
      _local.text.trim() != _conn.localAddress;

  @override
  void dispose() {
    _cloud.dispose();
    _local.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_mode == BackendMode.local && ConnectionService.validateLocal(_local.text) != null) {
      _formKey.currentState?.validate();
      return;
    }
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final result = _dirty
        ? await _conn.check(forMode: _mode, cloud: _cloud.text, local: _local.text, updateState: false)
        : await _conn.check();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = result;
    });
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    await _conn.save(mode: _mode, cloudUrl: _cloud.text, localAddress: _local.text);
    _cloud.text = _conn.cloudUrl;
    if (!mounted) return;
    setState(() {
      _saving = false;
      _testResult = null;
    });
    HapticFeedback.lightImpact();
    showToast(context, 'Настройки сохранены. Используется: ${_mode.title.toLowerCase()}');
    _conn.check();
  }

  Future<void> _clearCollection() async {
    final count = await PlantDatabase.instance.count();
    if (!mounted) return;
    if (count == 0) {
      showToast(context, 'Коллекция уже пуста', icon: Icons.info_outline_rounded);
      return;
    }
    final ok = await confirmDialog(context,
        title: 'Очистить коллекцию?',
        message: 'Все сохранённые растения и их фотографии будут удалены с телефона. Это действие нельзя отменить.',
        confirmLabel: 'Очистить',
        destructive: true);
    if (!ok) return;
    await PlantDatabase.instance.clear();
    if (mounted) showToast(context, 'Коллекция очищена');
  }

  void _about() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.milk,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusL)),
        title: const Row(children: [EcoLogo(size: 36), SizedBox(width: 12), Text('EcoVision')]),
        content: const Text(
          'EcoVision помогает узнать растение по фотографии. Распознавание выполняет нейросеть '
          'Pl@ntNet — международный научный проект по идентификации растений. Описания берутся '
          'из Википедии, если они доступны.\n\n'
          'Коллекция хранится только на вашем телефоне и доступна без интернета.\n\n'
          'Распознавание может быть неточным — обращайте внимание на показатель уверенности.',
          style: TextStyle(height: 1.45),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Понятно'))],
      ),
    );
  }

  void _privacy() {
    final url = AppConfig.instance.privacyPolicyUrl;
    if (url.isNotEmpty) {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.milk,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusL))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: const [
            Center(child: SizedBox(width: 40, height: 4, child: DecoratedBox(decoration: BoxDecoration(color: Color(0x6689958D), borderRadius: BorderRadius.all(Radius.circular(4)))))),
            SizedBox(height: 20),
            Text('Политика конфиденциальности', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.darkGreen)),
            SizedBox(height: 16),
            _PolicyItem('Фотографии', 'Фото отправляется на сервер EcoVision только для распознавания. Сервер передаёт его в сервис Pl@ntNet и не сохраняет у себя.'),
            _PolicyItem('Коллекция', 'Сохранённые растения и их фотографии хранятся только на вашем телефоне. Они не загружаются в облако.'),
            _PolicyItem('Учётная запись', 'Приложение не требует регистрации и не собирает персональные данные.'),
            _PolicyItem('Сторонние сервисы', 'Pl@ntNet обрабатывает изображения для распознавания по своей политике. Описания растений загружаются из Википедии.'),
            _PolicyItem('Удаление данных', 'Растения можно удалить по одному или очистить всю коллекцию в настройках. Удаление приложения также удаляет все данные.'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: ListView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(20, top + 18, 20, navBarSpace(context)),
        children: [
          Text('Настройки', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.darkGreen)),
          const SizedBox(height: 22),
          const SectionTitle('Подключение'),
          _connectionCard(),
          const SizedBox(height: 26),
          const SectionTitle('Приложение'),
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              _row(Icons.info_outline_rounded, 'Версия', trailing: const Text(AppConfig.appVersion, style: TextStyle(color: AppColors.grey))),
              _divider(),
              _row(Icons.eco_outlined, 'Об EcoVision', onTap: _about),
              _divider(),
              _row(Icons.privacy_tip_outlined, 'Политика конфиденциальности', onTap: _privacy),
              _divider(),
              _row(Icons.delete_sweep_outlined, 'Очистить коллекцию', color: AppColors.danger, onTap: _clearCollection),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _connectionCard() {
    return ListenableBuilder(
      listenable: _conn,
      builder: (context, _) => Glass(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _statusPanel(),
            const SizedBox(height: 18),
            _modeOption(BackendMode.cloud, Icons.cloud_outlined, 'Работает через интернет, ноутбук не нужен'),
            const SizedBox(height: 10),
            _modeOption(BackendMode.local, Icons.laptop_mac_rounded, 'Сервер на ноутбуке в той же Wi-Fi сети'),
            const SizedBox(height: 18),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState: _mode == BackendMode.cloud ? CrossFadeState.showFirst : CrossFadeState.showSecond,
              firstChild: _field(
                controller: _cloud,
                label: 'URL облачного сервера',
                hint: 'https://ecovision.onrender.com',
                help: 'Адрес сервиса на Render. Его можно изменить в любой момент без переустановки приложения.',
                validator: (v) => ConnectionService.validateCloud(v ?? ''),
              ),
              secondChild: _field(
                controller: _local,
                label: 'IP-адрес локального сервера',
                hint: '192.168.1.105:8000',
                help: 'Запустите на ноутбуке: uvicorn main:app --host 0.0.0.0 --port 8000. '
                    'Телефон и ноутбук должны быть в одной Wi-Fi сети или точке доступа.',
                validator: (v) => _mode == BackendMode.local ? ConnectionService.validateLocal(v ?? '') : null,
              ),
            ),
            if (_testResult != null) ...[
              const SizedBox(height: 12),
              _testBanner(_testResult!),
            ],
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: GlassButton(
                  label: _testing ? 'Проверяем…' : 'Проверить',
                  icon: Icons.network_check_rounded,
                  onTap: _testing ? null : _test,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(label: 'Сохранить', icon: Icons.check_rounded, height: 56, loading: _saving, onTap: _save),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _statusPanel() {
    final s = _conn.status;
    final checked = _conn.lastChecked;
    String sub = _conn.activeBaseUrl.isEmpty ? 'Адрес не указан' : _conn.activeBaseUrl;
    if (checked != null) {
      final t = TimeOfDay.fromDateTime(checked);
      sub += ' · проверено в ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor(s).o(0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusS),
        border: Border.all(color: statusColor(s).o(0.25)),
      ),
      child: Row(children: [
        StatusDot(status: s, size: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Сейчас: ${_conn.mode.title.toLowerCase()} — ${s.label.toLowerCase()}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.grey, fontSize: 12)),
            if (s == ConnectionStatus.online && _conn.plantnetConfigured == false)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('На сервере не задан ключ PLANTNET_API_KEY',
                    style: TextStyle(color: AppColors.danger, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _modeOption(BackendMode mode, IconData icon, String description) {
    final selected = _mode == mode;
    return Semantics(
      selected: selected,
      button: true,
      label: mode.title,
      child: Pressable(
        scale: 0.98,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _mode = mode;
            _testResult = null;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.mint : Colors.white.o(0.5),
            borderRadius: BorderRadius.circular(AppTheme.radiusS),
            border: Border.all(color: selected ? AppColors.green : Colors.white, width: selected ? 1.6 : 1),
          ),
          child: Row(children: [
            Icon(icon, color: selected ? AppColors.darkGreen : AppColors.grey),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${mode.title} · ${mode.subtitle.toLowerCase()}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: selected ? AppColors.darkGreen : AppColors.text)),
                const SizedBox(height: 2),
                Text(description, style: const TextStyle(color: AppColors.grey, fontSize: 12.5)),
              ]),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  key: ValueKey(selected), color: selected ? AppColors.green : AppColors.grey),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String help,
    required FormFieldValidator<String> validator,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      const SizedBox(height: 8),
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(hintText: hint),
        validator: validator,
        onChanged: (_) => setState(() => _testResult = null),
      ),
      const SizedBox(height: 8),
      Text(help, style: const TextStyle(color: AppColors.grey, fontSize: 12, height: 1.4)),
    ]);
  }

  Widget _testBanner(ConnectionStatus s) {
    final ok = s == ConnectionStatus.online;
    final text = switch (s) {
      ConnectionStatus.online => 'Соединение установлено. Сервер работает.',
      ConnectionStatus.notConfigured => 'Сначала укажите адрес сервера.',
      _ => _mode == BackendMode.cloud
          ? 'Сервер не отвечает. Проверьте адрес и интернет. На бесплатном тарифе Render сервер может просыпаться до минуты — попробуйте ещё раз.'
          : 'Ноутбук не отвечает. Проверьте IP-адрес, что сервер запущен и устройства в одной сети.',
    };
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: ok ? AppColors.green : AppColors.danger, size: 20),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(color: ok ? AppColors.darkGreen : AppColors.danger, fontSize: 13, height: 1.4))),
    ]);
  }

  Widget _row(IconData icon, String title, {Widget? trailing, VoidCallback? onTap, Color color = AppColors.text}) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusS)),
      leading: Icon(icon, color: color == AppColors.text ? AppColors.green : color),
      title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_right_rounded, color: AppColors.grey) : null),
    );
  }

  Widget _divider() => Divider(height: 1, indent: 56, endIndent: 16, color: AppColors.grey.o(0.15));
}

class _PolicyItem extends StatelessWidget {
  const _PolicyItem(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(color: AppColors.grey, height: 1.45)),
        ]),
      );
}
