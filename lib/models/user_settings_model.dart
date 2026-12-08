// Chức năng: Mô hình cài đặt cá nhân của người dùng, ánh xạ từ bảng cai_dat_nguoi_dung trên PocketBase

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/pb_schema.dart';

class UserSettingsModel {
  final String id;
  final String userId;
  final bool batAmThanh;
  final bool batRung;
  final String? ngayDongBoCuoi; // YYYY-MM-DD
  final String? muiGio; // Ví dụ: Asia/Ho_Chi_Minh

  const UserSettingsModel({
    required this.id,
    required this.userId,
    required this.batAmThanh,
    required this.batRung,
    this.ngayDongBoCuoi,
    this.muiGio,
  });

  // Đọc bản ghi PocketBase sang UserSettingsModel
  factory UserSettingsModel.fromRecord(RecordModel record) {
    final lastSync = record.getStringValue(CaiDatFields.ngayDongBoCuoi).trim();
    final tz = record.getStringValue(CaiDatFields.muiGio).trim();

    return UserSettingsModel(
      id: record.id,
      userId: record.getStringValue(CaiDatFields.user),
      batAmThanh: record.getBoolValue(CaiDatFields.batAmThanh),
      batRung: record.getBoolValue(CaiDatFields.batRung),
      ngayDongBoCuoi: lastSync.isEmpty ? null : lastSync,
      muiGio: tz.isEmpty ? null : tz,
    );
  }

  // Đóng gói thành JSON (Map) gửi lên PocketBase
  Map<String, dynamic> toJson() {
    return {
      CaiDatFields.user: userId,
      CaiDatFields.batAmThanh: batAmThanh,
      CaiDatFields.batRung: batRung,
      CaiDatFields.ngayDongBoCuoi: ngayDongBoCuoi ?? '',
      CaiDatFields.muiGio: muiGio ?? '',
    };
  }

  UserSettingsModel copyWith({
    bool? batAmThanh,
    bool? batRung,
    String? ngayDongBoCuoi,
    String? muiGio,
  }) {
    return UserSettingsModel(
      id: id,
      userId: userId,
      batAmThanh: batAmThanh ?? this.batAmThanh,
      batRung: batRung ?? this.batRung,
      ngayDongBoCuoi: ngayDongBoCuoi ?? this.ngayDongBoCuoi,
      muiGio: muiGio ?? this.muiGio,
    );
  }
}
