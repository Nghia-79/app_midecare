// Chức năng: Dịch vụ thông báo nhắc uống thuốc & tái khám cục bộ trên Android (offline, múi giờ, nút test 5s, reconcile báo thức)

import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../models/appointment_model.dart';
import '../../models/medication_schedule_model.dart';
import '../../models/medicine_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../utils/date_time_utils.dart';
import '../utils/quantity_formatter.dart';
import 'notification_id_allocator.dart';

// Thông tin 1 thông báo cần được lên lịch trên máy Android
class _DesiredNotification {
  final int id;
  final String title;
  final String body;
  final tz.TZDateTime scheduledAt;
  final DateTimeComponents? repeatComponents; // DateTimeComponents.time nếu lặp hàng ngày
  final String payload; // Đường dẫn mở khi bấm thông báo (vd: '/schedule')

  const _DesiredNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    this.repeatComponents,
    required this.payload,
  });
}

class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _notificationsGranted = true;
  String _timezoneName = AppConstants.defaultTimezone;

  // Lưu route nếu người dùng bấm vào thông báo khi app đang tắt hẳn
  String? _pendingLaunchRoute;

  // Callback móc vào GoRouter ở main.dart để bấm thông báo mở thẳng '/schedule' hoặc '/appointments'
  void Function(String route)? onNotificationTapRoute;

  String get timezoneName => _timezoneName;
  bool get notificationsGranted => _notificationsGranted;

  // Lấy và xóa route chờ mở lúc khởi động app từ thông báo
  String? consumePendingLaunchRoute() {
    final route = _pendingLaunchRoute;
    _pendingLaunchRoute = null;
    return route;
  }

  // Khởi tạo múi giờ và plugin thông báo (gọi 1 lần trong main.dart)
  Future<void> init() async {
    if (_initialized) return;

    // 1. Nạp cơ sở dữ liệu múi giờ và đặt múi giờ thực tế của thiết bị (mặc định Asia/Ho_Chi_Minh)
    tz_data.initializeTimeZones();
    try {
      final deviceTzInfo = await FlutterTimezone.getLocalTimezone();
      final deviceTz = deviceTzInfo.identifier;
      tz.setLocalLocation(tz.getLocation(deviceTz));
      _timezoneName = deviceTz;
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(AppConstants.defaultTimezone));
      _timezoneName = AppConstants.defaultTimezone;
    }

    // 2. Cấu hình icon thông báo MediCare (không dùng logo Flutter mặc định) và lắng nghe sự kiện bấm thông báo
    const androidInit = AndroidInitializationSettings(
      '@drawable/ic_stat_medicare',
    );
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          onNotificationTapRoute?.call(payload);
        }
      },
    );

    // 3. Kiểm tra xem app có được mở lên bằng cách bấm vào thông báo lúc đang tắt không
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final payload = launchDetails?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        _pendingLaunchRoute = payload;
      }
    }

    _initialized = true;
  }

  // Xin quyền thông báo (Android 13+) và quyền báo thức chính xác (Android 12+)
  Future<bool> requestPermissions() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return true;

    final granted = await androidPlugin.requestNotificationsPermission();
    _notificationsGranted = granted ?? true;

    // Xin quyền đặt báo thức chính xác; nếu người dùng từ chối vẫn tự fallback sang inexact
    await androidPlugin.requestExactAlarmsPermission();
    return _notificationsGranted;
  }

  // Kiểm tra máy có đang cho phép đặt Exact Alarm không (Android 12+)
  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidPlugin?.canScheduleExactNotifications() ?? false;
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  // Tạo cấu hình NotificationDetails theo đúng tùy chọn bật/tắt chuông và rung
  // Lưu ý Android 8+: mỗi tổ hợp (âm thanh, rung) dùng 1 channelId riêng để đổi cài đặt ăn liền
  NotificationDetails _buildNotificationDetails({
    required bool soundEnabled,
    required bool vibrateEnabled,
    required bool isAppointment,
  }) {
    final soundBit = soundEnabled ? '1' : '0';
    final vibBit = vibrateEnabled ? '1' : '0';
    final prefix = isAppointment ? 'medicare_appt' : 'medicare_med';
    final channelId = '${prefix}_s${soundBit}_v$vibBit';
    final channelName = isAppointment
        ? 'Nhắc lịch hẹn tái khám'
        : 'Nhắc giờ uống thuốc';

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: isAppointment
            ? 'Thông báo nhắc lịch hẹn khám bệnh sắp tới'
            : 'Thông báo nhắc uống thuốc đúng giờ ngay cả khi không có mạng',
        icon: '@drawable/ic_stat_medicare',
        color: AppColors.primary,
        importance: Importance.max,
        priority: Priority.high,
        playSound: soundEnabled,
        enableVibration: vibrateEnabled,
        // Rung 2 nhịp rõ ràng nếu bật rung
        vibrationPattern:
            vibrateEnabled ? Int64List.fromList([0, 400, 200, 400]) : null,
      ),
    );
  }

  // Nút "Test chuông 5 giây" trong màn hình Cài đặt (Checklist Mục 7.4)
  Future<void> scheduleTestInFiveSeconds({
    bool soundEnabled = true,
    bool vibrateEnabled = true,
  }) async {
    await init();
    await requestPermissions();

    final mode = await _resolveScheduleMode();
    final fireAt = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));

    await _plugin.zonedSchedule(
      NotificationIdAllocator.testFiveSecondsId,
      'MediCare – Kiểm tra thông báo',
      'Chuông và rung nhắc uống thuốc hoạt động bình thường!',
      fireAt,
      _buildNotificationDetails(
        soundEnabled: soundEnabled,
        vibrateEnabled: vibrateEnabled,
        isAppointment: false,
      ),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: '/schedule',
    );
  }

  // Cơ chế Reconcile (Mục 6.3 đặc tả): đồng bộ 100% báo thức trên máy với dữ liệu mới nhất từ PocketBase
  // Hủy hết báo thức của thuốc đã ngưng/đã xóa, và đặt bổ sung cho lịch uống & lịch tái khám đang chạy
  Future<void> reconcile({
    required List<MedicineModel> activeMedicines,
    required List<MedicationScheduleModel> activeSchedules,
    required List<AppointmentModel> pendingAppointments,
    required bool soundEnabled,
    required bool vibrateEnabled,
  }) async {
    await init();

    final now = tz.TZDateTime.now(tz.local);
    final todayDate = DateTimeUtils.dateOnly(DateTime.now());
    final activeMedById = {for (final m in activeMedicines) m.id: m};
    final desired = <int, _DesiredNotification>{};

    // 1. Tính danh sách thông báo mong muốn cho các khung giờ uống đang hoạt động
    for (final schedule in activeSchedules) {
      if (!schedule.dangHoatDong) continue;
      final medicine = activeMedById[schedule.thuocId];
      if (medicine == null || !medicine.dangHoatDong) continue;

      final timeParts = schedule.gioUong.split(':');
      if (timeParts.length != 2) continue;
      final hour = int.tryParse(timeParts[0]);
      final minute = int.tryParse(timeParts[1]);
      if (hour == null || minute == null) continue;

      // Định dạng liều bằng hàm số nguyên tuyệt đối chính xác (vd: "Uống 2 viên" hoặc "Uống 2.5 ml")
      final doseText = formatQuantityWithUnit(
        schedule.lieuLuong,
        medicine.heSoQuyDoi,
        medicine.donViTinh,
      );
      final title = 'Đến giờ uống ${medicine.tenThuoc}';
      final body =
          (medicine.huongDan != null && medicine.huongDan!.trim().isNotEmpty)
              ? 'Uống $doseText • ${medicine.huongDan}'
              : 'Uống $doseText';

      // Trường hợp A: Thuốc uống lâu dài (không có ngay_ket_thuc) -> đặt 1 báo thức lặp hàng ngày
      if (medicine.ngayKetThuc == null || medicine.ngayKetThuc!.isEmpty) {
        final id = NotificationIdAllocator.forDailySchedule(schedule.id);
        var nextTime = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        );
        // Nếu giờ hôm nay đã trôi qua thì mốc kích hoạt đầu tiên là ngày mai
        if (!nextTime.isAfter(now)) {
          nextTime = nextTime.add(const Duration(days: 1));
        }

        desired[id] = _DesiredNotification(
          id: id,
          title: title,
          body: body,
          scheduledAt: nextTime,
          repeatComponents: DateTimeComponents.time,
          payload: '/schedule',
        );
      } else {
        // Trường hợp B: Thuốc có ngay_ket_thuc -> đặt các báo thức từng ngày trong cửa sổ 14 ngày
        final startDate =
            DateTimeUtils.parseDate(medicine.ngayBatDau) ?? todayDate;
        final endDate = DateTimeUtils.parseDate(medicine.ngayKetThuc);
        if (endDate == null || endDate.isBefore(todayDate)) continue;

        final windowEnd = todayDate.add(
          const Duration(days: AppConstants.kRollingWindowDays - 1),
        );
        final lastDay = endDate.isBefore(windowEnd) ? endDate : windowEnd;
        final firstDay =
            startDate.isAfter(todayDate) ? startDate : todayDate;

        for (var day = firstDay;
            !day.isAfter(lastDay);
            day = day.add(const Duration(days: 1))) {
          final fireAt = tz.TZDateTime(
            tz.local,
            day.year,
            day.month,
            day.day,
            hour,
            minute,
          );
          if (!fireAt.isAfter(now)) continue;

          final ymd = DateTimeUtils.formatDate(day);
          final id = NotificationIdAllocator.forRollingOccurrence(
            schedule.id,
            ymd,
          );
          desired[id] = _DesiredNotification(
            id: id,
            title: title,
            body: body,
            scheduledAt: fireAt,
            repeatComponents: null,
            payload: '/schedule',
          );
        }
      }
    }

    // 2. Tính danh sách thông báo cho các lịch hẹn tái khám chưa hoàn thành
    for (final appt in pendingAppointments) {
      if (appt.daHoanThanh) continue;
      final reminderDt = appt.reminderDateTime;
      if (reminderDt == null) continue;

      final fireAt = tz.TZDateTime.from(reminderDt, tz.local);
      if (!fireAt.isAfter(now)) continue;

      final id = NotificationIdAllocator.forAppointment(appt.id);
      final location =
          (appt.bacSiBenhVien != null && appt.bacSiBenhVien!.isNotEmpty)
              ? ' tại ${appt.bacSiBenhVien}'
              : '';
      desired[id] = _DesiredNotification(
        id: id,
        title: 'Nhắc lịch tái khám: ${appt.tieuDe}',
        body: 'Thời gian: ${appt.thoiGianHen}$location',
        scheduledAt: fireAt,
        repeatComponents: null,
        payload: '/appointments',
      );
    }

    // 3. Đọc danh sách thông báo đang chờ trên máy -> hủy mọi ID thừa hoặc thuộc thuốc đã ngưng
    final pendingRequests = await _plugin.pendingNotificationRequests();
    for (final req in pendingRequests) {
      if (req.id == NotificationIdAllocator.testFiveSecondsId) continue;
      if (!desired.containsKey(req.id)) {
        await _plugin.cancel(req.id);
      }
    }

    // 4. Lập lịch / cập nhật tất cả thông báo trong danh sách mong muốn
    final mode = await _resolveScheduleMode();
    for (final item in desired.values) {
      final isAppt = item.payload == '/appointments';
      await _plugin.zonedSchedule(
        item.id,
        item.title,
        item.body,
        item.scheduledAt,
        _buildNotificationDetails(
          soundEnabled: soundEnabled,
          vibrateEnabled: vibrateEnabled,
          isAppointment: isAppt,
        ),
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: item.repeatComponents,
        payload: item.payload,
      );
    }
  }

  // Hủy toàn bộ thông báo đang chờ (gọi khi người dùng Đăng xuất)
  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }
}
