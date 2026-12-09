// Chức năng: Quản lý trạng thái cài đặt người dùng (SettingsProvider: bật/tắt âm thanh, rung nhắc nhở)

import 'package:flutter/foundation.dart';

import '../core/utils/app_exceptions.dart';
import '../models/user_settings_model.dart';
import '../repositories/settings_repository.dart';

class SettingsProvider extends ChangeNotifier {
  final SettingsRepository _repo;

  // Callback móc vào LocalNotificationService.reconcile() để cập nhật kênh chuông/rung khi người dùng đổi cài đặt
  Future<void> Function()? onNotificationPrefsChanged;

  UserSettingsModel? _settings;
  bool _isLoading = false;
  String? _errorMessage;

  SettingsProvider({
    SettingsRepository? repo,
    this.onNotificationPrefsChanged,
  }) : _repo = repo ?? SettingsRepository();

  UserSettingsModel? get settings => _settings;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Giá trị mặc định là bật cả chuông và rung nếu chưa kịp tải từ server
  bool get soundEnabled => _settings?.batAmThanh ?? true;
  bool get vibrateEnabled => _settings?.batRung ?? true;

  // Tải cài đặt của user hiện tại (chưa có thì repository tự tạo dòng mặc định)
  Future<void> loadSettings() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _settings = await _repo.getOrCreateSettings();
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Bật/tắt âm thanh nhắc nhở
  Future<bool> setSoundEnabled(bool enabled) async {
    return _updatePrefs(batAmThanh: enabled, batRung: vibrateEnabled);
  }

  // Bật/tắt rung nhắc nhở
  Future<bool> setVibrateEnabled(bool enabled) async {
    return _updatePrefs(batAmThanh: soundEnabled, batRung: enabled);
  }

  // Lưu cấu hình mới lên PocketBase và đồng bộ lại kênh thông báo Android
  Future<bool> _updatePrefs({
    required bool batAmThanh,
    required bool batRung,
  }) async {
    _errorMessage = null;
    try {
      final current = _settings ?? await _repo.getOrCreateSettings();
      _settings = await _repo.updateNotificationPrefs(
        settingsId: current.id,
        batAmThanh: batAmThanh,
        batRung: batRung,
      );
      await onNotificationPrefsChanged?.call();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
      return false;
    }
  }

  // Dọn dữ liệu khi đăng xuất
  void clear() {
    _settings = null;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }
}
