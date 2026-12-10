// Chức năng: Badge 4 trạng thái cữ uống và hàm dùng chung xử lý bấm Đã uống / Uống muộn / Thiếu kho / Hoàn tác

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../core/router/app_router.dart';
import '../models/medication_log_model.dart';
import '../providers/log_provider.dart';
import '../providers/medicine_provider.dart';
import 'medicine_icon_helper.dart';

// Trả về màu sắc tương ứng cho 4 trạng thái nhật ký
Color logStatusColor(LogStatus status) {
  return switch (status) {
    LogStatus.choUong => AppColors.statusPending,
    LogStatus.daUong => AppColors.statusTaken,
    LogStatus.boLo => AppColors.statusMissed,
    LogStatus.boQua => AppColors.statusSkipped,
  };
}

// Badge hiển thị trạng thái cữ uống (Chờ uống / Đã uống / Bỏ lỡ / Bỏ qua)
class LogStatusBadge extends StatelessWidget {
  final LogStatus status;

  const LogStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = logStatusColor(status);
    final icon = switch (status) {
      LogStatus.choUong => Icons.schedule_rounded,
      LogStatus.daUong => Icons.check_circle_rounded,
      LogStatus.boLo => Icons.error_rounded,
      LogStatus.boQua => Icons.skip_next_rounded,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// Xử lý trọn luồng bấm "Đã uống" hoặc "Uống muộn" (dùng chung ở Trang chủ & Lịch uống):
// - Nếu cữ đang bo_lo -> hỏi xác nhận uống muộn trước
// - Nếu thiếu kho (InsufficientStockException) -> mở hộp thoại cảnh báo kèm nút Nạp kho ngay
// - Nếu thành công -> hiện SnackBar có nút Hoàn tác nhanh
Future<void> handleMarkLogAsTaken(
  BuildContext context,
  MedicationLogModel log,
) async {
  // Nếu là uống muộn (từ bo_lo -> da_uong), mở hộp thoại xác nhận theo Mục 4.2 đặc tả
  if (log.trangThai == LogStatus.boLo) {
    final medName = log.medicine?.tenThuoc ?? 'thuốc';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận uống muộn?'),
        content: Text(
          'Cữ "$medName" lúc ${log.gioHen} đã quá hạn 120 phút (Bỏ lỡ). '
          'Bạn xác nhận đã uống bù ${log.doseDisplayText} và trừ vào tồn kho?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận uống'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
  }

  final logProvider = context.read<LogProvider>();
  final ok = await logProvider.markAsTaken(log.id);
  if (!context.mounted) return;

  if (ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã ghi nhận uống ${log.medicine?.tenThuoc ?? 'thuốc'} (${log.doseDisplayText})',
        ),
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () => logProvider.undoLog(log.id),
        ),
      ),
    );
    return;
  }

  // Trường hợp thiếu thuốc trong kho -> mở hộp thoại có nút dẫn thẳng tới nạp kho (Checklist 7.3)
  final stockErr = logProvider.lastStockError;
  if (stockErr != null) {
    final med = context.read<MedicineProvider>().findById(stockErr.medicineId);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.outOfStock),
            SizedBox(width: 8),
            Expanded(child: Text('Không đủ thuốc trong kho')),
          ],
        ),
        content: Text(stockErr.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              if (med != null && context.mounted) {
                await showRestockDialog(context, med);
              } else if (context.mounted) {
                context.push(AppRoutes.medicineDetail(stockErr.medicineId));
              }
            },
            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
            label: const Text('Nạp kho ngay'),
          ),
        ],
      ),
    );
    return;
  }

  // Lỗi khác (lệch đơn vị, mất mạng...)
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: AppColors.statusMissed,
      content: Text(logProvider.errorMessage ?? 'Không thể ghi nhận cữ uống.'),
    ),
  );
}
