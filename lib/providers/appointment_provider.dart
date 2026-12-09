// Chức năng: Quản lý trạng thái lịch hẹn tái khám (AppointmentProvider), lọc lịch sắp tới/đã qua và báo đồng bộ thông báo

import 'package:flutter/foundation.dart';

import '../core/utils/app_exceptions.dart';
import '../models/appointment_model.dart';
import '../repositories/appointment_repository.dart';

class AppointmentProvider extends ChangeNotifier {
  final AppointmentRepository _repo;

  // Callback móc vào LocalNotificationService.reconcile() để cập nhật chuông nhắc tái khám
  Future<void> Function()? onAppointmentsChanged;

  List<AppointmentModel> _appointments = [];
  bool _isLoading = false;
  String? _errorMessage;

  AppointmentProvider({
    AppointmentRepository? repo,
    this.onAppointmentsChanged,
  }) : _repo = repo ?? AppointmentRepository();

  List<AppointmentModel> get appointments => List.unmodifiable(_appointments);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Các lịch hẹn sắp tới (chưa khám xong và thời gian hẹn chưa qua)
  List<AppointmentModel> get upcomingAppointments =>
      _appointments.where((a) => a.isUpcoming).toList();

  // Các lịch hẹn đã khám xong hoặc đã quá ngày hẹn (đảo ngược để mới nhất lên đầu)
  List<AppointmentModel> get completedOrPastAppointments =>
      _appointments.where((a) => !a.isUpcoming).toList().reversed.toList();

  // Lịch hẹn sắp tới gần nhất để hiện nhanh trên Trang chủ
  AppointmentModel? get nextAppointment {
    final list = upcomingAppointments;
    return list.isEmpty ? null : list.first;
  }

  // Tìm 1 lịch hẹn theo id (dùng cho màn hình Sửa lịch hẹn)
  AppointmentModel? findById(String id) {
    for (final a in _appointments) {
      if (a.id == id) return a;
    }
    return null;
  }

  // Tải toàn bộ danh sách lịch hẹn của user từ PocketBase
  Future<void> loadAppointments() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _appointments = await _repo.getAllAppointments();
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Thêm lịch hẹn tái khám mới
  Future<bool> addAppointment(AppointmentModel appointment) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _repo.createAppointment(appointment);
      _appointments = [..._appointments, created]
        ..sort((a, b) => a.thoiGianHen.compareTo(b.thoiGianHen));
      await onAppointmentsChanged?.call();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Sửa thông tin lịch hẹn
  Future<bool> updateAppointment(AppointmentModel appointment) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _repo.updateAppointment(appointment);
      final idx = _appointments.indexWhere((a) => a.id == updated.id);
      if (idx != -1) {
        _appointments[idx] = updated;
      } else {
        _appointments.add(updated);
      }
      _appointments.sort((a, b) => a.thoiGianHen.compareTo(b.thoiGianHen));
      await onAppointmentsChanged?.call();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Đánh dấu đã đi khám xong hoặc bỏ hoàn thành
  Future<bool> toggleCompleted({
    required String appointmentId,
    required bool isCompleted,
  }) async {
    _errorMessage = null;
    try {
      final updated = await _repo.setCompleted(
        appointmentId: appointmentId,
        isCompleted: isCompleted,
      );
      final idx = _appointments.indexWhere((a) => a.id == updated.id);
      if (idx != -1) {
        _appointments[idx] = updated;
      }
      await onAppointmentsChanged?.call();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
      return false;
    }
  }

  // Xóa lịch hẹn tái khám
  Future<bool> deleteAppointment(String appointmentId) async {
    _errorMessage = null;
    try {
      await _repo.deleteAppointment(appointmentId);
      _appointments.removeWhere((a) => a.id == appointmentId);
      await onAppointmentsChanged?.call();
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
    _appointments = [];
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
