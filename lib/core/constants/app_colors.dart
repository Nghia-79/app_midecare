// Chức năng: Quản lý toàn bộ bảng màu của app (màu chủ đạo, màu trạng thái uống thuốc, cảnh báo kho, màu thuốc)

import 'package:flutter/material.dart';

// Bảng màu dùng chung cho toàn bộ ứng dụng MediCare
class AppColors {
  AppColors._();

  // Màu chủ đạo tông xanh ngọc y tế
  static const Color primary = Color(0xFF0D9488);
  static const Color primaryDark = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFFCCFBF1);

  // Màu nền và bề mặt thẻ
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);

  // Màu chữ
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textHint = Color(0xFF94A3B8);

  // Màu 4 trạng thái cữ uống thuốc
  static const Color statusPending = Color(0xFF0284C7); // Chờ uống (xanh dương)
  static const Color statusTaken = Color(0xFF16A34A); // Đã uống (xanh lá)
  static const Color statusMissed = Color(0xFFDC2626); // Bỏ lỡ (đỏ)
  static const Color statusSkipped = Color(0xFF64748B); // Bỏ qua (xám)

  // Màu cảnh báo tồn kho
  static const Color lowStock = Color(0xFFEA580C); // Sắp hết thuốc (cam)
  static const Color outOfStock = Color(0xFFDC2626); // Hết thuốc (đỏ)

  // Bảng màu có sẵn để người dùng chọn khi thêm thuốc mới (lưu mã hex lên PocketBase)
  static const List<String> medicineHexPalette = [
    '#0D9488', // Xanh ngọc
    '#2563EB', // Xanh dương
    '#7C3AED', // Tím
    '#DB2777', // Hồng
    '#EA580C', // Cam
    '#16A34A', // Xanh lá
    '#CA8A04', // Vàng đậm
    '#475569', // Xám xanh
  ];

  // Đổi chuỗi hex (vd: '#0D9488') sang Color, nếu rỗng/lỗi thì trả về màu chủ đạo
  static Color fromHex(String? hex) {
    if (hex == null || hex.trim().isEmpty) return primary;
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length != 6) return primary;
    final value = int.tryParse('FF$clean', radix: 16);
    return value != null ? Color(value) : primary;
  }
}
