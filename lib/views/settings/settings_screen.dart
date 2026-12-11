// Chức năng: Màn hình Cài đặt (bật/tắt âm thanh & rung, nút Test chuông 5 giây, đồng bộ thủ công, đổi URL PocketBase và Đăng xuất)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/sync/app_sync_service.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/log_provider.dart';
import '../../providers/medicine_provider.dart';
import '../../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isSyncing = false;
  bool _isTestingRing = false;

  // Test chuông 5 giây theo đúng Checklist Mục 7.4
  Future<void> _handleTestFiveSeconds() async {
    final settings = context.read<SettingsProvider>();
    setState(() => _isTestingRing = true);
    try {
      await LocalNotificationService.instance.scheduleTestInFiveSeconds(
        soundEnabled: settings.soundEnabled,
        vibrateEnabled: settings.vibrateEnabled,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã hẹn chuông test! Thông báo sẽ reo sau 5 giây (bấm vào thông báo sẽ mở Lịch uống).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusMissed,
          content: Text('Không thể đặt chuông test: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isTestingRing = false);
    }
  }

  // Đồng bộ thủ công toàn bộ dữ liệu và báo thức
  Future<void> _handleManualSync() async {
    setState(() => _isSyncing = true);
    try {
      await context.read<AppSyncService>().sync('manual_settings');
      if (!mounted) return;
      await Future.wait([
        context.read<MedicineProvider>().loadMedicines(),
        context.read<LogProvider>().loadTodayLogs(),
        context.read<AppointmentProvider>().loadAppointments(),
        context.read<SettingsProvider>().loadSettings(),
      ]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã đồng bộ nhật ký và cập nhật toàn bộ báo thức.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusMissed,
          content: Text('Đồng bộ thất bại: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  // Đổi địa chỉ máy chủ PocketBase (Emulator 10.0.2.2 <-> LAN IP máy thật)
  Future<void> _showServerDialog() async {
    final auth = context.read<AuthProvider>();

    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _ServerUrlDialog(initialUrl: auth.serverUrl),
    );

    if (saved != null && saved.isNotEmpty && mounted) {
      await auth.updateServerUrl(saved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã đổi địa chỉ máy chủ thành: $saved')),
        );
      }
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất khỏi MediCare?'),
        content: const Text(
          'Phiên đăng nhập và các báo thức nhắc uống thuốc của tài khoản này trên máy sẽ được tạm dừng cho đến khi bạn đăng nhập lại.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusMissed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.currentUser;

    // Chỉ tài khoản mẫu (demo@medicare.vn) mới hiện công cụ Test chuông & chỉnh Server
    final isDemoAccount =
        user?.email.trim().toLowerCase() == AppConstants.demoEmail.toLowerCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // --- 1. Tài khoản đang đăng nhập ---
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primaryLight,
                child: Text(
                  (user?.displayName.isNotEmpty == true)
                      ? user!.displayName[0].toUpperCase()
                      : 'U',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              title: Text(
                user?.displayName ?? 'Người dùng',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(user?.email ?? ''),
            ),
          ),
          const SizedBox(height: 16),

          // --- 2. Cài đặt thông báo của người dùng ---
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Thông báo & Báo thức',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.volume_up_outlined,
                    color: AppColors.primaryDark,
                  ),
                  title: const Text('Âm thanh nhắc nhở'),
                  subtitle: const Text('Phát chuông khi đến giờ uống thuốc'),
                  value: settings.soundEnabled,
                  onChanged: (v) => settings.setSoundEnabled(v),
                ),
                const Divider(height: 1, color: AppColors.border),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.vibration_rounded,
                    color: AppColors.primaryDark,
                  ),
                  title: const Text('Rung nhắc nhở'),
                  subtitle: const Text('Rung điện thoại khi có thông báo'),
                  value: settings.vibrateEnabled,
                  onChanged: (v) => settings.setVibrateEnabled(v),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const Icon(
                    Icons.public_outlined,
                    color: AppColors.primaryDark,
                  ),
                  title: const Text('Múi giờ thiết bị'),
                  subtitle: Text(LocalNotificationService.instance.timezoneName),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isSyncing ? null : _handleManualSync,
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            label: const Text('Đồng bộ nhật ký & báo thức ngay'),
          ),

          // --- 3. Công cụ chỉ dành riêng cho tài khoản mẫu (Demo) ---
          if (isDemoAccount) ...[
            const SizedBox(height: 22),
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Công cụ thử nghiệm (Tài khoản mẫu)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            ElevatedButton.icon(
              onPressed: _isTestingRing ? null : _handleTestFiveSeconds,
              icon: _isTestingRing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.notifications_active_outlined),
              label: const Text('Test chuông 5 giây'),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.dns_outlined, color: AppColors.primary),
                title: const Text('Máy chủ PocketBase'),
                subtitle: Text(auth.serverUrl),
                trailing: const Icon(Icons.edit_outlined, size: 20),
                onTap: _showServerDialog,
              ),
            ),
          ],
          const SizedBox(height: 24),

          // --- 4. Đăng xuất ---
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusMissed,
            ),
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}

class _ServerUrlDialog extends StatefulWidget {
  final String initialUrl;

  const _ServerUrlDialog({required this.initialUrl});

  @override
  State<_ServerUrlDialog> createState() => _ServerUrlDialogState();
}

class _ServerUrlDialogState extends State<_ServerUrlDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialUrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Địa chỉ máy chủ PocketBase'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Emulator: http://10.0.2.2:8090\n'
            'Điện thoại thật: http://<IP-LAN-may-tinh>:8090',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Server URL'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
