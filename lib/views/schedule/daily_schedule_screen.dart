// Chức năng: Màn hình Lịch uống thuốc theo ngày (chia 4 buổi Sáng/Trưa/Chiều/Tối, vuốt nhanh Slidable, uống muộn, hoàn tác và cảnh báo thiếu kho)

import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/sync/app_sync_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/medication_log_model.dart';
import '../../providers/log_provider.dart';
import '../../widgets/log_status_badge.dart';
import '../../widgets/medicine_icon_helper.dart';

class DailyScheduleScreen extends StatefulWidget {
  const DailyScheduleScreen({super.key});

  @override
  State<DailyScheduleScreen> createState() => _DailyScheduleScreenState();
}

class _DailyScheduleScreenState extends State<DailyScheduleScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final logProvider = context.read<LogProvider>();
      logProvider.loadLogsForDate(logProvider.selectedDate);
    });
  }

  Future<void> _changeDayBy(int deltaDays) async {
    final logProvider = context.read<LogProvider>();
    final current =
        DateTimeUtils.parseDate(logProvider.selectedDate) ?? DateTime.now();
    final next = current.add(Duration(days: deltaDays));
    await logProvider.loadLogsForDate(DateTimeUtils.formatDate(next));
  }

  Future<void> _pickDate() async {
    final logProvider = context.read<LogProvider>();
    final current =
        DateTimeUtils.parseDate(logProvider.selectedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    await logProvider.loadLogsForDate(DateTimeUtils.formatDate(picked));
  }

  Future<void> _refresh() async {
    final sync = context.read<AppSyncService>();
    final logProvider = context.read<LogProvider>();
    try {
      await sync.sync('schedule_refresh');
    } catch (_) {}
    await logProvider.loadLogsForDate(logProvider.selectedDate);
  }

  IconData _sessionIcon(DaySession session) {
    return switch (session) {
      DaySession.sang => Icons.wb_twilight_rounded,
      DaySession.trua => Icons.wb_sunny_rounded,
      DaySession.chieu => Icons.wb_cloudy_rounded,
      DaySession.toi => Icons.nights_stay_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final logProvider = context.watch<LogProvider>();
    final selectedDate = logProvider.selectedDate;
    final todayStr = DateTimeUtils.formatDate(DateTime.now());
    final isToday = selectedDate == todayStr;

    final grouped = logProvider.selectedDateGroupedBySession;
    final totalLogs = logProvider.selectedDateLogs.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch uống thuốc'),
        actions: [
          if (!isToday)
            TextButton(
              onPressed: () => logProvider.loadLogsForDate(todayStr),
              child: const Text('Hôm nay'),
            ),
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          // Thanh chuyển ngày (< Ngày DD/MM/YYYY >)
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Ngày trước',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => _changeDayBy(-1),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(
                            isToday
                                ? 'Hôm nay • ${DateTimeUtils.formatDisplayDate(selectedDate)}'
                                : DateTimeUtils.formatDisplayDate(selectedDate),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Tuân thủ: ${LogProvider.formatAdherenceRate(logProvider.selectedDateLogs)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ngày sau',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => _changeDayBy(1),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: logProvider.isLoading && totalLogs == 0
                  ? const Center(child: CircularProgressIndicator())
                  : totalLogs == 0
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(32),
                          children: const [
                            SizedBox(height: 60),
                            Icon(
                              Icons.event_available_outlined,
                              size: 64,
                              color: AppColors.textHint,
                            ),
                            SizedBox(height: 14),
                            Text(
                              'Không có cữ uống thuốc trong ngày này',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Kéo xuống để đồng bộ hoặc thêm thuốc mới ở tab Thuốc.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        )
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          children: [
                            for (final session in DaySession.values)
                              if (grouped[session]!.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 6,
                                    bottom: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        _sessionIcon(session),
                                        size: 20,
                                        color: AppColors.primaryDark,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Buổi ${session.label} (${grouped[session]!.length})',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ...grouped[session]!.map(
                                  (log) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _ScheduleLogTile(log: log),
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ],
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

// Thẻ từng cữ uống thuốc, hỗ trợ cả vuốt nhanh Slidable và nút bấm trực tiếp
class _ScheduleLogTile extends StatelessWidget {
  final MedicationLogModel log;

  const _ScheduleLogTile({required this.log});

  String? _formatTakenClock(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return null;
    return DateFormat('HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final logProvider = context.watch<LogProvider>();
    final isBusy = logProvider.isProcessing(log.id);
    final med = log.medicine;
    final color = AppColors.fromHex(med?.mauSac);
    final takenClock = _formatTakenClock(log.thoiGianDaUong);

    // Các hành động vuốt nhanh (flutter_slidable) tùy trạng thái hiện tại
    final endActions = <Widget>[
      if (log.trangThai == LogStatus.choUong) ...[
        SlidableAction(
          onPressed: isBusy ? null : (_) => handleMarkLogAsTaken(context, log),
          backgroundColor: AppColors.statusTaken,
          foregroundColor: Colors.white,
          icon: Icons.check_rounded,
          label: 'Đã uống',
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
        ),
        SlidableAction(
          onPressed: isBusy
              ? null
              : (_) => logProvider.markAsSkipped(log.id),
          backgroundColor: AppColors.statusSkipped,
          foregroundColor: Colors.white,
          icon: Icons.skip_next_rounded,
          label: 'Bỏ qua',
          borderRadius:
              const BorderRadius.horizontal(right: Radius.circular(14)),
        ),
      ] else if (log.trangThai == LogStatus.boLo) ...[
        SlidableAction(
          onPressed: isBusy ? null : (_) => handleMarkLogAsTaken(context, log),
          backgroundColor: AppColors.statusTaken,
          foregroundColor: Colors.white,
          icon: Icons.check_rounded,
          label: 'Uống muộn',
          borderRadius: BorderRadius.circular(14),
        ),
      ] else ...[
        SlidableAction(
          onPressed: isBusy ? null : (_) => logProvider.undoLog(log.id),
          backgroundColor: AppColors.lowStock,
          foregroundColor: Colors.white,
          icon: Icons.undo_rounded,
          label: 'Hoàn tác',
          borderRadius: BorderRadius.circular(14),
        ),
      ],
    ];

    return Slidable(
      key: ValueKey(log.id),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: log.trangThai == LogStatus.choUong ? 0.52 : 0.30,
        children: endActions,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      MedicineIconHelper.getIcon(med?.bieuTuong),
                      color: color,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                med?.tenThuoc ?? 'Thuốc',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            LogStatusBadge(status: log.trangThai),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${log.gioHen} • Uống ${log.doseDisplayText}'
                          '${med?.hamLuong != null ? ' (${med!.hamLuong})' : ''}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (med?.huongDan != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            med!.huongDan!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (log.trangThai == LogStatus.daUong &&
                            takenClock != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Đã uống lúc $takenClock',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.statusTaken,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 8),

              // Hàng nút hành động rõ ràng ngay dưới thẻ
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isBusy)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    )
                  else if (log.trangThai == LogStatus.choUong) ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.statusSkipped,
                      ),
                      onPressed: () => logProvider.markAsSkipped(log.id),
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text('Bỏ qua'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.statusTaken,
                      ),
                      onPressed: () => handleMarkLogAsTaken(context, log),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Đã uống'),
                    ),
                  ] else if (log.trangThai == LogStatus.boLo) ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.statusTaken,
                      ),
                      onPressed: () => handleMarkLogAsTaken(context, log),
                      icon: const Icon(Icons.history_toggle_off_rounded, size: 18),
                      label: const Text('Uống muộn'),
                    ),
                  ] else ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.lowStock,
                      ),
                      onPressed: () async {
                        final ok = await logProvider.undoLog(log.id);
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                log.trangThai == LogStatus.daUong
                                    ? 'Đã hoàn tác và hoàn trả ${log.doseDisplayText} vào kho'
                                    : 'Đã hủy trạng thái bỏ qua',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(
                        log.trangThai == LogStatus.daUong
                            ? 'Hoàn tác (trả kho)'
                            : 'Hủy bỏ qua',
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
