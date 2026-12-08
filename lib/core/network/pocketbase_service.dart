// Chức năng: Quản lý kết nối PocketBase dùng chung (Singleton) và lưu token đăng nhập tự động qua SharedPreferences

import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/user_model.dart';
import '../constants/app_constants.dart';

class PocketBaseService {
  PocketBaseService._();

  // Dùng 1 instance duy nhất cho toàn bộ app
  static final PocketBaseService instance = PocketBaseService._();

  late PocketBase _client;
  late SharedPreferences _prefs;
  late AsyncAuthStore _authStore;
  String _baseUrl = AppConstants.defaultPocketBaseUrl;
  bool _initialized = false;

  PocketBase get client => _client;
  String get baseUrl => _baseUrl;
  bool get isAuthenticated => _client.authStore.isValid;

  // Khởi tạo 1 lần duy nhất lúc mở app trong main.dart
  Future<void> init() async {
    if (_initialized) return;

    _prefs = await SharedPreferences.getInstance();
    _baseUrl =
        _prefs.getString(AppConstants.prefBaseUrlKey) ??
        AppConstants.defaultPocketBaseUrl;

    // AsyncAuthStore giúp tự lưu/xóa JWT token vào bộ nhớ máy để giữ phiên đăng nhập
    _authStore = AsyncAuthStore(
      save: (String data) async {
        await _prefs.setString(AppConstants.prefAuthKey, data);
      },
      initial: _prefs.getString(AppConstants.prefAuthKey),
      clear: () async {
        await _prefs.remove(AppConstants.prefAuthKey);
      },
    );

    _client = PocketBase(_baseUrl, authStore: _authStore);
    _initialized = true;
  }

  // Đổi địa chỉ server PocketBase (tiện đổi giữa Emulator 10.0.2.2 và IP Wi-Fi máy thật)
  Future<void> updateBaseUrl(String newUrl) async {
    var clean = newUrl.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    if (clean.isEmpty) return;

    _baseUrl = clean;
    await _prefs.setString(AppConstants.prefBaseUrlKey, _baseUrl);
    _client = PocketBase(_baseUrl, authStore: _authStore);
  }

  // Lấy thông tin user đang đăng nhập từ authStore (trả về null nếu chưa đăng nhập)
  UserModel? get currentUser {
    final record = _client.authStore.record;
    if (record != null && _client.authStore.isValid) {
      return UserModel.fromRecord(record);
    }
    return null;
  }

  // Lấy nhanh id của user đang đăng nhập
  String? get currentUserId => currentUser?.id;
}
