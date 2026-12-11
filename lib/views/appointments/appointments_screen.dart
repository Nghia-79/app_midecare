// Chức năng: Màn hình danh sách lịch hẹn tái khám (chia 2 tab Sắp tới / Đã qua, đánh dấu đã khám, sửa và xóa)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/appointment_model.dart';
import '../../providers/appointment_provider.dart';

class AppointmentsScreen extends StatelessWidget {
  const AppointmentsScreen({super.key});

  String _formatAppointmentDateTime(String raw) {
    final parts = raw.split(' ');
    if (parts.length < 2) return raw;
    return '${DateTimeUtils.formatDisplayDate(parts[0])} lúc ${parts[1]}';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppointmentModel appt,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lịch hẹn tái khám?'),
        content: Text(
          'Bạn chắc chắn muốn xóa lịch hẹn "${appt.tieuDe}"? Thông báo nhắc trước lịch này cũng sẽ bị hủy.',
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
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final provider = context.read<AppointmentProvider>();
    final ok = await provider.deleteAppointment(appt.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã xóa lịch hẹn "${appt.tieuDe}"'
              : (provider.errorMessage ?? 'Không thể xóa lịch hẹn'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppointmentProvider>();
    final upcoming = provider.upcomingAppointments;
    final completedOrPast = provider.completedOrPastAppointments;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lịch hẹn tái khám'),
          actions: [
            IconButton(
              tooltip: 'Cài đặt',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ],
          bottom: TabBar(
            labelColor: AppColors.primaryDark,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Sắp tới (${upcoming.length})'),
              Tab(text: 'Đã khám / Qua (${completedOrPast.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildList(
              context,
              items: upcoming,
              provider: provider,
              emptyTitle: 'Chưa có lịch hẹn sắp tới',
              emptySubtitle:
                  'Bấm "+ Thêm lịch hẹn" để đặt nhắc trước khi đến ngày tái khám.',
            ),
            _buildList(
              context,
              items: completedOrPast,
              provider: provider,
              emptyTitle: 'Chưa có lịch hẹn đã hoàn thành',
              emptySubtitle:
                  'Các buổi khám bạn đã đánh dấu hoàn thành hoặc đã qua sẽ lưu tại đây.',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_add_appointment',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: () => context.push(AppRoutes.appointmentNew),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Thêm lịch hẹn'),
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context, {
    required List<AppointmentModel> items,
    required AppointmentProvider provider,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (provider.isLoading && provider.appointments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadAppointments(),
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: [
                const SizedBox(height: 56),
                const Icon(
                  Icons.event_note_outlined,
                  size: 64,
                  color: AppColors.textHint,
                ),
                const SizedBox(height: 14),
                Text(
                  emptyTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  emptySubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final appt = items[index];
                return Card(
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
                                color: (appt.daHoanThanh
                                        ? AppColors.statusTaken
                                        : AppColors.primary)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                appt.daHoanThanh
                                    ? Icons.check_circle_rounded
                                    : Icons.event_available_rounded,
                                color: appt.daHoanThanh
                                    ? AppColors.statusTaken
                                    : AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    appt.tieuDe,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      decoration: appt.daHoanThanh
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatAppointmentDateTime(appt.thoiGianHen),
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  if (appt.bacSiBenhVien != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      appt.bacSiBenhVien!,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Nhắc trước ${appt.nhacTruocGio} giờ',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (appt.ghiChu != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ghi chú: ${appt.ghiChu}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () => provider.toggleCompleted(
                                appointmentId: appt.id,
                                isCompleted: !appt.daHoanThanh,
                              ),
                              icon: Icon(
                                appt.daHoanThanh
                                    ? Icons.undo_rounded
                                    : Icons.check_rounded,
                                size: 18,
                              ),
                              label: Text(
                                appt.daHoanThanh ? 'Chưa khám' : 'Đã khám xong',
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Sửa lịch hẹn',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => context.push(
                                AppRoutes.appointmentEdit(appt.id),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Xóa lịch hẹn',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.statusMissed,
                                size: 20,
                              ),
                              onPressed: () => _confirmDelete(context, appt),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
