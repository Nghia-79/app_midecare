// Chức năng: Cấp phát mã số nguyên (ID 32-bit) cho thông báo Android theo 4 dải không trùng nhau (Mục 6.2 đặc tả)

class NotificationIdAllocator {
  NotificationIdAllocator._();

  // Dải 1: Lịch uống lặp hàng ngày (thuốc uống lâu dài, không có ngay_ket_thuc): 1 .. 999.999
  static const int _dailyMin = 1;
  static const int _dailyRange = 999999;

  // Dải 2: Lịch uống từng ngày theo cửa sổ 14 ngày (thuốc có ngay_ket_thuc): 1.000.000 .. 99.999.999
  static const int _rollingMin = 1000000;
  static const int _rollingRange = 99000000;

  // Dải 3: Lịch hẹn tái khám: 100.000.000 .. 199.999.999
  static const int _appointmentMin = 100000000;
  static const int _appointmentRange = 100000000;

  // Dải 4: Nút "Test chuông 5 giây" trong Cài đặt: cố định 2.000.000.000
  static const int testFiveSecondsId = 2000000000;

  // Tạo ID cố định cho 1 khung giờ lặp hàng ngày (cùng scheduleId luôn ra cùng 1 số)
  static int forDailySchedule(String scheduleId) {
    final hash = _fnv1a32('daily:$scheduleId');
    return _dailyMin + (hash % _dailyRange);
  }

  // Tạo ID cố định cho 1 cữ uống vào 1 ngày cụ thể (YYYY-MM-DD) của thuốc có ngày kết thúc
  static int forRollingOccurrence(String scheduleId, String ymd) {
    final hash = _fnv1a32('rolling:$scheduleId:$ymd');
    return _rollingMin + (hash % _rollingRange);
  }

  // Tạo ID cố định cho 1 lịch hẹn tái khám
  static int forAppointment(String appointmentId) {
    final hash = _fnv1a32('appt:$appointmentId');
    return _appointmentMin + (hash % _appointmentRange);
  }

  // Hàm băm FNV-1a 32-bit ổn định (khác với hashCode của Dart có thể đổi mỗi lần tắt mở app)
  static int _fnv1a32(String input) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff; // Giữ số dương 31-bit an toàn cho Android
    }
    return hash;
  }
}
