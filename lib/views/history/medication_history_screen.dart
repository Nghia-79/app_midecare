// Chức năng: Màn hình Lịch sử tuân thủ (lọc theo khoảng ngày và 4 trạng thái, hiển thị tỷ lệ tuân thủ và hoàn tác nhanh)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/medication_log_model.dart';
import '../../providers/log_provider.dart';
import '../../widgets/log_status_badge.dart';
import '../../widgets/medicine_icon_helper.dart';

enum _RangePreset {
  days7('7 ngày', 7),
  days30('30 ngày', 30),
  all('Tất cả', null);

  final String label;
  final int? days;
  const _RangePreset(this.label, this.days);
}

class MedicationHistoryScreen extends StatefulWidget {
  const MedicationHistoryScreen({super.key});

  @override
  State<MedicationHistoryScreen> createState() =>
      _MedicationHistoryScreenState();
}

class _MedicationHistoryScreenState extends State<MedicationHistoryScreen> {
  _RangePreset _selectedRange = _RangePreset.days7;
  LogStatus? _selectedStatus; // null = Tất cả trạng thái

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHistory());
  }

  Future<void> _loadHistory() async {
    final now = DateTime.now();
    final today = DateTimeUtils.dateOnly(now);
    String? fromDate;
    String? toDate;

    if (_selectedRange.days != null) {
      fromDate = DateTimeUtils.formatDate(
        today.subtract(Duration(days: _selectedRange.days! - 1)),
      );
      toDate = DateTimeUtils.formatDate(today);
    }

    await context.read<LogProvider>().loadHistory(
          fromDate: fromDate,
          toDate: toDate,
          status: _selectedStatus,
        );
  }

  String? _formatTakenClock(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return null;
    return DateFormat('HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final logProvider = context.watch<LogProvider>();
    final logs = logProvider.historyLogs;

    final taken = logs.where((l) => l.trangThai == LogStatus.daUong).length;
    final missed = logs.where((l) => l.trangThai == LogStatus.boLo).length;
    final skipped = logs.where((l) => l.trangThai == LogStatus.boQua).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử tuân thủ'),
        actions: [
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          // --- 1. Bộ lọc khoảng ngày + trạng thái ---
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Lọc khoảng ngày
                Wrap(
                  spacing: 8,
                  children: _RangePreset.values.map((preset) {
                    final selected = _selectedRange == preset;
                    return ChoiceChip(
                      selected: selected,
                      selectedColor: AppColors.primaryLight,
                      label: Text(preset.label),
                      onSelected: (_) {
                        setState(() => _selectedRange = preset);
                        _loadHistory();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                // Lọc trạng thái
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        selected: _selectedStatus == null,
                        selectedColor: AppColors.primaryLight,
                        label: const Text('Tất cả'),
                        onSelected: (_) {
                          setState(() => _selectedStatus = null);
                          _loadHistory();
                        },
                      ),
                      const SizedBox(width: 8),
                      ...LogStatus.values.map((st) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: _selectedStatus == st,
                            selectedColor:
                                logStatusColor(st).withValues(alpha: 0.16),
                            label: Text(st.label),
                            onSelected: (_) {
                              setState(() => _selectedStatus = st);
                              _loadHistory();
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // --- 2. Thẻ tóm tắt Tỷ lệ tuân thủ ---
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            logProvider.historyAdherenceText,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const Text(
                            'Tuân thủ',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đã uống: $taken  •  Bỏ lỡ: $missed',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Bỏ qua: $skipped  •  Tổng bản ghi: ${logs.length}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // --- 3. Danh sách lịch sử uống thuốc ---
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadHistory,
              child: logProvider.isHistoryLoading && logs.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : logs.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(32),
                          children: const [
                            SizedBox(height: 48),
                            Icon(
                              Icons.history_rounded,
                              size: 60,
                              color: AppColors.textHint,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Chưa có bản ghi lịch sử phù hợp',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: logs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final log = logs[index];
                            final med = log.medicine;
                            final color = AppColors.fromHex(med?.mauSac);
                            final takenClock =
                                _formatTakenClock(log.thoiGianDaUong);

                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    MedicineIconHelper.getIcon(med?.bieuTuong),
                                    color: color,
                                  ),
                                ),
                                title: Text(
                                  med?.tenThuoc ?? 'Thuốc',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 2),
                                    Text(
                                      '${DateTimeUtils.formatDisplayDate(log.ngayHen)} lúc ${log.gioHen} • ${log.doseDisplayText}',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                    if (log.trangThai == LogStatus.daUong &&
                                        takenClock != null)
                                      Text(
                                        'Uống thực tế lúc $takenClock',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.statusTaken,
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: LogStatusBadge(status: log.trangThai),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
