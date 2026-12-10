// Chức năng: Màn hình Trang chủ (Dashboard): tỷ lệ tuân thủ hôm nay, cữ kế tiếp, cảnh báo tồn kho và lịch tái khám sắp tới

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/router/app_router.dart';
import '../../core/sync/app_sync_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/medication_log_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/log_provider.dart';
import '../../providers/medicine_provider.dart';
import '../../widgets/log_status_badge.dart';
import '../../widgets/medicine_icon_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void> _refreshAll() async {
    final sync = context.read<AppSyncService>();
    final medProvider = context.read<MedicineProvider>();
    final logProvider = context.read<LogProvider>();
    final apptProvider = context.read<AppointmentProvider>();

    try {
      await sync.sync('home_pull_refresh');
    } catch (_) {}

    await Future.wait([
      medProvider.loadMedicines(),
      logProvider.loadTodayLogs(),
      apptProvider.loadAppointments(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final medProvider = context.watch<MedicineProvider>();
    final logProvider = context.watch<LogProvider>();
    final apptProvider = context.watch<AppointmentProvider>();

    final todayLogs = logProvider.todayLogs;
    final takenCount =
        todayLogs.where((l) => l.trangThai == LogStatus.daUong).length;
    final pendingCount =
        todayLogs.where((l) => l.trangThai == LogStatus.choUong).length;
    final missedCount =
        todayLogs.where((l) => l.trangThai == LogStatus.boLo).length;
    final skippedCount =
        todayLogs.where((l) => l.trangThai == LogStatus.boQua).length;

    final nextLog = logProvider.nextPendingLogToday;
    final lowStockMeds = medProvider.lowOrOutOfStockMedicines;
    final nextAppt = apptProvider.nextAppointment;
    final todayDisplay = DateTimeUtils.formatDisplayDate(
      DateTimeUtils.formatDate(DateTime.now()),
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xin chào, ${auth.currentUser?.displayName ?? 'bạn'}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              'Hôm nay • $todayDisplay',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Banner nhắc cấp quyền thông báo nếu người dùng từng từ chối (Mục 6.1)
            if (!LocalNotificationService.instance.notificationsGranted) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.lowStock.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.lowStock.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notifications_off_outlined,
                      color: AppColors.lowStock,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Bạn chưa cấp quyền thông báo. Hãy bật quyền để điện thoại đổ chuông nhắc giờ uống thuốc.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await LocalNotificationService.instance
                            .requestPermissions();
                        if (mounted) setState(() {});
                      },
                      child: const Text('Bật'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // --- 1. Thẻ Tỷ lệ tuân thủ hôm nay ---
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tỷ lệ tuân thủ hôm nay',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${todayLogs.length} cữ hôm nay',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        logProvider.todayAdherenceText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          logProvider.todayAdherenceRate == null
                              ? 'Chưa có cữ đến hạn'
                              : 'Tính trên cữ đã uống & bỏ lỡ',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _StatPill(label: 'Đã uống', count: takenCount),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Chờ uống', count: pendingCount),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Bỏ lỡ', count: missedCount),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Bỏ qua', count: skippedCount),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // --- 2. Cữ uống kế tiếp ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Cữ uống kế tiếp',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.schedule),
                  child: const Text('Xem cả lịch'),
                ),
              ],
            ),
            if (nextLog != null)
              _NextDoseCard(log: nextLog, isBusy: logProvider.isProcessing(nextLog.id))
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.statusTaken.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppColors.statusTaken,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          medProvider.activeMedicines.isEmpty
                              ? 'Bạn chưa thêm thuốc nào. Vào tab Thuốc để lập lịch nhắc uống.'
                              : 'Không còn cữ uống nào đang chờ trong hôm nay!',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),

            // --- 3. Cảnh báo tồn kho (Sắp hết / Hết thuốc) ---
            if (lowStockMeds.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Cảnh báo tồn kho (${lowStockMeds.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go(AppRoutes.medicines),
                    child: const Text('Quản lý kho'),
                  ),
                ],
              ),
              ...lowStockMeds.map((med) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      onTap: () =>
                          context.push(AppRoutes.medicineDetail(med.id)),
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: (med.isOutOfStock
                                  ? AppColors.outOfStock
                                  : AppColors.lowStock)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          MedicineIconHelper.getIcon(med.bieuTuong),
                          color: med.isOutOfStock
                              ? AppColors.outOfStock
                              : AppColors.lowStock,
                        ),
                      ),
                      title: Text(
                        med.tenThuoc,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: StockBadge(medicine: med),
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () => showRestockDialog(context, med),
                        child: const Text('Nạp kho'),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
            ],

            // --- 4. Lịch hẹn tái khám sắp tới ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Lịch hẹn tái khám sắp tới',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.appointments),
                  child: const Text('Tất cả'),
                ),
              ],
            ),
            if (nextAppt != null)
              Card(
                child: ListTile(
                  onTap: () => context.go(AppRoutes.appointments),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.event_available_rounded,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  title: Text(
                    nextAppt.tieuDe,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      nextAppt.thoiGianHen,
                      if (nextAppt.bacSiBenhVien != null)
                        nextAppt.bacSiBenhVien!,
                    ].join(' • '),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              )
            else
              Card(
                child: ListTile(
                  onTap: () => context.push(AppRoutes.appointmentNew),
                  leading: const Icon(
                    Icons.event_note_outlined,
                    color: AppColors.textHint,
                  ),
                  title: const Text('Chưa có lịch hẹn tái khám sắp tới'),
                  subtitle: const Text('Bấm để tạo lịch hẹn và đặt nhắc trước'),
                  trailing: const Icon(Icons.add_rounded, color: AppColors.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;

  const _StatPill({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextDoseCard extends StatelessWidget {
  final MedicationLogModel log;
  final bool isBusy;

  const _NextDoseCard({required this.log, required this.isBusy});

  @override
  Widget build(BuildContext context) {
    final med = log.medicine;
    final color = AppColors.fromHex(med?.mauSac);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                MedicineIconHelper.getIcon(med?.bieuTuong),
                color: color,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    med?.tenThuoc ?? 'Thuốc',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${log.gioHen} • Uống ${log.doseDisplayText}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (med?.huongDan != null)
                    Text(
                      med!.huongDan!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.statusTaken,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: isBusy ? null : () => handleMarkLogAsTaken(context, log),
              child: isBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Đã uống'),
            ),
          ],
        ),
      ),
    );
  }
}
