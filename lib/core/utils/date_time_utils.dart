// Chức năng: Xử lý ngày giờ chuẩn YYYY-MM-DD / HH:mm, kiểm tra quá hạn 120 phút và chia 4 buổi Sáng-Trưa-Chiều-Tối

import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

// 4 buổi trong ngày dùng để gom nhóm trên màn hình Lịch uống hôm nay
enum DaySession {
  sang('Sáng'),
  trua('Trưa'),
  chieu('Chiều'),
  toi('Tối');

  final String label;
  const DaySession(this.label);
}

// Các hàm xử lý ngày giờ dùng chung trong app
class DateTimeUtils {
  DateTimeUtils._();

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFmt = DateFormat('HH:mm');
  static final DateFormat _dateTimeFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _displayDateFmt = DateFormat('dd/MM/yyyy');

  // Đổi DateTime sang chuỗi chuẩn lưu PocketBase
  static String formatDate(DateTime dt) => _dateFmt.format(dt);
  static String formatTime(DateTime dt) => _timeFmt.format(dt);
  static String formatDateTime(DateTime dt) => _dateTimeFmt.format(dt);

  // Hiện ngày kiểu Việt Nam (vd: "2026-12-08" -> "08/12/2026")
  static String formatDisplayDate(String ymd) {
    final dt = parseDate(ymd);
    if (dt == null) return ymd;
    return _displayDateFmt.format(dt);
  }

  // Ghép ngày và giờ thành chuỗi "YYYY-MM-DD HH:mm"
  static String combineDateAndTime(String ymd, String hhmm) => '$ymd $hhmm';

  // Đọc chuỗi "YYYY-MM-DD" thành DateTime (00:00:00)
  static DateTime? parseDate(String? ymd) {
    if (ymd == null || ymd.trim().isEmpty) return null;
    try {
      return _dateFmt.parseStrict(ymd.trim());
    } catch (_) {
      return null;
    }
  }

  // Đọc chuỗi "YYYY-MM-DD HH:mm" thành DateTime
  static DateTime? parseDateTime(String? ymdHm) {
    if (ymdHm == null || ymdHm.trim().isEmpty) return null;
    try {
      return _dateTimeFmt.parseStrict(ymdHm.trim());
    } catch (_) {
      return null;
    }
  }

  // Lấy ngày hôm nay ở mức 00:00:00 (bỏ giờ phút giây để so sánh ngày)
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  // Kiểm tra cữ uống đã quá hạn 120 phút kể từ thời gian hẹn hay chưa
  static bool isPastMissedGrace(String scheduledTimeStr, [DateTime? now]) {
    final scheduled = parseDateTime(scheduledTimeStr);
    if (scheduled == null) return false;
    final current = now ?? DateTime.now();
    final deadline = scheduled.add(
      const Duration(minutes: AppConstants.kMissedGraceMinutes),
    );
    return current.isAfter(deadline);
  }

  // Xác định buổi trong ngày dựa vào giờ "HH:mm"
  static DaySession getSessionFromTime(String hhmm) {
    final parts = hhmm.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 8) : 8;
    if (hour >= 5 && hour < 11) return DaySession.sang;
    if (hour >= 11 && hour < 14) return DaySession.trua;
    if (hour >= 14 && hour < 18) return DaySession.chieu;
    return DaySession.toi;
  }
}
