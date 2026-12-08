// Chức năng: Lưu các hằng số và quy định chung của app (URL server, mốc 120 phút, 60 ngày, tài khoản demo...)

class AppConstants {
  AppConstants._(); // Chặn không cho khởi tạo class này bằng AppConstants()

  // URL mặc định của PocketBase khi chạy máy ảo Android Emulator
  // Nếu test trên điện thoại thật thì đổi sang IP Wi-Fi máy tính (vd: http://192.168.1.10:8090)
  static const String defaultPocketBaseUrl = 'http://10.0.2.2:8090';

  // Key lưu trong SharedPreferences
  static const String prefAuthKey = 'pb_auth';
  static const String prefBaseUrlKey = 'pb_base_url';

  // Các mốc nghiệp vụ theo đặc tả
  static const int kMissedGraceMinutes = 120; // Quá 120 phút chưa uống -> bỏ lỡ
  static const int kMaxBackfillDays = 60; // Tối đa sinh bù nhật ký 60 ngày
  static const int kRollingWindowDays =
      14; // Đặt lịch báo thức trước 14 ngày nếu có ngày kết thúc

  // Hệ số quy đổi số nguyên để không bị sai số khi dùng số thực (double)
  static const int scaleCountable =
      1; // Thuốc viên/nang/gói: giữ nguyên số nguyên
  static const int scaleLiquid =
      100; // Thuốc nước: nhân 100 (vd: 2.5 ml -> lưu 250)

  // Múi giờ dự phòng nếu không lấy được múi giờ từ máy Android
  static const String defaultTimezone = 'Asia/Ho_Chi_Minh';

  // Tài khoản mẫu cho nút "Đăng nhập nhanh" lúc báo cáo (nhớ tạo sẵn user này trên PocketBase)
  static const String demoEmail = 'demo@medicare.vn';
  static const String demoPassword = 'DemoUser@123';
}
