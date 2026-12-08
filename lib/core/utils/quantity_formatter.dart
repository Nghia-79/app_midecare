// Chức năng: Đổi số lượng tồn kho/liều lượng dạng số nguyên (scaled) sang chuỗi hiển thị và ngược lại (không dùng double)

import '../constants/app_constants.dart';

// Đổi số nguyên đã nhân hệ số (scaled) thành chuỗi hiển thị
// Ví dụ: (2, 1) -> "2" | (250, 100) -> "2.5" | (9750, 100) -> "97.5"
String formatScaledQuantity(int scaled, int scale) {
  if (scaled < 0 ||
      (scale != AppConstants.scaleCountable &&
          scale != AppConstants.scaleLiquid)) {
    throw ArgumentError('Hệ số scale hoặc giá trị scaled không hợp lệ');
  }
  if (scale == AppConstants.scaleCountable) return '$scaled';

  final whole = scaled ~/ scale;
  final frac = scaled % scale;
  if (frac == 0) return '$whole';

  final f = frac.toString().padLeft(2, '0');
  return '$whole.${f.endsWith('0') ? f.substring(0, 1) : f}';
}

// Hiển thị kèm đơn vị, ví dụ: "2 viên", "2.5 ml"
String formatQuantityWithUnit(int scaled, int scale, String unit) {
  final text = formatScaledQuantity(scaled, scale);
  return '$text $unit';
}

// Đổi chuỗi người dùng gõ trên form sang số nguyên scaled để lưu PocketBase
// Trả về null nếu nhập sai định dạng (âm, chữ, hoặc quá 2 chữ số thập phân)
int? parseToScaledQuantity(String raw, int scale) {
  final clean = raw.trim().replaceAll(',', '.');
  if (clean.isEmpty) return null;

  if (scale == AppConstants.scaleCountable) {
    // Thuốc viên chỉ nhận số nguyên không âm
    if (!RegExp(r'^\d+$').hasMatch(clean)) return null;
    return int.tryParse(clean);
  }

  if (scale == AppConstants.scaleLiquid) {
    // Thuốc nước nhận tối đa 2 chữ số thập phân (vd: 2.5 hoặc 2.25)
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(clean)) return null;
    final parts = clean.split('.');
    final whole = int.tryParse(parts[0]);
    if (whole == null) return null;
    final fracStr = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
    final frac = int.tryParse(fracStr) ?? 0;
    return whole * AppConstants.scaleLiquid + frac;
  }

  return null;
}
