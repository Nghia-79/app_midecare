// Chức năng: Unit test kiểm tra công thức Tỷ lệ tuân thủ (Checklist Mục 7.3: mẫu số = 0 phải hiện " — ", không hiện 100%)

import 'package:flutter_test/flutter_test.dart';
import 'package:app_nhac_uong_thuoc/models/medication_log_model.dart';
import 'package:app_nhac_uong_thuoc/providers/log_provider.dart';

MedicationLogModel _makeLog(LogStatus status) {
  return MedicationLogModel(
    id: 'log_${status.value}',
    userId: 'u1',
    thuocId: 'm1',
    lichUongId: 's1',
    ngayHen: '2026-12-08',
    thoiGianHen: '2026-12-08 08:00',
    lieuLuongLuu: 2,
    donViLuu: 'viên',
    heSoQuyDoiLuu: 1,
    trangThai: status,
  );
}

void main() {
  group('LogProvider.calculateAdherenceRate & formatAdherenceRate', () {
    test('trả về null và " — " khi chưa có cữ nào đến hạn (tuyệt đối không trả 100%)', () {
      expect(LogProvider.calculateAdherenceRate(const []), isNull);
      expect(LogProvider.formatAdherenceRate(const []), ' — ');

      final onlyPendingAndSkipped = [
        _makeLog(LogStatus.choUong),
        _makeLog(LogStatus.boQua),
      ];
      expect(LogProvider.calculateAdherenceRate(onlyPendingAndSkipped), isNull);
      expect(LogProvider.formatAdherenceRate(onlyPendingAndSkipped), ' — ');
    });

    test('chỉ tính da_uong và bo_lo, bỏ qua cho_uong và bo_qua khỏi mẫu số', () {
      final logs = [
        _makeLog(LogStatus.daUong),
        _makeLog(LogStatus.daUong),
        _makeLog(LogStatus.daUong),
        _makeLog(LogStatus.boLo),
        _makeLog(LogStatus.choUong), // Không tính vào mẫu số
        _makeLog(LogStatus.boQua), // Không tính vào mẫu số
      ];

      expect(LogProvider.calculateAdherenceRate(logs), 75.0);
      expect(LogProvider.formatAdherenceRate(logs), '75%');
    });
  });
}
