// Chức năng: Gọi API PocketBase cho bảng cai_dat_nguoi_dung (bật/tắt âm thanh, rung, lưu ngày đồng bộ cuối và múi giờ)

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../models/user_settings_model.dart';

class SettingsRepository {
  PocketBase get _pb => PocketBaseService.instance.client;

  // Lấy id user đang đăng nhập
  String _requireUserId() {
    final userId = PocketBaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError('Bạn cần đăng nhập trước khi truy cập cài đặt.');
    }
    return userId;
  }

  // Lấy bản ghi cài đặt của user; nếu chưa có thì tự tạo 1 dòng mặc định
  Future<UserSettingsModel> getOrCreateSettings() async {
    final userId = _requireUserId();
    final list = await _pb
        .collection(PbCollections.caiDatNguoiDung)
        .getList(
          page: 1,
          perPage: 1,
          filter: '${CaiDatFields.user} = "$userId"',
        );

    if (list.items.isNotEmpty) {
      return UserSettingsModel.fromRecord(list.items.first);
    }

    // Chưa có dòng nào -> tạo mới cấu hình mặc định (bật chuông, bật rung)
    final created = await _pb
        .collection(PbCollections.caiDatNguoiDung)
        .create(
          body: {
            CaiDatFields.user: userId,
            CaiDatFields.batAmThanh: true,
            CaiDatFields.batRung: true,
            CaiDatFields.ngayDongBoCuoi: '',
            CaiDatFields.muiGio: AppConstants.defaultTimezone,
          },
        );
    return UserSettingsModel.fromRecord(created);
  }

  // Cập nhật cài đặt bật/tắt âm thanh và rung
  Future<UserSettingsModel> updateNotificationPrefs({
    required String settingsId,
    required bool batAmThanh,
    required bool batRung,
  }) async {
    final record = await _pb
        .collection(PbCollections.caiDatNguoiDung)
        .update(
          settingsId,
          body: {
            CaiDatFields.batAmThanh: batAmThanh,
            CaiDatFields.batRung: batRung,
          },
        );
    return UserSettingsModel.fromRecord(record);
  }

  // Lưu ngày đồng bộ cuối (YYYY-MM-DD) và múi giờ thiết bị (gọi ở Bước 3 của AppSyncService)
  Future<UserSettingsModel> updateSyncMetadata({
    required String settingsId,
    required String ngayDongBoCuoi,
    String? muiGio,
  }) async {
    final body = <String, dynamic>{CaiDatFields.ngayDongBoCuoi: ngayDongBoCuoi};
    if (muiGio != null && muiGio.trim().isNotEmpty) {
      body[CaiDatFields.muiGio] = muiGio.trim();
    }

    final record = await _pb
        .collection(PbCollections.caiDatNguoiDung)
        .update(settingsId, body: body);
    return UserSettingsModel.fromRecord(record);
  }
}
