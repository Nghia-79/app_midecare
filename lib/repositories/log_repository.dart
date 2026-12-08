// Chức năng: Gọi API PocketBase cho bảng nhat_ky_uong_thuoc (lấy lịch theo ngày/lịch sử, sinh log, đánh dấu đã uống/bỏ qua/bỏ lỡ, trừ & hoàn kho an toàn)

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../core/utils/app_exceptions.dart';
import '../core/utils/date_time_utils.dart';
import '../models/medication_log_model.dart';
import 'medicine_repository.dart';

class LogRepository {
  final MedicineRepository _medicineRepo;

  LogRepository({MedicineRepository? medicineRepo})
    : _medicineRepo = medicineRepo ?? MedicineRepository();

  PocketBase get _pb => PocketBaseService.instance.client;

  // Lấy id user đang đăng nhập
  String _requireUserId() {
    final userId = PocketBaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError(
        'Bạn cần đăng nhập trước khi thao tác với nhật ký uống.',
      );
    }
    return userId;
  }

  // Lấy tất cả cữ uống của 1 ngày (YYYY-MM-DD), có expand bảng thuoc để hiện luôn tên/màu/icon thuốc
  Future<List<MedicationLogModel>> getLogsByDate(String ymd) async {
    final userId = _requireUserId();
    final records = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getFullList(
          filter:
              '${NhatKyFields.user} = "$userId" && ${NhatKyFields.ngayHen} = "$ymd"',
          sort: NhatKyFields.thoiGianHen,
          expand: NhatKyFields.thuoc,
        );

    return records.map(MedicationLogModel.fromRecord).toList();
  }

  // Lấy danh sách lịch sử uống thuốc theo bộ lọc ngày, trạng thái và thuốc (mới nhất lên đầu)
  Future<List<MedicationLogModel>> getLogsHistory({
    String? fromDate,
    String? toDate,
    LogStatus? status,
    String? medicineId,
  }) async {
    final userId = _requireUserId();
    final filters = <String>['${NhatKyFields.user} = "$userId"'];

    if (fromDate != null && fromDate.trim().isNotEmpty) {
      filters.add('${NhatKyFields.ngayHen} >= "${fromDate.trim()}"');
    }
    if (toDate != null && toDate.trim().isNotEmpty) {
      filters.add('${NhatKyFields.ngayHen} <= "${toDate.trim()}"');
    }
    if (status != null) {
      filters.add('${NhatKyFields.trangThai} = "${status.value}"');
    }
    if (medicineId != null && medicineId.trim().isNotEmpty) {
      filters.add('${NhatKyFields.thuoc} = "${medicineId.trim()}"');
    }

    final records = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getFullList(
          filter: filters.join(' && '),
          sort: '-${NhatKyFields.thoiGianHen}',
          expand: NhatKyFields.thuoc,
        );

    return records.map(MedicationLogModel.fromRecord).toList();
  }

  // Lấy tập khóa "lichUongId_ngayHen" đã tồn tại trong khoảng ngày để AppSyncService sinh bù nhanh, không gọi lặp
  Future<Set<String>> getExistingLogKeysInRange({
    required String fromDate,
    required String toDate,
  }) async {
    final userId = _requireUserId();
    final records = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getFullList(
          filter:
              '${NhatKyFields.user} = "$userId" && '
              '${NhatKyFields.ngayHen} >= "$fromDate" && '
              '${NhatKyFields.ngayHen} <= "$toDate"',
          fields: '${NhatKyFields.lichUong},${NhatKyFields.ngayHen}',
        );

    return records
        .map(
          (r) =>
              '${r.getStringValue(NhatKyFields.lichUong)}_${r.getStringValue(NhatKyFields.ngayHen)}',
        )
        .toSet();
  }

  // Sinh 1 dòng nhật ký trạng thái cho_uong (nếu trùng Unique Index ux_nhat_ky_lich_ngay thì bỏ qua an toàn)
  Future<MedicationLogModel?> createPendingLogIfMissing({
    required String medicineId,
    required String scheduleId,
    required String ngayHen,
    required String thoiGianHen,
    required int lieuLuongLuu,
    required String donViLuu,
    required int heSoQuyDoiLuu,
  }) async {
    final userId = _requireUserId();
    try {
      final record = await _pb
          .collection(PbCollections.nhatKyUongThuoc)
          .create(
            body: {
              NhatKyFields.user: userId,
              NhatKyFields.thuoc: medicineId,
              NhatKyFields.lichUong: scheduleId,
              NhatKyFields.ngayHen: ngayHen,
              NhatKyFields.thoiGianHen: thoiGianHen,
              NhatKyFields.thoiGianDaUong: '',
              NhatKyFields.lieuLuongLuu: lieuLuongLuu,
              NhatKyFields.donViLuu: donViLuu,
              NhatKyFields.heSoQuyDoiLuu: heSoQuyDoiLuu,
              NhatKyFields.trangThai: TrangThaiLogValues.choUong,
              NhatKyFields.ghiChu: '',
            },
            expand: NhatKyFields.thuoc,
          );
      return MedicationLogModel.fromRecord(record);
    } on ClientException catch (e) {
      // Nếu lỗi 400 do đã có sẵn bản ghi (lich_uong + ngay_hen) thì coi như xong, không báo lỗi
      final raw = e.response.toString().toLowerCase();
      if (e.statusCode == 400 &&
          (raw.contains('unique') || raw.contains('validation_not_unique'))) {
        return null;
      }
      rethrow;
    }
  }

  // Quét các cữ đang cho_uong mà đã quá hạn 120 phút -> đổi sang bo_lo (trả về số cữ đã đổi)
  Future<int> markOverduePendingAsMissed([DateTime? now]) async {
    final userId = _requireUserId();
    final current = now ?? DateTime.now();
    // Mốc quá hạn: hiện tại trừ đi 120 phút
    final cutoff = current.subtract(
      const Duration(minutes: AppConstants.kMissedGraceMinutes),
    );
    final cutoffStr = DateTimeUtils.formatDateTime(cutoff);

    final overdueRecords = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getFullList(
          filter:
              '${NhatKyFields.user} = "$userId" && '
              '${NhatKyFields.trangThai} = "${TrangThaiLogValues.choUong}" && '
              '${NhatKyFields.thoiGianHen} < "$cutoffStr"',
        );

    for (final rec in overdueRecords) {
      await _pb
          .collection(PbCollections.nhatKyUongThuoc)
          .update(
            rec.id,
            body: {NhatKyFields.trangThai: TrangThaiLogValues.boLo},
          );
    }

    return overdueRecords.length;
  }

  // Xác nhận "Đã uống" hoặc "Uống muộn" (cho_uong/bo_lo -> da_uong) và trừ tồn kho an toàn (Mục 4.3)
  Future<MedicationLogModel> markAsTaken(String logId, {String? note}) async {
    // Bước 1: Đọc bản ghi nhật ký mới nhất từ PocketBase
    final currentRec = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getOne(logId, expand: NhatKyFields.thuoc);
    final log = MedicationLogModel.fromRecord(currentRec);

    // Chống bấm đúp (Idempotent): nếu đã là da_uong rồi thì trả về luôn, không trừ kho lần 2
    if (log.trangThai == LogStatus.daUong) {
      return log;
    }
    if (log.trangThai != LogStatus.choUong && log.trangThai != LogStatus.boLo) {
      throw StateError(
        'Chỉ được xác nhận đã uống cho cữ đang "Chờ uống" hoặc "Bỏ lỡ".',
      );
    }

    // Bước 2: Đọc thông tin thuốc mới nhất và kiểm tra tương thích đơn vị/hệ số snapshot
    final medicine = await _medicineRepo.getMedicineById(log.thuocId);
    if (medicine.donViTinh != log.donViLuu ||
        medicine.heSoQuyDoi != log.heSoQuyDoiLuu) {
      throw const IncompatibleLogUnitException();
    }

    // Bước 3: Kiểm tra tồn kho đủ cho liều uống hay không (không đủ thì ném lỗi dẫn tới nạp kho)
    if (medicine.soLuongTon < log.lieuLuongLuu) {
      throw InsufficientStockException(
        medicineId: medicine.id,
        medicineName: medicine.tenThuoc,
        currentStockScaled: medicine.soLuongTon,
        requiredDoseScaled: log.lieuLuongLuu,
        scale: log.heSoQuyDoiLuu,
        unit: log.donViLuu,
      );
    }

    // Bước 4: Trừ tồn kho trên bảng thuoc
    await _medicineRepo.adjustStockDelta(
      medicineId: medicine.id,
      deltaScaled: -log.lieuLuongLuu,
    );

    // Bước 5: Cập nhật trạng thái nhật ký sang da_uong và lưu thời điểm uống ISO 8601
    try {
      final body = <String, dynamic>{
        NhatKyFields.trangThai: TrangThaiLogValues.daUong,
        NhatKyFields.thoiGianDaUong: DateTime.now().toIso8601String(),
      };
      if (note != null) {
        body[NhatKyFields.ghiChu] = note.trim();
      }

      final updatedRec = await _pb
          .collection(PbCollections.nhatKyUongThuoc)
          .update(logId, body: body, expand: NhatKyFields.thuoc);

      return MedicationLogModel.fromRecord(updatedRec);
    } catch (e) {
      // Nếu lỡ cập nhật log bị lỗi mạng sau khi đã trừ kho -> hoàn trả kho ngay để không bị mất thuốc
      await _medicineRepo.adjustStockDelta(
        medicineId: medicine.id,
        deltaScaled: log.lieuLuongLuu,
      );
      rethrow;
    }
  }

  // Đánh dấu "Bỏ qua" (cho_uong -> bo_qua), hoàn toàn không trừ tồn kho
  Future<MedicationLogModel> markAsSkipped(String logId, {String? note}) async {
    final currentRec = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getOne(logId, expand: NhatKyFields.thuoc);
    final log = MedicationLogModel.fromRecord(currentRec);

    if (log.trangThai == LogStatus.boQua) return log;
    if (log.trangThai != LogStatus.choUong) {
      throw StateError('Chỉ được bỏ qua các cữ đang ở trạng thái "Chờ uống".');
    }

    final body = <String, dynamic>{
      NhatKyFields.trangThai: TrangThaiLogValues.boQua,
    };
    if (note != null) {
      body[NhatKyFields.ghiChu] = note.trim();
    }

    final updatedRec = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .update(logId, body: body, expand: NhatKyFields.thuoc);

    return MedicationLogModel.fromRecord(updatedRec);
  }

  // Hoàn tác cữ đã uống (hoàn trả tồn kho) hoặc hủy bỏ qua (không đổi kho) theo Mục 4.2 & 4.6
  Future<MedicationLogModel> undoLog(String logId) async {
    final currentRec = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getOne(logId, expand: NhatKyFields.thuoc);
    final log = MedicationLogModel.fromRecord(currentRec);

    if (log.trangThai != LogStatus.daUong && log.trangThai != LogStatus.boQua) {
      return log;
    }

    // Xác định trạng thái trả về: trong 120 phút -> cho_uong, quá 120 phút -> bo_lo
    final targetStatus = DateTimeUtils.isPastMissedGrace(log.thoiGianHen)
        ? TrangThaiLogValues.boLo
        : TrangThaiLogValues.choUong;

    final wasTaken = log.trangThai == LogStatus.daUong;

    // Nếu hoàn tác từ da_uong -> kiểm tra đơn vị rồi cộng trả lại đúng lieu_luong_luu vào kho
    if (wasTaken) {
      final medicine = await _medicineRepo.getMedicineById(log.thuocId);
      if (medicine.donViTinh != log.donViLuu ||
          medicine.heSoQuyDoi != log.heSoQuyDoiLuu) {
        throw const IncompatibleLogUnitException();
      }
      await _medicineRepo.adjustStockDelta(
        medicineId: medicine.id,
        deltaScaled: log.lieuLuongLuu,
      );
    }

    try {
      final updatedRec = await _pb
          .collection(PbCollections.nhatKyUongThuoc)
          .update(
            logId,
            body: {
              NhatKyFields.trangThai: targetStatus,
              NhatKyFields.thoiGianDaUong: '',
            },
            expand: NhatKyFields.thuoc,
          );
      return MedicationLogModel.fromRecord(updatedRec);
    } catch (e) {
      // Nếu hoàn kho rồi mà update log bị lỗi mạng -> trừ lại để không bị cộng thừa kho
      if (wasTaken) {
        await _medicineRepo.adjustStockDelta(
          medicineId: log.thuocId,
          deltaScaled: -log.lieuLuongLuu,
        );
      }
      rethrow;
    }
  }
}
