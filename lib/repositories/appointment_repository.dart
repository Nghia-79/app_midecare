// Chức năng: Gọi API PocketBase cho bảng lich_hen_tai_kham (CRUD lịch hẹn tái khám và đánh dấu hoàn thành)

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../models/appointment_model.dart';

class AppointmentRepository {
  PocketBase get _pb => PocketBaseService.instance.client;

  // Lấy id user đang đăng nhập
  String _requireUserId() {
    final userId = PocketBaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError(
        'Bạn cần đăng nhập trước khi thao tác với lịch tái khám.',
      );
    }
    return userId;
  }

  // Lấy toàn bộ lịch hẹn của user hiện tại, sắp theo thời gian hẹn tăng dần
  Future<List<AppointmentModel>> getAllAppointments() async {
    final userId = _requireUserId();
    final records = await _pb
        .collection(PbCollections.lichHenTaiKham)
        .getFullList(
          filter: '${LichHenFields.user} = "$userId"',
          sort: LichHenFields.thoiGianHen,
        );

    return records.map(AppointmentModel.fromRecord).toList();
  }

  // Lấy các lịch hẹn chưa hoàn thành (dùng cho LocalNotificationService đặt chuông nhắc tái khám)
  Future<List<AppointmentModel>> getPendingAppointments() async {
    final userId = _requireUserId();
    final records = await _pb
        .collection(PbCollections.lichHenTaiKham)
        .getFullList(
          filter:
              '${LichHenFields.user} = "$userId" && ${LichHenFields.daHoanThanh} = false',
          sort: LichHenFields.thoiGianHen,
        );

    return records.map(AppointmentModel.fromRecord).toList();
  }

  // Tạo lịch hẹn tái khám mới
  Future<AppointmentModel> createAppointment(
    AppointmentModel appointment,
  ) async {
    final userId = _requireUserId();
    if (appointment.tieuDe.trim().isEmpty) {
      throw ArgumentError('Tiêu đề lịch hẹn không được để trống.');
    }
    if (appointment.nhacTruocGio < 0) {
      throw ArgumentError('Số giờ nhắc trước không được âm.');
    }

    final body = appointment.toJson();
    body[LichHenFields.user] = userId;

    final record = await _pb
        .collection(PbCollections.lichHenTaiKham)
        .create(body: body);
    return AppointmentModel.fromRecord(record);
  }

  // Cập nhật thông tin lịch hẹn
  Future<AppointmentModel> updateAppointment(
    AppointmentModel appointment,
  ) async {
    if (appointment.tieuDe.trim().isEmpty) {
      throw ArgumentError('Tiêu đề lịch hẹn không được để trống.');
    }
    if (appointment.nhacTruocGio < 0) {
      throw ArgumentError('Số giờ nhắc trước không được âm.');
    }

    final record = await _pb
        .collection(PbCollections.lichHenTaiKham)
        .update(appointment.id, body: appointment.toJson());
    return AppointmentModel.fromRecord(record);
  }

  // Đánh dấu đã khám xong hoặc bỏ hoàn thành
  Future<AppointmentModel> setCompleted({
    required String appointmentId,
    required bool isCompleted,
  }) async {
    final record = await _pb
        .collection(PbCollections.lichHenTaiKham)
        .update(appointmentId, body: {LichHenFields.daHoanThanh: isCompleted});
    return AppointmentModel.fromRecord(record);
  }

  // Xóa lịch hẹn tái khám
  Future<void> deleteAppointment(String appointmentId) async {
    await _pb.collection(PbCollections.lichHenTaiKham).delete(appointmentId);
  }
}
