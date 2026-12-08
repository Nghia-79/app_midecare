// Chức năng: Định nghĩa các ngoại lệ nghiệp vụ (thiếu kho, lệch đơn vị) và đổi lỗi PocketBase sang tiếng Việt dễ hiểu

import 'package:pocketbase/pocketbase.dart';

import 'quantity_formatter.dart';

// Lỗi ném ra khi người dùng bấm "Đã uống" nhưng tồn kho không đủ cho liều uống
class InsufficientStockException implements Exception {
  final String medicineId;
  final String medicineName;
  final int currentStockScaled;
  final int requiredDoseScaled;
  final int scale;
  final String unit;

  const InsufficientStockException({
    required this.medicineId,
    required this.medicineName,
    required this.currentStockScaled,
    required this.requiredDoseScaled,
    required this.scale,
    required this.unit,
  });

  @override
  String toString() {
    final currentText = formatQuantityWithUnit(currentStockScaled, scale, unit);
    final requiredText = formatQuantityWithUnit(
      requiredDoseScaled,
      scale,
      unit,
    );
    return 'Không đủ thuốc "$medicineName" trong kho (còn $currentText, cần $requiredText).';
  }
}

// Lỗi ném ra nếu đơn vị hoặc hệ số quy đổi của log không còn khớp với cấu hình thuốc hiện tại
class IncompatibleLogUnitException implements Exception {
  final String message;
  const IncompatibleLogUnitException([
    this.message =
        'Đơn vị tính của nhật ký không khớp với cấu hình thuốc hiện tại.',
  ]);

  @override
  String toString() => message;
}

// Đổi lỗi trả về từ PocketBase hoặc lỗi mạng sang thông báo tiếng Việt thân thiện
String parsePocketBaseError(Object error) {
  if (error is InsufficientStockException) return error.toString();
  if (error is IncompatibleLogUnitException) return error.toString();

  if (error is ClientException) {
    // statusCode == 0 thường là chưa bật PocketBase hoặc sai địa chỉ IP/mất mạng
    if (error.statusCode == 0) {
      return 'Không thể kết nối tới máy chủ PocketBase. Hãy kiểm tra server đã chạy và đúng địa chỉ mạng.';
    }
    if (error.statusCode == 400) {
      final raw = error.response.toString().toLowerCase();
      if (raw.contains('failed to authenticate')) {
        return 'Email hoặc mật khẩu không đúng.';
      }
      if (raw.contains('validation_not_unique') || raw.contains('unique')) {
        return 'Dữ liệu bị trùng (email hoặc khung giờ uống đã tồn tại).';
      }
      if (raw.contains('required relation') || raw.contains('cannot delete')) {
        return 'Không thể xóa vĩnh viễn vì thuốc đã phát sinh nhật ký uống.';
      }
      return 'Dữ liệu gửi lên không hợp lệ, vui lòng kiểm tra lại.';
    }
    if (error.statusCode == 401 || error.statusCode == 403) {
      return 'Phiên đăng nhập đã hết hạn hoặc bạn không có quyền thực hiện thao tác này.';
    }
    if (error.statusCode == 404) {
      return 'Không tìm thấy dữ liệu yêu cầu trên máy chủ.';
    }
    return 'Lỗi máy chủ (${error.statusCode}). Vui lòng thử lại.';
  }

  return 'Đã có lỗi xảy ra: $error';
}
