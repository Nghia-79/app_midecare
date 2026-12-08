// Chức năng: Gọi API PocketBase cho đăng nhập, đăng ký, đăng nhập tài khoản mẫu, khôi phục phiên và đăng xuất

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../models/user_model.dart';

class AuthRepository {
  PocketBase get _pb => PocketBaseService.instance.client;

  // Đăng nhập bằng email và mật khẩu
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final authData = await _pb
        .collection(PbCollections.users)
        .authWithPassword(email.trim(), password);

    final user = UserModel.fromRecord(authData.record);
    // Đảm bảo tài khoản nào đăng nhập xong cũng có sẵn 1 dòng cài đặt mặc định
    await _ensureUserSettings(user.id);
    return user;
  }

  // Đăng ký tài khoản mới rồi tự động đăng nhập luôn
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _pb.collection(PbCollections.users).create(
      body: {
        UserFields.email: email.trim(),
        UserFields.name: name.trim(),
        'emailVisibility': true,
        'password': password,
        'passwordConfirm': password,
      },
    );

    return login(email: email, password: password);
  }

  // Nút đăng nhập nhanh tài khoản mẫu phục vụ báo cáo
  // Nếu máy chủ mới xóa DB chưa có sẵn tài khoản mẫu thì tự tạo rồi đăng nhập luôn
  Future<UserModel> loginDemo() async {
    try {
      return await login(
        email: AppConstants.demoEmail,
        password: AppConstants.demoPassword,
      );
    } on ClientException catch (e) {
      if (e.statusCode == 400) {
        return register(
          name: 'Tài khoản mẫu',
          email: AppConstants.demoEmail,
          password: AppConstants.demoPassword,
        );
      }
      rethrow;
    }
  }

  // Kiểm tra và khôi phục phiên đăng nhập khi người dùng mở lại app
  Future<UserModel?> restoreSession() async {
    if (!_pb.authStore.isValid) return null;

    try {
      final authData = await _pb.collection(PbCollections.users).authRefresh();
      return UserModel.fromRecord(authData.record);
    } on ClientException catch (e) {
      // Nếu mất mạng / chưa bật server (status 0) thì vẫn giữ phiên cũ đã lưu trong máy
      if (e.statusCode == 0) {
        return PocketBaseService.instance.currentUser;
      }
      // Token hết hạn hoặc không hợp lệ -> xóa phiên để quay về trang đăng nhập
      _pb.authStore.clear();
      return null;
    }
  }

  // Đăng xuất và xóa token khỏi bộ nhớ máy
  Future<void> logout() async {
    _pb.authStore.clear();
  }

  // Tạo sẵn 1 dòng cài đặt mặc định trong bảng cai_dat_nguoi_dung nếu user chưa có
  Future<void> _ensureUserSettings(String userId) async {
    try {
      final list = await _pb
          .collection(PbCollections.caiDatNguoiDung)
          .getList(page: 1, perPage: 1, filter: '${CaiDatFields.user} = "$userId"');

      if (list.items.isEmpty) {
        await _pb.collection(PbCollections.caiDatNguoiDung).create(
          body: {
            CaiDatFields.user: userId,
            CaiDatFields.batAmThanh: true,
            CaiDatFields.batRung: true,
            CaiDatFields.ngayDongBoCuoi: '',
            CaiDatFields.muiGio: AppConstants.defaultTimezone,
          },
        );
      }
    } catch (_) {
      // Không chặn luồng đăng nhập nếu bước tạo cài đặt gặp lỗi tạm thời
    }
  }
}
