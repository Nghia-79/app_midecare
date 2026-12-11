// Chức năng: Widget & helper dùng chung cho thuốc (ánh xạ icon, badge cảnh báo tồn kho, hộp thoại Nạp thêm kho)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/quantity_formatter.dart';
import '../models/medicine_model.dart';
import '../providers/medicine_provider.dart';

// Danh sách icon nhận diện thuốc lưu theo tên key lên PocketBase (cột bieu_tuong)
class MedicineIconHelper {
  MedicineIconHelper._();

  static const Map<String, (IconData, String)> icons = {
    'pill': (Icons.medication_rounded, 'Viên thuốc'),
    'capsule': (Icons.medication_liquid_rounded, 'Viên nang'),
    'heart': (Icons.favorite_rounded, 'Tim mạch'),
    'shield': (Icons.health_and_safety_rounded, 'Kháng sinh'),
    'healing': (Icons.healing_rounded, 'Giảm đau'),
    'spa': (Icons.spa_rounded, 'Vitamin'),
    'vaccines': (Icons.vaccines_rounded, 'Đặc trị'),
    'water': (Icons.water_drop_rounded, 'Dạng lỏng'),
  };

  static IconData getIcon(String? key) {
    if (key == null || !icons.containsKey(key)) {
      return Icons.medication_rounded;
    }
    return icons[key]!.$1;
  }
}

// Badge hiển thị trạng thái tồn kho theo Mục 4.6 đặc tả:
// Hết thuốc (đỏ) | Sắp hết thuốc (cam) | Đủ dùng (xanh ngọc nhẹ)
class StockBadge extends StatelessWidget {
  final MedicineModel medicine;

  const StockBadge({super.key, required this.medicine});

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String label;
    late final IconData icon;

    if (medicine.isOutOfStock) {
      color = AppColors.outOfStock;
      label = 'Hết thuốc';
      icon = Icons.error_outline_rounded;
    } else if (medicine.isLowStock) {
      color = AppColors.lowStock;
      label = 'Sắp hết (${medicine.stockDisplayText})';
      icon = Icons.warning_amber_rounded;
    } else {
      color = AppColors.primaryDark;
      label = 'Còn ${medicine.stockDisplayText}';
      icon = Icons.inventory_2_outlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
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

// Hộp thoại "Nạp thêm kho" (Restock) dùng chung cho Chi tiết thuốc và cảnh báo thiếu kho ở Lịch uống
Future<bool> showRestockDialog(
  BuildContext context,
  MedicineModel medicine,
) async {
  // Dùng StatefulWidget riêng để TextEditingController được dispose() đúng lúc sau khi animation đóng dialog kết thúc
  final addedScaled = await showDialog<int>(
    context: context,
    builder: (_) => _RestockDialog(medicine: medicine),
  );

  if (addedScaled == null || !context.mounted) return false;

  final provider = context.read<MedicineProvider>();
  final ok = await provider.restockMedicine(
    medicineId: medicine.id,
    addedScaled: addedScaled,
  );

  if (context.mounted) {
    final addedText = formatQuantityWithUnit(
      addedScaled,
      medicine.heSoQuyDoi,
      medicine.donViTinh,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã nạp thêm $addedText vào kho ${medicine.tenThuoc}'
              : (provider.errorMessage ?? 'Không thể nạp kho'),
        ),
      ),
    );
  }
  return ok;
}

class _RestockDialog extends StatefulWidget {
  final MedicineModel medicine;

  const _RestockDialog({required this.medicine});

  @override
  State<_RestockDialog> createState() => _RestockDialogState();
}

class _RestockDialogState extends State<_RestockDialog> {
  final _ctrl = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final med = widget.medicine;
    final parsed = parseToScaledQuantity(_ctrl.text, med.heSoQuyDoi);
    if (parsed == null || parsed <= 0) {
      setState(() {
        _localError = med.isCountable
            ? 'Nhập số nguyên lớn hơn 0'
            : 'Nhập số dương hợp lệ (tối đa 2 số lẻ)';
      });
      return;
    }
    Navigator.pop(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    final med = widget.medicine;
    return AlertDialog(
      title: Text('Nạp kho: ${med.tenThuoc}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tồn kho hiện tại: ${med.stockDisplayText}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: med.isCountable
                ? TextInputType.number
                : const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Số lượng nạp thêm (${med.donViTinh})',
              hintText: med.isCountable ? 'Ví dụ: 20' : 'Ví dụ: 100',
              errorText: _localError,
            ),
            onChanged: (_) {
              if (_localError != null) {
                setState(() => _localError = null);
              }
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Nạp kho'),
        ),
      ],
    );
  }
}
