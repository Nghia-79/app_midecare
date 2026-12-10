// Chức năng: Màn hình chi tiết thuốc (Hero icon, tồn kho + Nạp thêm kho, khung giờ uống, Ngưng/Kích hoạt lại và Xóa vĩnh viễn)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/quantity_formatter.dart';
import '../../models/medicine_model.dart';
import '../../providers/medicine_provider.dart';
import '../../widgets/medicine_icon_helper.dart';

class MedicineDetailScreen extends StatefulWidget {
  final String medicineId;

  const MedicineDetailScreen({super.key, required this.medicineId});

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Đảm bảo tải khung giờ mới nhất khi mở màn hình chi tiết
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MedicineProvider>().loadSchedulesForMedicine(
            widget.medicineId,
          );
    });
  }

  // Xác nhận Ngưng sử dụng hoặc Kích hoạt lại thuốc
  Future<void> _confirmToggleActive(MedicineModel medicine) async {
    final willActivate = !medicine.dangHoatDong;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          willActivate ? 'Kích hoạt lại thuốc?' : 'Ngưng sử dụng thuốc?',
        ),
        content: Text(
          willActivate
              ? 'Thuốc "${medicine.tenThuoc}" sẽ hoạt động trở lại từ hôm nay và bật lại các thông báo nhắc giờ.'
              : 'Toàn bộ thông báo nhắc uống thuốc tương lai của "${medicine.tenThuoc}" sẽ tự động bị hủy. Lịch sử uống cũ vẫn được giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  willActivate ? AppColors.primary : AppColors.lowStock,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(willActivate ? 'Kích hoạt lại' : 'Ngưng dùng'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<MedicineProvider>();
    final ok = await provider.toggleMedicineActive(
      medicineId: medicine.id,
      isActive: willActivate,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (willActivate
                  ? 'Đã kích hoạt lại "${medicine.tenThuoc}"'
                  : 'Đã ngưng sử dụng và hủy báo thức tương lai của "${medicine.tenThuoc}"')
              : (provider.errorMessage ?? 'Không thể cập nhật trạng thái thuốc'),
        ),
      ),
    );
  }

  // Xác nhận Xóa vĩnh viễn (chỉ xóa được khi thuốc chưa có nhật ký uống nào)
  Future<void> _confirmDelete(MedicineModel medicine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa vĩnh viễn thuốc?'),
        content: Text(
          'Bạn chắc chắn muốn xóa vĩnh viễn "${medicine.tenThuoc}"?\n\n'
          'Lưu ý: Chỉ xóa được khi thuốc chưa phát sinh nhật ký uống. Nếu đã có lịch sử, hãy chọn "Ngưng sử dụng".',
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
            child: const Text('Xóa vĩnh viễn'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<MedicineProvider>();
    final ok = await provider.deleteMedicinePermanently(medicine.id);

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa vĩnh viễn "${medicine.tenThuoc}"')),
      );
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusMissed,
          content: Text(
            provider.errorMessage ?? 'Không thể xóa vĩnh viễn thuốc này.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MedicineProvider>();
    final medicine = provider.findById(widget.medicineId);

    if (medicine == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết thuốc')),
        body: const Center(child: Text('Không tìm thấy thông tin thuốc này.')),
      );
    }

    final color = AppColors.fromHex(medicine.mauSac);
    final schedules = provider.schedulesOf(medicine.id);
    final thresholdText = formatQuantityWithUnit(
      medicine.nguongCanhBaoTon,
      medicine.heSoQuyDoi,
      medicine.donViTinh,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết thuốc'),
        actions: [
          IconButton(
            tooltip: 'Sửa thông tin thuốc',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(AppRoutes.medicineEdit(medicine.id)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // --- 1. Thẻ tiêu đề + Hero icon ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Hero(
                    tag: 'medicine_icon_${medicine.id}',
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        MedicineIconHelper.getIcon(medicine.bieuTuong),
                        color: color,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicine.tenThuoc,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (medicine.hamLuong != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            medicine.hamLuong!,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (medicine.dangHoatDong
                                    ? AppColors.statusTaken
                                    : AppColors.statusSkipped)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            medicine.dangHoatDong ? 'Đang sử dụng' : 'Đã ngưng sử dụng',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: medicine.dangHoatDong
                                  ? AppColors.statusTaken
                                  : AppColors.statusSkipped,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // --- 2. Thẻ Tồn kho & Nút Nạp thêm kho ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tồn kho hiện tại',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      StockBadge(medicine: medicine),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    medicine.stockDisplayText,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: medicine.isOutOfStock
                          ? AppColors.outOfStock
                          : medicine.isLowStock
                              ? AppColors.lowStock
                              : AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ngưỡng cảnh báo sắp hết: $thresholdText',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => showRestockDialog(context, medicine),
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: const Text('Nạp thêm kho'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // --- 3. Danh sách khung giờ uống ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Khung giờ uống hàng ngày',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (schedules.isEmpty)
                    const Text(
                      'Hiện không có khung giờ uống đang hoạt động.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  else
                    ...schedules.map((s) {
                      final dose = formatQuantityWithUnit(
                        s.lieuLuong,
                        medicine.heSoQuyDoi,
                        medicine.donViTinh,
                      );
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(Icons.alarm_rounded, color: color, size: 20),
                            const SizedBox(width: 10),
                            Text(
                              s.gioUong,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'Uống $dose',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // --- 4. Thông tin đợt dùng & hướng dẫn ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thông tin đợt dùng',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    label: 'Ngày bắt đầu',
                    value: DateTimeUtils.formatDisplayDate(medicine.ngayBatDau),
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Ngày kết thúc',
                    value: medicine.ngayKetThuc != null
                        ? DateTimeUtils.formatDisplayDate(medicine.ngayKetThuc!)
                        : 'Uống lâu dài',
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Hướng dẫn',
                    value: medicine.huongDan ?? 'Không có ghi chú',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // --- 5. Hành động Ngưng / Kích hoạt lại & Xóa vĩnh viễn ---
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: medicine.dangHoatDong
                  ? AppColors.lowStock
                  : AppColors.primary,
              side: BorderSide(
                color: medicine.dangHoatDong
                    ? AppColors.lowStock
                    : AppColors.primary,
              ),
            ),
            onPressed: () => _confirmToggleActive(medicine),
            icon: Icon(
              medicine.dangHoatDong
                  ? Icons.pause_circle_outline_rounded
                  : Icons.play_circle_outline_rounded,
            ),
            label: Text(
              medicine.dangHoatDong ? 'Ngưng sử dụng thuốc' : 'Kích hoạt lại thuốc',
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.statusMissed,
            ),
            onPressed: () => _confirmDelete(medicine),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Xóa vĩnh viễn (khi chưa có nhật ký)'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
