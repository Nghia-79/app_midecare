// Chức năng: Dịch vụ đồng bộ tổng thể (AppSyncService) thực hiện 4 bước: sinh bù nhật ký 60 ngày, quét bỏ lỡ 120 phút, lưu ngày đồng bộ và reconcile báo thức

import '../../models/medication_schedule_model.dart';
import '../../models/medicine_model.dart';
import '../../repositories/appointment_repository.dart';
import '../../repositories/log_repository.dart';
import '../../repositories/medicine_repository.dart';
import '../../repositories/schedule_repository.dart';
import '../../repositories/settings_repository.dart';
import '../constants/app_constants.dart';
import '../network/pocketbase_service.dart';
import '../notifications/local_notification_service.dart';
import '../utils/date_time_utils.dart';

class AppSyncService {
  final MedicineRepository _medicineRepo;
  final ScheduleRepository _scheduleRepo;
  final LogRepository _logRepo;
  final AppointmentRepository _appointmentRepo;
  final SettingsRepository _settingsRepo;
  final LocalNotificationService _notificationService;

  // Khóa chống chạy đè khi nhiều nơi gọi sync() cùng lúc (mở app + đổi tab + resumed)
  bool _isSyncing = false;

  AppSyncService({
    MedicineRepository? medicineRepo,
    ScheduleRepository? scheduleRepo,
    LogRepository? logRepo,
    AppointmentRepository? appointmentRepo,
    SettingsRepository? settingsRepo,
    LocalNotificationService? notificationService,
  })  : _medicineRepo = medicineRepo ?? MedicineRepository(),
        _scheduleRepo = scheduleRepo ?? ScheduleRepository(),
        _logRepo = logRepo ?? LogRepository(),
        _appointmentRepo = appointmentRepo ?? AppointmentRepository(),
        _settingsRepo = settingsRepo ?? SettingsRepository(),
        _notificationService =
            notificationService ?? LocalNotificationService.instance;

  bool get isSyncing => _isSyncing;

  // Điểm vào duy nhất để đồng bộ ứng dụng với thời gian thực tế (Mục 4.4 đặc tả)
  // reason dùng để ghi nhận lý do gọi (vd: 'startup', 'resumed', 'add_medicine', 'tab_open')
  Future<void> sync(String reason) async {
    if (_isSyncing) return;
    if (!PocketBaseService.instance.isAuthenticated) return;

    _isSyncing = true;
    try {
      final now = DateTime.now();
      final today = DateTimeUtils.dateOnly(now);
      final todayStr = DateTimeUtils.formatDate(today);

      // Tải song song dữ liệu cần thiết: cài đặt, thuốc đang dùng, khung giờ đang chạy và lịch hẹn chưa xong
      final settings = await _settingsRepo.getOrCreateSettings();
      final activeMedicines =
          await _medicineRepo.getAllMedicines(isActive: true);
      final activeSchedules = await _scheduleRepo.getAllActiveSchedules();
      final pendingAppointments =
          await _appointmentRepo.getPendingAppointments();

      // =======================================================================
      // BƯỚC 1: Sinh bù nhật ký (Backfill tối đa 60 ngày)
      // =======================================================================
      await _backfillMissingLogs(
        today: today,
        lastSyncedDateStr: settings.ngayDongBoCuoi,
        activeMedicines: activeMedicines,
        activeSchedules: activeSchedules,
      );

      // =======================================================================
      // BƯỚC 2: Chuyển các cữ cho_uong quá hạn 120 phút -> bo_lo
      // =======================================================================
      await _logRepo.markOverduePendingAsMissed(now);

      // =======================================================================
      // BƯỚC 3: Lưu mốc ngày đồng bộ gần nhất & múi giờ vào cai_dat_nguoi_dung
      // =======================================================================
      await _settingsRepo.updateSyncMetadata(
        settingsId: settings.id,
        ngayDongBoCuoi: todayStr,
        muiGio: _notificationService.timezoneName,
      );

      // =======================================================================
      // BƯỚC 4: Reconcile (đồng bộ lại toàn bộ thông báo cục bộ trên Android)
      // =======================================================================
      await _notificationService.reconcile(
        activeMedicines: activeMedicines,
        activeSchedules: activeSchedules,
        pendingAppointments: pendingAppointments,
        soundEnabled: settings.batAmThanh,
        vibrateEnabled: settings.batRung,
      );
    } finally {
      _isSyncing = false;
    }
  }

  // Hàm rút gọn chỉ đồng bộ lại báo thức (dùng khi chỉ sửa lịch tái khám hoặc bật/tắt chuông rung)
  Future<void> reconcileNotificationsOnly() async {
    if (!PocketBaseService.instance.isAuthenticated) return;

    final settings = await _settingsRepo.getOrCreateSettings();
    final activeMedicines =
        await _medicineRepo.getAllMedicines(isActive: true);
    final activeSchedules = await _scheduleRepo.getAllActiveSchedules();
    final pendingAppointments =
        await _appointmentRepo.getPendingAppointments();

    await _notificationService.reconcile(
      activeMedicines: activeMedicines,
      activeSchedules: activeSchedules,
      pendingAppointments: pendingAppointments,
      soundEnabled: settings.batAmThanh,
      vibrateEnabled: settings.batRung,
    );
  }

  // Rà soát khoảng ngày từ max(ngay_bat_dau, ngay_dong_bo_cuoi, hom_nay - 60 ngày) đến hôm nay
  // và tạo mới các cữ còn thiếu với trạng thái cho_uong
  Future<void> _backfillMissingLogs({
    required DateTime today,
    required String? lastSyncedDateStr,
    required List<MedicineModel> activeMedicines,
    required List<MedicationScheduleModel> activeSchedules,
  }) async {
    if (activeMedicines.isEmpty || activeSchedules.isEmpty) return;

    // Giới hạn quét lùi tối đa 60 ngày (kMaxBackfillDays)
    final minAllowedDate = today.subtract(
      const Duration(days: AppConstants.kMaxBackfillDays),
    );
    final lastSyncedDate = DateTimeUtils.parseDate(lastSyncedDateStr);

    // Mốc bắt đầu chung sớm nhất để tải trước 1 lần danh sách log đã có -> giảm số lượng API gọi lên server
    var globalFrom = today;
    final medicineRanges = <String, (DateTime, DateTime)>{};

    for (final med in activeMedicines) {
      final startDate = DateTimeUtils.parseDate(med.ngayBatDau) ?? today;
      final endDate = DateTimeUtils.parseDate(med.ngayKetThuc);

      // Ngày kết thúc quét không vượt quá hôm nay và không vượt quá ngay_ket_thuc của thuốc
      final toDate = (endDate != null && endDate.isBefore(today))
          ? endDate
          : today;

      // Ngày bắt đầu quét = max(start_date, last_synced_date, today - 60 ngày)
      var fromDate = startDate;
      if (lastSyncedDate != null && lastSyncedDate.isAfter(fromDate)) {
        fromDate = lastSyncedDate;
      }
      if (minAllowedDate.isAfter(fromDate)) {
        fromDate = minAllowedDate;
      }

      if (fromDate.isAfter(toDate)) continue;

      medicineRanges[med.id] = (fromDate, toDate);
      if (fromDate.isBefore(globalFrom)) {
        globalFrom = fromDate;
      }
    }

    if (medicineRanges.isEmpty) return;

    // Tải trước các khóa "lichUongId_ngayHen" đã có trong khoảng [globalFrom .. today]
    final existingKeys = await _logRepo.getExistingLogKeysInRange(
      fromDate: DateTimeUtils.formatDate(globalFrom),
      toDate: DateTimeUtils.formatDate(today),
    );

    // Gom các khung giờ theo mã thuốc
    final schedulesByMed = <String, List<MedicationScheduleModel>>{};
    for (final s in activeSchedules) {
      if (!s.dangHoatDong) continue;
      schedulesByMed.putIfAbsent(s.thuocId, () => []).add(s);
    }

    // Duyệt từng thuốc -> từng ngày -> từng khung giờ để sinh bù cữ còn thiếu
    for (final med in activeMedicines) {
      final range = medicineRanges[med.id];
      if (range == null) continue;

      final schedules = schedulesByMed[med.id];
      if (schedules == null || schedules.isEmpty) continue;

      final (fromDate, toDate) = range;

      for (var day = fromDate;
          !day.isAfter(toDate);
          day = day.add(const Duration(days: 1))) {
        final ymd = DateTimeUtils.formatDate(day);

        for (final s in schedules) {
          final key = '${s.id}_$ymd';
          if (existingKeys.contains(key)) continue;

          final scheduledTimeStr = DateTimeUtils.combineDateAndTime(
            ymd,
            s.gioUong,
          );
          final scheduledDt = DateTimeUtils.parseDateTime(scheduledTimeStr);
          final effectiveDt = DateTimeUtils.parseDateTime(s.hieuLucTu);

          // Không sinh log cho những mốc giờ trước thời điểm cữ uống bắt đầu có hiệu lực
          if (scheduledDt != null &&
              effectiveDt != null &&
              scheduledDt.isBefore(effectiveDt)) {
            continue;
          }

          await _logRepo.createPendingLogIfMissing(
            medicineId: med.id,
            scheduleId: s.id,
            ngayHen: ymd,
            thoiGianHen: scheduledTimeStr,
            lieuLuongLuu: s.lieuLuong,
            donViLuu: med.donViTinh,
            heSoQuyDoiLuu: med.heSoQuyDoi,
          );
          existingKeys.add(key);
        }
      }
    }
  }
}
