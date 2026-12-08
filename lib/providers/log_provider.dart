// Chức năng: Quản lý trạng thái nhật ký uống thuốc (LogProvider), chia 4 buổi, tính tỷ lệ tuân thủ và Timer 60 giây quét bỏ lỡ

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/app_exceptions.dart';
import '../core/utils/date_time_utils.dart';
import '../models/medication_log_model.dart';
import '../repositories/log_repository.dart';

class LogProvider extends ChangeNotifier {
  final LogRepository _logRepo;

  // Callback báo cho MedicineProvider tải lại tồn kho sau khi uống thuốc hoặc hoàn tác (Mục 4.3 bước 5)
  Future<void> Function()? onStockChanged;

  // Ngày đang xem trên màn hình Lịch uống (mặc định là hôm nay, dạng YYYY-MM-DD)
  String _selectedDate = DateTimeUtils.formatDate(DateTime.now());

  List<MedicationLogModel> _todayLogs = [];
  List<MedicationLogModel> _selectedDateLogs = [];
  List<MedicationLogModel> _historyLogs = [];

  // Tập các logId đang xử lý gọi API -> chặn bấm đúp liên tục 2 lần ở tầng UI/Provider
  final Set<String> _processingLogIds = {};

  bool _isLoading = false;
  bool _isHistoryLoading = false;
  String? _errorMessage;

  // Lưu riêng lỗi thiếu kho để màn hình bắt được và mở hộp thoại kèm nút nhảy thẳng sang nạp kho
  InsufficientStockException? _lastStockError;

  // Timer quét định kỳ mỗi 60 giây khi app đang mở để tự chuyển cho_uong -> bo_lo nếu quá 120 phút
  Timer? _missedScanTimer;

  LogProvider({
    LogRepository? logRepo,
    this.onStockChanged,
  }) : _logRepo = logRepo ?? LogRepository();

  String get selectedDate => _selectedDate;
  List<MedicationLogModel> get todayLogs => List.unmodifiable(_todayLogs);
  List<MedicationLogModel> get selectedDateLogs =>
      List.unmodifiable(_selectedDateLogs);
  List<MedicationLogModel> get historyLogs => List.unmodifiable(_historyLogs);

  bool get isLoading => _isLoading;
  bool get isHistoryLoading => _isHistoryLoading;
  String? get errorMessage => _errorMessage;
  InsufficientStockException? get lastStockError => _lastStockError;

  // Kiểm tra 1 cữ cụ thể có đang chờ server xử lý không (để khóa nút bấm của đúng cữ đó)
  bool isProcessing(String logId) => _processingLogIds.contains(logId);

  // Gom các cữ của ngày đang chọn theo 4 buổi: Sáng, Trưa, Chiều, Tối
  Map<DaySession, List<MedicationLogModel>> get selectedDateGroupedBySession {
    final grouped = <DaySession, List<MedicationLogModel>>{
      DaySession.sang: [],
      DaySession.trua: [],
      DaySession.chieu: [],
      DaySession.toi: [],
    };
    for (final log in _selectedDateLogs) {
      final session = DateTimeUtils.getSessionFromTime(log.gioHen);
      grouped[session]!.add(log);
    }
    return grouped;
  }

  // Tìm cữ uống kế tiếp đang chờ uống trong hôm nay (hiển thị trên Trang chủ)
  MedicationLogModel? get nextPendingLogToday {
    for (final log in _todayLogs) {
      if (log.trangThai == LogStatus.choUong) {
        return log;
      }
    }
    return null;
  }

  // Công thức tính Tỷ lệ tuân thủ theo Mục 4.5 đặc tả:
  // Taken / (Taken + Missed) * 100%. KHÔNG tính cho_uong và bo_qua vào mẫu số.
  // Trả về null nếu mẫu số == 0 (tuyệt đối không trả 100%).
  static double? calculateAdherenceRate(List<MedicationLogModel> logs) {
    int taken = 0;
    int missed = 0;
    for (final log in logs) {
      if (log.trangThai == LogStatus.daUong) {
        taken++;
      } else if (log.trangThai == LogStatus.boLo) {
        missed++;
      }
    }
    final denominator = taken + missed;
    if (denominator == 0) return null;
    return (taken / denominator) * 100;
  }

  // Chuỗi hiển thị tỷ lệ tuân thủ: trả về " — " nếu chưa có cữ nào đến hạn
  static String formatAdherenceRate(List<MedicationLogModel> logs) {
    final rate = calculateAdherenceRate(logs);
    if (rate == null) return ' — ';
    return '${rate.round()}%';
  }

  // Getter tiện dùng cho màn hình Trang chủ và Lịch sử
  double? get todayAdherenceRate => calculateAdherenceRate(_todayLogs);
  String get todayAdherenceText => formatAdherenceRate(_todayLogs);
  String get historyAdherenceText => formatAdherenceRate(_historyLogs);

  // Tải nhật ký của ngày hôm nay (dùng cho Trang chủ và lúc vừa đồng bộ xong)
  Future<void> loadTodayLogs() async {
    final today = DateTimeUtils.formatDate(DateTime.now());
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _todayLogs = await _logRepo.getLogsByDate(today);
      // Nếu người dùng cũng đang xem đúng ngày hôm nay ở màn hình Lịch thì cập nhật luôn
      if (_selectedDate == today) {
        _selectedDateLogs = List<MedicationLogModel>.from(_todayLogs);
      }
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Đổi ngày đang xem trên màn hình Lịch uống và tải nhật ký ngày đó
  Future<void> loadLogsForDate(String ymd) async {
    _selectedDate = ymd;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _logRepo.getLogsByDate(ymd);
      _selectedDateLogs = list;

      final today = DateTimeUtils.formatDate(DateTime.now());
      if (ymd == today) {
        _todayLogs = List<MedicationLogModel>.from(list);
      }
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Tải danh sách lịch sử theo bộ lọc ngày / trạng thái / thuốc
  Future<void> loadHistory({
    String? fromDate,
    String? toDate,
    LogStatus? status,
    String? medicineId,
  }) async {
    _isHistoryLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _historyLogs = await _logRepo.getLogsHistory(
        fromDate: fromDate,
        toDate: toDate,
        status: status,
        medicineId: medicineId,
      );
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
    } finally {
      _isHistoryLoading = false;
      notifyListeners();
    }
  }

  // Xác nhận "Đã uống" hoặc "Uống muộn" (trừ tồn kho)
  Future<bool> markAsTaken(String logId, {String? note}) async {
    if (_processingLogIds.contains(logId)) return false;

    _processingLogIds.add(logId);
    _errorMessage = null;
    _lastStockError = null;
    notifyListeners();

    try {
      final updated = await _logRepo.markAsTaken(logId, note: note);
      _replaceLogInLists(updated);
      // Báo MedicineProvider tải lại danh sách thuốc để cập nhật badge tồn kho ngay
      await onStockChanged?.call();
      return true;
    } on InsufficientStockException catch (e) {
      // Lưu riêng ngoại lệ thiếu kho để UI mở hộp thoại có nút dẫn tới nạp kho
      _lastStockError = e;
      _errorMessage = e.toString();
      return false;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _processingLogIds.remove(logId);
      notifyListeners();
    }
  }

  // Đánh dấu "Bỏ qua" cữ uống (không đổi tồn kho)
  Future<bool> markAsSkipped(String logId, {String? note}) async {
    if (_processingLogIds.contains(logId)) return false;

    _processingLogIds.add(logId);
    _errorMessage = null;
    _lastStockError = null;
    notifyListeners();

    try {
      final updated = await _logRepo.markAsSkipped(logId, note: note);
      _replaceLogInLists(updated);
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _processingLogIds.remove(logId);
      notifyListeners();
    }
  }

  // Hoàn tác cữ đã uống (hoàn trả tồn kho) hoặc hủy bỏ qua
  Future<bool> undoLog(String logId) async {
    if (_processingLogIds.contains(logId)) return false;

    // Kiểm tra trước xem cữ sắp hoàn tác có phải đang là da_uong không để biết có cần reload kho
    final previous = _findLogInMemory(logId);
    final wasTaken = previous?.trangThai == LogStatus.daUong;

    _processingLogIds.add(logId);
    _errorMessage = null;
    _lastStockError = null;
    notifyListeners();

    try {
      final updated = await _logRepo.undoLog(logId);
      _replaceLogInLists(updated);
      if (wasTaken) {
        await onStockChanged?.call();
      }
      return true;
    } catch (e) {
      _errorMessage = parsePocketBaseError(e);
      return false;
    } finally {
      _processingLogIds.remove(logId);
      notifyListeners();
    }
  }

  // Bật Timer quét định kỳ mỗi 60 giây khi app đang mở để chuyển cho_uong quá 120 phút -> bo_lo
  void startMissedScanTimer() {
    _missedScanTimer?.cancel();
    _missedScanTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      await scanOverdueMissedNow();
    });
  }

  // Chạy quét quá hạn 1 lần ngay lập tức; nếu có cữ đổi sang bo_lo thì tải lại giao diện
  Future<void> scanOverdueMissedNow() async {
    try {
      final changed = await _logRepo.markOverduePendingAsMissed();
      if (changed > 0) {
        await loadTodayLogs();
        final today = DateTimeUtils.formatDate(DateTime.now());
        if (_selectedDate != today) {
          await loadLogsForDate(_selectedDate);
        }
      }
    } catch (_) {
      // Quét nền 60 giây không làm phiền người dùng bằng lỗi tạm thời khi mất mạng
    }
  }

  void stopMissedScanTimer() {
    _missedScanTimer?.cancel();
    _missedScanTimer = null;
  }

  // Xóa sạch trạng thái và dừng Timer khi người dùng đăng xuất
  void clear() {
    stopMissedScanTimer();
    _todayLogs = [];
    _selectedDateLogs = [];
    _historyLogs = [];
    _processingLogIds.clear();
    _selectedDate = DateTimeUtils.formatDate(DateTime.now());
    _errorMessage = null;
    _lastStockError = null;
    _isLoading = false;
    _isHistoryLoading = false;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null && _lastStockError == null) return;
    _errorMessage = null;
    _lastStockError = null;
    notifyListeners();
  }

  // Tìm nhanh 1 log trong các danh sách đang có ở RAM
  MedicationLogModel? _findLogInMemory(String logId) {
    for (final l in _todayLogs) {
      if (l.id == logId) return l;
    }
    for (final l in _selectedDateLogs) {
      if (l.id == logId) return l;
    }
    for (final l in _historyLogs) {
      if (l.id == logId) return l;
    }
    return null;
  }

  // Cập nhật đồng bộ bản ghi mới nhất ở cả 3 danh sách (Hôm nay, Ngày đang chọn, Lịch sử)
  void _replaceLogInLists(MedicationLogModel updated) {
    void replaceIn(List<MedicationLogModel> list) {
      final idx = list.indexWhere((item) => item.id == updated.id);
      if (idx != -1) list[idx] = updated;
    }

    replaceIn(_todayLogs);
    replaceIn(_selectedDateLogs);
    replaceIn(_historyLogs);
  }

  @override
  void dispose() {
    stopMissedScanTimer();
    super.dispose();
  }
}