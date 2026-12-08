// Chức năng: Mô hình nhật ký uống thuốc (4 trạng thái), ánh xạ từ bảng nhat_ky_uong_thuoc trên PocketBase

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/pb_schema.dart';
import '../core/utils/quantity_formatter.dart';
import 'medicine_model.dart';

// 4 trạng thái chuẩn của một cữ uống thuốc
enum LogStatus {
  choUong(TrangThaiLogValues.choUong, 'Chờ uống'),
  daUong(TrangThaiLogValues.daUong, 'Đã uống'),
  boLo(TrangThaiLogValues.boLo, 'Bỏ lỡ'),
  boQua(TrangThaiLogValues.boQua, 'Bỏ qua');

  final String value; // Chuỗi lưu trên PocketBase
  final String label; // Nhãn tiếng Việt hiện lên màn hình
  const LogStatus(this.value, this.label);

  // Chuyển chuỗi từ PocketBase sang enum LogStatus
  static LogStatus fromValue(String raw) {
    return LogStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => LogStatus.choUong,
    );
  }
}

class MedicationLogModel {
  final String id;
  final String userId;
  final String thuocId;
  final String lichUongId;
  final String ngayHen; // YYYY-MM-DD
  final String thoiGianHen; // YYYY-MM-DD HH:mm
  final String? thoiGianDaUong; // ISO 8601 (null nếu chưa uống)
  final int lieuLuongLuu; // Snapshot liều lúc sinh log
  final String donViLuu; // Snapshot đơn vị lúc sinh log
  final int heSoQuyDoiLuu; // Snapshot hệ số (1 hoặc 100)
  final LogStatus trangThai;
  final String? ghiChu;

  // Thông tin thuốc đi kèm nếu truy vấn PocketBase có dùng expand: 'thuoc'
  final MedicineModel? medicine;

  const MedicationLogModel({
    required this.id,
    required this.userId,
    required this.thuocId,
    required this.lichUongId,
    required this.ngayHen,
    required this.thoiGianHen,
    this.thoiGianDaUong,
    required this.lieuLuongLuu,
    required this.donViLuu,
    required this.heSoQuyDoiLuu,
    required this.trangThai,
    this.ghiChu,
    this.medicine,
  });

  // Tách phần giờ HH:mm từ chuỗi "YYYY-MM-DD HH:mm" để hiện gọn lên thẻ lịch uống
  String get gioHen {
    final parts = thoiGianHen.split(' ');
    return parts.length >= 2 ? parts[1] : thoiGianHen;
  }

  // Chuỗi liều lượng theo snapshot, ví dụ: "2 viên" hoặc "2.5 ml"
  String get doseDisplayText =>
      formatQuantityWithUnit(lieuLuongLuu, heSoQuyDoiLuu, donViLuu);

  // Đọc bản ghi PocketBase sang MedicationLogModel
  factory MedicationLogModel.fromRecord(RecordModel record) {
    final takenRaw = record.getStringValue(NhatKyFields.thoiGianDaUong).trim();
    final noteRaw = record.getStringValue(NhatKyFields.ghiChu).trim();
    final scale = record.getIntValue(NhatKyFields.heSoQuyDoiLuu);

    // Nếu câu query có expand 'thuoc' thì lấy luôn MedicineModel khỏi cần gọi thêm API
    MedicineModel? expandedMedicine;
    final expandedRec = record.get<RecordModel?>('expand.${NhatKyFields.thuoc}');
    if (expandedRec != null && expandedRec.id.isNotEmpty) {
      expandedMedicine = MedicineModel.fromRecord(expandedRec);
    }

    return MedicationLogModel(
      id: record.id,
      userId: record.getStringValue(NhatKyFields.user),
      thuocId: record.getStringValue(NhatKyFields.thuoc),
      lichUongId: record.getStringValue(NhatKyFields.lichUong),
      ngayHen: record.getStringValue(NhatKyFields.ngayHen),
      thoiGianHen: record.getStringValue(NhatKyFields.thoiGianHen),
      thoiGianDaUong: takenRaw.isEmpty ? null : takenRaw,
      lieuLuongLuu: record.getIntValue(NhatKyFields.lieuLuongLuu),
      donViLuu: record.getStringValue(NhatKyFields.donViLuu),
      heSoQuyDoiLuu: scale == AppConstants.scaleLiquid
          ? AppConstants.scaleLiquid
          : AppConstants.scaleCountable,
      trangThai: LogStatus.fromValue(
        record.getStringValue(NhatKyFields.trangThai),
      ),
      ghiChu: noteRaw.isEmpty ? null : noteRaw,
      medicine: expandedMedicine,
    );
  }

  // Đóng gói thành JSON (Map) gửi lên PocketBase khi sinh nhật ký mới
  Map<String, dynamic> toJson() {
    return {
      NhatKyFields.user: userId,
      NhatKyFields.thuoc: thuocId,
      NhatKyFields.lichUong: lichUongId,
      NhatKyFields.ngayHen: ngayHen,
      NhatKyFields.thoiGianHen: thoiGianHen,
      NhatKyFields.thoiGianDaUong: thoiGianDaUong ?? '',
      NhatKyFields.lieuLuongLuu: lieuLuongLuu,
      NhatKyFields.donViLuu: donViLuu,
      NhatKyFields.heSoQuyDoiLuu: heSoQuyDoiLuu,
      NhatKyFields.trangThai: trangThai.value,
      NhatKyFields.ghiChu: ghiChu ?? '',
    };
  }
}
