// Chức năng: Gọi API PocketBase cho bảng lich_uong_thuoc (CRUD khung giờ uống, xóa mềm giữ lịch sử và bật/tắt theo thuốc)

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../core/utils/date_time_utils.dart';
import '../models/medication_schedule_model.dart';

class ScheduleRepository {
  PocketBase get _pb => PocketBaseService.instance.client;

  // Lấy id user đang đăng nhập
  String _requireUserId() {
    final userId = PocketBaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError('Bạn cần đăng nhập trước khi thao tác với lịch uống.');
    }
    return userId;
  }

  // Kiểm tra định dạng giờ HH:mm hợp lệ từ 00:00 đến 23:59
  bool _isValidTimeOfDay(String hhmm) {
    return RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(hhmm.trim());
  }

  // Lấy danh sách khung giờ uống của 1 thuốc cụ thể, sắp theo giờ tăng dần (08:00 -> 20:00)
  Future<List<MedicationScheduleModel>> getSchedulesByMedicine(
    String medicineId, {
    bool onlyActive = true,
  }) async {
    final userId = _requireUserId();
    final filterParts = <String>[
      '${LichUongFields.user} = "$userId"',
      '${LichUongFields.thuoc} = "$medicineId"',
    ];
    if (onlyActive) {
      filterParts.add('${LichUongFields.dangHoatDong} = true');
    }

    final records = await _pb
        .collection(PbCollections.lichUongThuoc)
        .getFullList(
          filter: filterParts.join(' && '),
          sort: LichUongFields.gioUong,
        );

    return records.map(MedicationScheduleModel.fromRecord).toList();
  }

  // Lấy toàn bộ khung giờ đang chạy của user (dùng cho AppSyncService và LocalNotificationService)
  Future<List<MedicationScheduleModel>> getAllActiveSchedules() async {
    final userId = _requireUserId();
    final records = await _pb
        .collection(PbCollections.lichUongThuoc)
        .getFullList(
          filter:
              '${LichUongFields.user} = "$userId" && ${LichUongFields.dangHoatDong} = true',
          sort: LichUongFields.gioUong,
        );

    return records.map(MedicationScheduleModel.fromRecord).toList();
  }

  // Tạo thêm 1 khung giờ uống mới cho thuốc
  Future<MedicationScheduleModel> createSchedule({
    required String medicineId,
    required String gioUong,
    required int lieuLuong,
    String? hieuLucTu,
  }) async {
    final userId = _requireUserId();
    final cleanTime = gioUong.trim();

    if (!_isValidTimeOfDay(cleanTime)) {
      throw ArgumentError(
        'Giờ uống phải đúng định dạng HH:mm (00:00 - 23:59).',
      );
    }
    if (lieuLuong <= 0) {
      throw ArgumentError('Liều uống mỗi lần phải lớn hơn 0.');
    }

    final effectiveFrom = (hieuLucTu != null && hieuLucTu.trim().isNotEmpty)
        ? hieuLucTu.trim()
        : DateTimeUtils.formatDateTime(DateTime.now());

    // Unique Index ux_lich_uong_dang_chay trên PocketBase sẽ tự chặn nếu tạo trùng giờ đang chạy
    final record = await _pb
        .collection(PbCollections.lichUongThuoc)
        .create(
          body: {
            LichUongFields.user: userId,
            LichUongFields.thuoc: medicineId,
            LichUongFields.gioUong: cleanTime,
            LichUongFields.lieuLuong: lieuLuong,
            LichUongFields.dangHoatDong: true,
            LichUongFields.hieuLucTu: effectiveFrom,
            LichUongFields.thoiDiemXoa: '',
          },
        );

    return MedicationScheduleModel.fromRecord(record);
  }

  // Sửa giờ uống hoặc liều uống của 1 cữ đang có
  Future<MedicationScheduleModel> updateSchedule({
    required String scheduleId,
    required String gioUong,
    required int lieuLuong,
  }) async {
    final cleanTime = gioUong.trim();
    if (!_isValidTimeOfDay(cleanTime)) {
      throw ArgumentError(
        'Giờ uống phải đúng định dạng HH:mm (00:00 - 23:59).',
      );
    }
    if (lieuLuong <= 0) {
      throw ArgumentError('Liều uống mỗi lần phải lớn hơn 0.');
    }

    final record = await _pb
        .collection(PbCollections.lichUongThuoc)
        .update(
          scheduleId,
          body: {
            LichUongFields.gioUong: cleanTime,
            LichUongFields.lieuLuong: lieuLuong,
          },
        );

    return MedicationScheduleModel.fromRecord(record);
  }

  // Xóa mềm 1 cữ uống riêng: tắt dang_hoat_dong và ghi lại thoi_diem_xoa để giữ lịch sử cũ
  Future<void> removeSchedule(String scheduleId) async {
    final nowStr = DateTimeUtils.formatDateTime(DateTime.now());
    await _pb
        .collection(PbCollections.lichUongThuoc)
        .update(
          scheduleId,
          body: {
            LichUongFields.dangHoatDong: false,
            LichUongFields.thoiDiemXoa: nowStr,
          },
        );
  }

  // Tắt hoặc bật lại các khung giờ khi người dùng Ngưng / Kích hoạt lại cả loại thuốc
  Future<void> setSchedulesActiveForMedicine({
    required String medicineId,
    required bool isActive,
    String? effectiveFromAt,
  }) async {
    final schedules = await getSchedulesByMedicine(
      medicineId,
      onlyActive: false,
    );

    final effectiveFrom =
        (effectiveFromAt != null && effectiveFromAt.trim().isNotEmpty)
        ? effectiveFromAt.trim()
        : DateTimeUtils.formatDateTime(DateTime.now());

    for (final s in schedules) {
      // Nếu kích hoạt lại thuốc thì bỏ qua những cữ đã bị người dùng xóa riêng trước đó
      if (isActive && s.thoiDiemXoa != null) continue;
      if (s.dangHoatDong == isActive) continue;

      final body = <String, dynamic>{LichUongFields.dangHoatDong: isActive};
      if (isActive) {
        body[LichUongFields.hieuLucTu] = effectiveFrom;
      }

      await _pb
          .collection(PbCollections.lichUongThuoc)
          .update(s.id, body: body);
    }
  }
}
