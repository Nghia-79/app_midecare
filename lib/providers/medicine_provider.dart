// Chức năng: Quản lý trạng thái danh mục thuốc và khung giờ uống (MedicineProvider), nối UI với MedicineRepository và ScheduleRepository

import 'package:flutter/foundation.dart';

import '../core/utils/app_exceptions.dart';
import '../core/utils/date_time_utils.dart';
import '../models/medication_schedule_model.dart';
import '../models/medicine_model.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/schedule_repository.dart';

// Dữ liệu tạm cho 1 khung giờ uống từ màn hình Thêm/Sửa thuốc gửi xuống
class ScheduleDraft {
  final String gioUong; // HH:mm
  final int lieuLuong; // Đã nhân hệ số quy đổi

  const ScheduleDraft({required this.gioUong, required this.lieuLuong});
}

class MedicineProvider extends ChangeNotifier {
  final MedicineRepository _medicineRepo;
  final ScheduleRepository _scheduleRepo;

  // Callback móc vào AppSyncService (ở Cụm 5) để tự sinh log & cập nhật báo thức sau khi đổi thuốc
  Future<void> Function(String reason)? onDataChanged;

  List<MedicineModel> _medicines = [];
  Map<String, List<MedicationScheduleModel>> _schedulesByMedicine = {};
  bool _isLoading = false;
  String? _errorMessage;

  MedicineProvider({
    MedicineRepository? medicineRepo,
    ScheduleRepository? scheduleRepo,
    this.onDataChanged,
  }) : _medicineRepo = medicineRepo ?? MedicineRepository(),
       _scheduleRepo = scheduleRepo ?? ScheduleRepository();

  List<MedicineModel> get medicines => List.unmodifiable(_medicines);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Danh sách thuốc đang sử dụng (Tab 1 trên màn hình Danh mục thuốc)
  List<MedicineModel> get activeMedicines =>
      _medicines.where((m) => m.dangHoatDong).toList();

  // Danh sách thuốc đã ngưng (Tab 2 trên màn hình Danh mục thuốc)
  List<MedicineModel> get inactiveMedicines =>
      _medicines.where((m) => !m.dangHoatDong).toList();

  // Danh sách thuốc đang dùng bị sắp hết hoặc hết hàng (hiện cảnh báo ở Trang chủ)
  List<MedicineModel> get lowOrOutOfStockMedicines => _medicines
      .where((m) => m.dangHoatDong && (m.isOutOfStock || m.isLowStock))
      .toList();

  // Tìm nhanh 1 thuốc theo id trong danh sách đã tải
  MedicineModel? findById(String medicineId) {
    for (final m in _medicines) {
      if (m.id == medicineId) return m;
    }
    return null;
  }

  // Lấy danh sách khung giờ uống đang chạy của 1 thuốc
  List<MedicationScheduleModel> schedulesOf(String medicineId) {
    return List.unmodifiable(_schedulesByMedicine[medicineId] ?? const []);
  }

  // Tải toàn bộ danh sách thuốc và khung giờ đang chạy từ PocketBase
  Future<void> loadMedicines() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _medicineRepo.getAllMedicines(),
        _scheduleRepo.getAllActiveSchedules(),
      ]);

      _medicines = results[0] as List<MedicineModel>;
      final allSchedules = results[1] as List<MedicationScheduleModel>;

      // Gom nhóm khung giờ theo từng mã thuốc để màn hình tra cứu nhanh
      final grouped = <String, List<MedicationScheduleModel>>{};
      for (final s in allSchedules) {
        grouped.putIfAbsent(s.thuocId, () => []).add(s);
      }
      _schedulesByMedicine = grouped;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Tải lại riêng khung giờ của 1 thuốc (dùng ở màn hình Chi tiết thuốc)
  Future<void> loadSchedulesForMedicine(String medicineId) async {
    try {
      final list = await _scheduleRepo.getSchedulesByMedicine(medicineId);
      _schedulesByMedicine[medicineId] = list;
      notifyListeners();
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
    }
  }

  // Thêm thuốc mới kèm danh sách khung giờ uống trong ngày
  Future<MedicineModel?> addMedicineWithSchedules({
    required MedicineModel medicine,
    required List<ScheduleDraft> schedules,
  }) async {
    if (schedules.isEmpty) {
      _errorMessage = 'Vui lòng thêm ít nhất 1 khung giờ uống.';
      notifyListeners();
      return null;
    }

    // Kiểm tra trùng giờ uống ngay ở phía client trước khi gửi lên server
    final uniqueTimes = schedules.map((s) => s.gioUong.trim()).toSet();
    if (uniqueTimes.length != schedules.length) {
      _errorMessage = 'Không được tạo trùng khung giờ uống cho cùng 1 thuốc.';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Tạo bản ghi thuốc trước để lấy id
      final created = await _medicineRepo.createMedicine(medicine);

      // 2. Tạo lần lượt từng khung giờ gắn với thuốc vừa tạo
      final effectiveFrom = '${created.ngayBatDau} 00:00';
      final createdSchedules = <MedicationScheduleModel>[];
      for (final draft in schedules) {
        final s = await _scheduleRepo.createSchedule(
          medicineId: created.id,
          gioUong: draft.gioUong,
          lieuLuong: draft.lieuLuong,
          hieuLucTu: effectiveFrom,
        );
        createdSchedules.add(s);
      }
      createdSchedules.sort((a, b) => a.gioUong.compareTo(b.gioUong));

      // 3. Cập nhật lại danh sách trong bộ nhớ
      _medicines = [..._medicines, created]
        ..sort((a, b) => a.tenThuoc.compareTo(b.tenThuoc));
      _schedulesByMedicine[created.id] = createdSchedules;

      await onDataChanged?.call('add_medicine');
      return created;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Sửa thông tin thuốc (khóa tồn kho) và đồng bộ lại các khung giờ uống
  Future<bool> updateMedicineWithSchedules({
    required MedicineModel medicine,
    required List<ScheduleDraft> schedules,
  }) async {
    if (schedules.isEmpty) {
      _errorMessage = 'Vui lòng giữ lại ít nhất 1 khung giờ uống.';
      notifyListeners();
      return false;
    }

    final uniqueTimes = schedules.map((s) => s.gioUong.trim()).toSet();
    if (uniqueTimes.length != schedules.length) {
      _errorMessage = 'Không được có 2 khung giờ trùng nhau.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Cập nhật thông tin thuốc (không chạm vào so_luong_ton)
      final updated = await _medicineRepo.updateMedicine(medicine);

      // 2. Đối chiếu khung giờ cũ và mới: xóa mềm cữ bỏ, cập nhật cữ giữ nguyên, tạo mới cữ thêm
      final oldSchedules = await _scheduleRepo.getSchedulesByMedicine(
        medicine.id,
      );
      final oldByTime = {for (final s in oldSchedules) s.gioUong: s};
      final newTimes = schedules.map((d) => d.gioUong.trim()).toSet();

      // Xóa mềm những khung giờ người dùng đã bỏ khỏi danh sách
      for (final old in oldSchedules) {
        if (!newTimes.contains(old.gioUong)) {
          await _scheduleRepo.removeSchedule(old.id);
        }
      }

      // Cập nhật liều hoặc tạo mới các khung giờ trong danh sách mới
      final latestSchedules = <MedicationScheduleModel>[];
      for (final draft in schedules) {
        final time = draft.gioUong.trim();
        final existing = oldByTime[time];
        if (existing != null) {
          if (existing.lieuLuong != draft.lieuLuong) {
            final u = await _scheduleRepo.updateSchedule(
              scheduleId: existing.id,
              gioUong: time,
              lieuLuong: draft.lieuLuong,
            );
            latestSchedules.add(u);
          } else {
            latestSchedules.add(existing);
          }
        } else {
          final created = await _scheduleRepo.createSchedule(
            medicineId: medicine.id,
            gioUong: time,
            lieuLuong: draft.lieuLuong,
          );
          latestSchedules.add(created);
        }
      }
      latestSchedules.sort((a, b) => a.gioUong.compareTo(b.gioUong));

      _replaceMedicineInList(updated);
      _schedulesByMedicine[medicine.id] = latestSchedules;

      await onDataChanged?.call('update_medicine');
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Nạp thêm tồn kho (Restock) cho 1 thuốc
  Future<bool> restockMedicine({
    required String medicineId,
    required int addedScaled,
  }) async {
    _errorMessage = null;
    try {
      final updated = await _medicineRepo.restockMedicine(
        medicineId: medicineId,
        addedScaled: addedScaled,
      );
      _replaceMedicineInList(updated);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
      return false;
    }
  }

  // Ngưng sử dụng (isActive = false) hoặc kích hoạt lại (isActive = true)
  Future<bool> toggleMedicineActive({
    required String medicineId,
    required bool isActive,
  }) async {
    _errorMessage = null;
    try {
      final today = DateTimeUtils.formatDate(DateTime.now());
      final nowStr = DateTimeUtils.formatDateTime(DateTime.now());

      // Cập nhật thuốc và bật/tắt luôn các khung giờ uống tương ứng
      final updated = await _medicineRepo.setMedicineActive(
        medicineId: medicineId,
        isActive: isActive,
        newStartDate: isActive ? today : null,
      );
      await _scheduleRepo.setSchedulesActiveForMedicine(
        medicineId: medicineId,
        isActive: isActive,
        effectiveFromAt: isActive ? nowStr : null,
      );

      _replaceMedicineInList(updated);
      if (isActive) {
        _schedulesByMedicine[medicineId] = await _scheduleRepo
            .getSchedulesByMedicine(medicineId);
      } else {
        _schedulesByMedicine[medicineId] = [];
      }

      // Gọi đồng bộ để tự hủy báo thức tương lai (nếu ngưng) hoặc đặt lại (nếu kích hoạt)
      await onDataChanged?.call('toggle_medicine');
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
      return false;
    }
  }

  // Xóa vĩnh viễn thuốc (chỉ thành công khi thuốc chưa phát sinh nhật ký uống)
  Future<bool> deleteMedicinePermanently(String medicineId) async {
    _errorMessage = null;
    try {
      await _medicineRepo.deleteMedicinePermanently(medicineId);
      _medicines.removeWhere((m) => m.id == medicineId);
      _schedulesByMedicine.remove(medicineId);
      await onDataChanged?.call('delete_medicine');
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      notifyListeners();
      return false;
    }
  }

  // Xóa sạch dữ liệu trong RAM khi người dùng đăng xuất để không lẫn với tài khoản khác
  void clear() {
    _medicines = [];
    _schedulesByMedicine = {};
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  // Cập nhật lại đúng 1 phần tử trong list _medicines sau khi sửa/nạp kho
  void _replaceMedicineInList(MedicineModel updated) {
    final idx = _medicines.indexWhere((m) => m.id == updated.id);
    if (idx != -1) {
      _medicines[idx] = updated;
    } else {
      _medicines.add(updated);
    }
    _medicines.sort((a, b) => a.tenThuoc.compareTo(b.tenThuoc));
  }
}
