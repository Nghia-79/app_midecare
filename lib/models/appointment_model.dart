// Chức năng: Mô hình lịch hẹn tái khám, ánh xạ từ bảng lich_hen_tai_kham trên PocketBase

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/pb_schema.dart';
import '../core/utils/date_time_utils.dart';

class AppointmentModel {
  final String id;
  final String userId;
  final String tieuDe;
  final String? bacSiBenhVien;
  final String thoiGianHen; // YYYY-MM-DD HH:mm
  final int nhacTruocGio; // Số giờ nhắc trước (mặc định 24)
  final bool daHoanThanh;
  final String? ghiChu;

  const AppointmentModel({
    required this.id,
    required this.userId,
    required this.tieuDe,
    this.bacSiBenhVien,
    required this.thoiGianHen,
    required this.nhacTruocGio,
    required this.daHoanThanh,
    this.ghiChu,
  });

  // Đổi chuỗi thoiGianHen sang DateTime để so sánh hoặc lập lịch thông báo
  DateTime? get scheduledDateTime => DateTimeUtils.parseDateTime(thoiGianHen);

  // Thời điểm sẽ phát thông báo nhắc tái khám
  DateTime? get reminderDateTime {
    final dt = scheduledDateTime;
    if (dt == null) return null;
    return dt.subtract(Duration(hours: nhacTruocGio));
  }

  // Kiểm tra lịch hẹn có còn sắp tới không (chưa xong và chưa qua giờ hẹn)
  bool get isUpcoming {
    final dt = scheduledDateTime;
    if (daHoanThanh || dt == null) return false;
    return dt.isAfter(DateTime.now());
  }

  // Đọc bản ghi PocketBase sang AppointmentModel
  factory AppointmentModel.fromRecord(RecordModel record) {
    final doc = record.getStringValue(LichHenFields.bacSiBenhVien).trim();
    final note = record.getStringValue(LichHenFields.ghiChu).trim();

    return AppointmentModel(
      id: record.id,
      userId: record.getStringValue(LichHenFields.user),
      tieuDe: record.getStringValue(LichHenFields.tieuDe),
      bacSiBenhVien: doc.isEmpty ? null : doc,
      thoiGianHen: record.getStringValue(LichHenFields.thoiGianHen),
      nhacTruocGio: record.getIntValue(LichHenFields.nhacTruocGio),
      daHoanThanh: record.getBoolValue(LichHenFields.daHoanThanh),
      ghiChu: note.isEmpty ? null : note,
    );
  }

  // Đóng gói thành JSON (Map) gửi lên PocketBase
  Map<String, dynamic> toJson() {
    return {
      LichHenFields.user: userId,
      LichHenFields.tieuDe: tieuDe,
      LichHenFields.bacSiBenhVien: bacSiBenhVien ?? '',
      LichHenFields.thoiGianHen: thoiGianHen,
      LichHenFields.nhacTruocGio: nhacTruocGio,
      LichHenFields.daHoanThanh: daHoanThanh,
      LichHenFields.ghiChu: ghiChu ?? '',
    };
  }

  AppointmentModel copyWith({
    String? tieuDe,
    String? bacSiBenhVien,
    String? thoiGianHen,
    int? nhacTruocGio,
    bool? daHoanThanh,
    String? ghiChu,
  }) {
    return AppointmentModel(
      id: id,
      userId: userId,
      tieuDe: tieuDe ?? this.tieuDe,
      bacSiBenhVien: bacSiBenhVien ?? this.bacSiBenhVien,
      thoiGianHen: thoiGianHen ?? this.thoiGianHen,
      nhacTruocGio: nhacTruocGio ?? this.nhacTruocGio,
      daHoanThanh: daHoanThanh ?? this.daHoanThanh,
      ghiChu: ghiChu ?? this.ghiChu,
    );
  }
}
