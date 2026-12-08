// Chức năng: Mô hình dữ liệu khung giờ uống thuốc, ánh xạ từ bảng lich_uong_thuoc trên PocketBase

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/pb_schema.dart';

class MedicationScheduleModel {
  final String id;
  final String userId;
  final String thuocId;
  final String gioUong; // Dạng HH:mm (vd: 08:00, 20:30)
  final int lieuLuong; // Đã nhân hệ số quy đổi của thuốc
  final bool dangHoatDong;
  final String hieuLucTu; // YYYY-MM-DD HH:mm - mốc sớm nhất được sinh nhật ký
  final String? thoiDiemXoa; // YYYY-MM-DD HH:mm - khác null nếu cữ bị xóa riêng

  const MedicationScheduleModel({
    required this.id,
    required this.userId,
    required this.thuocId,
    required this.gioUong,
    required this.lieuLuong,
    required this.dangHoatDong,
    required this.hieuLucTu,
    this.thoiDiemXoa,
  });

  // Đọc bản ghi PocketBase sang MedicationScheduleModel
  factory MedicationScheduleModel.fromRecord(RecordModel record) {
    final removed = record.getStringValue(LichUongFields.thoiDiemXoa).trim();
    return MedicationScheduleModel(
      id: record.id,
      userId: record.getStringValue(LichUongFields.user),
      thuocId: record.getStringValue(LichUongFields.thuoc),
      gioUong: record.getStringValue(LichUongFields.gioUong),
      lieuLuong: record.getIntValue(LichUongFields.lieuLuong),
      dangHoatDong: record.getBoolValue(LichUongFields.dangHoatDong),
      hieuLucTu: record.getStringValue(LichUongFields.hieuLucTu),
      thoiDiemXoa: removed.isEmpty ? null : removed,
    );
  }

  // Đóng gói dữ liệu thành JSON (Map) gửi lên PocketBase
  Map<String, dynamic> toJson() {
    return {
      LichUongFields.user: userId,
      LichUongFields.thuoc: thuocId,
      LichUongFields.gioUong: gioUong,
      LichUongFields.lieuLuong: lieuLuong,
      LichUongFields.dangHoatDong: dangHoatDong,
      LichUongFields.hieuLucTu: hieuLucTu,
      LichUongFields.thoiDiemXoa: thoiDiemXoa ?? '',
    };
  }

  MedicationScheduleModel copyWith({
    String? gioUong,
    int? lieuLuong,
    bool? dangHoatDong,
    String? hieuLucTu,
    String? thoiDiemXoa,
  }) {
    return MedicationScheduleModel(
      id: id,
      userId: userId,
      thuocId: thuocId,
      gioUong: gioUong ?? this.gioUong,
      lieuLuong: lieuLuong ?? this.lieuLuong,
      dangHoatDong: dangHoatDong ?? this.dangHoatDong,
      hieuLucTu: hieuLucTu ?? this.hieuLucTu,
      thoiDiemXoa: thoiDiemXoa ?? this.thoiDiemXoa,
    );
  }
}
