// Chức năng: Quản lý trạng thái đăng nhập (AuthProvider), làm cầu nối giữa UI, GoRouter và AuthRepository

import 'package:flutter/foundation.dart';

import '../core/network/pocketbase_service.dart';
import '../core/utils/app_exceptions.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepo;

  UserModel?
  _currentUser; // Lưu thông tin user đang đăng nhập (null nếu chưa đăng nhập)
  bool _isLoading = false; // Đang chờ server phản hồi hay không
  bool _isInitialized =
      false; // Đánh dấu đã chạy khôi phục phiên lúc mở app chưa
  String? _errorMessage; // Thông báo lỗi tiếng Việt (nếu có)

  AuthProvider({AuthRepository? authRepo})
    : _authRepo = authRepo ?? AuthRepository();

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;

  // Coi là đã đăng nhập khi cả token PocketBase còn hạn và đã có thông tin user
  bool get isAuthenticated =>
      PocketBaseService.instance.isAuthenticated && _currentUser != null;

  String get serverUrl => PocketBaseService.instance.baseUrl;

  // Chạy 1 lần lúc mở app để tự khôi phục phiên đăng nhập cũ
  Future<void> init() async {
    if (_isInitialized) return;
    _currentUser = await _authRepo.restoreSession();
    _isInitialized = true;
    notifyListeners();
  }

  // Đăng nhập bằng email và mật khẩu
  Future<bool> login({required String email, required String password}) async {
    return _runAuthAction(
      () => _authRepo.login(email: email, password: password),
    );
  }

  // Đăng ký tài khoản mới (AuthRepository sẽ tự đăng nhập luôn sau khi tạo)
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    return _runAuthAction(
      () => _authRepo.register(name: name, email: email, password: password),
    );
  }

  // Đăng nhập nhanh 1 chạm bằng tài khoản mẫu
  Future<bool> loginDemo() async {
    return _runAuthAction(() => _authRepo.loginDemo());
  }

  // Đăng xuất: xóa token trong máy và xóa thông tin user hiện tại
  Future<void> logout() async {
    await _authRepo.logout();
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  // Đổi URL server PocketBase (vd: chuyển từ Emulator 10.0.2.2 sang IP Wi-Fi máy thật)
  Future<void> updateServerUrl(String newUrl) async {
    await PocketBaseService.instance.updateBaseUrl(newUrl);
    notifyListeners();
  }

  // Xóa dòng báo lỗi khi người dùng bắt đầu gõ lại email/mật khẩu
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  // Hàm gom chung quy trình: bật loading -> gọi API -> lưu user hoặc bắt lỗi -> tắt loading
  Future<bool> _runAuthAction(Future<UserModel> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await action();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
