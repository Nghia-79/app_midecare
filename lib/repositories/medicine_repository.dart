// Chức năng: Gọi API PocketBase cho bảng thuoc (CRUD thuốc, nạp kho, ngưng/kích hoạt lại, xóa khi chưa có nhật ký)

import 'package:pocketbase/pocketbase.dart';

import '../core/constants/pb_schema.dart';
import '../core/network/pocketbase_service.dart';
import '../models/medicine_model.dart';

class MedicineRepository {
  PocketBase get _pb => PocketBaseService.instance.client;

  // Lấy id user đang đăng nhập, chưa đăng nhập thì báo lỗi ngay
  String _requireUserId() {
    final userId = PocketBaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError(
        'Bạn cần đăng nhập trước khi thao tác với danh mục thuốc.',
      );
    }
    return userId;
  }

  // Lấy toàn bộ danh sách thuốc của user hiện tại (có thể lọc đang dùng / đã ngưng)
  Future<List<MedicineModel>> getAllMedicines({bool? isActive}) async {
    final userId = _requireUserId();
    final filterParts = <String>['${ThuocFields.user} = "$userId"'];
    if (isActive != null) {
      filterParts.add('${ThuocFields.dangHoatDong} = $isActive');
    }

    final records = await _pb
        .collection(PbCollections.thuoc)
        .getFullList(
          filter: filterParts.join(' && '),
          sort: ThuocFields.tenThuoc,
        );

    return records.map(MedicineModel.fromRecord).toList();
  }

  // Lấy thông tin mới nhất của 1 thuốc theo id (rất quan trọng trước khi trừ/nạp kho)
  Future<MedicineModel> getMedicineById(String medicineId) async {
    final record = await _pb.collection(PbCollections.thuoc).getOne(medicineId);
    return MedicineModel.fromRecord(record);
  }

  // Thêm thuốc mới vào bảng thuoc
  Future<MedicineModel> createMedicine(MedicineModel medicine) async {
    final userId = _requireUserId();
    if (medicine.tenThuoc.trim().isEmpty) {
      throw ArgumentError('Tên thuốc không được để trống.');
    }
    if (medicine.donViTinh.trim().isEmpty) {
      throw ArgumentError('Đơn vị tính không được để trống.');
    }
    if (medicine.soLuongTon < 0 || medicine.nguongCanhBaoTon < 0) {
      throw ArgumentError('Tồn kho và ngưỡng cảnh báo không được âm.');
    }

    final body = medicine.toJson(includeStock: true);
    body[ThuocFields.user] = userId;

    final record = await _pb.collection(PbCollections.thuoc).create(body: body);
    return MedicineModel.fromRecord(record);
  }

  // Sửa thông tin thuốc (khóa không cho sửa tay so_luong_ton theo Mục 4.6 đặc tả)
  Future<MedicineModel> updateMedicine(MedicineModel medicine) async {
    if (medicine.tenThuoc.trim().isEmpty) {
      throw ArgumentError('Tên thuốc không được để trống.');
    }
    if (medicine.nguongCanhBaoTon < 0) {
      throw ArgumentError('Ngưỡng cảnh báo không được âm.');
    }

    // includeStock: false để chắc chắn tồn kho chỉ thay đổi qua nạp kho hoặc uống thuốc
    final body = medicine.toJson(includeStock: false);

    final record = await _pb
        .collection(PbCollections.thuoc)
        .update(medicine.id, body: body);
    return MedicineModel.fromRecord(record);
  }

  // Nạp thêm kho (Restock): đọc tồn kho mới nhất rồi cộng thêm addedScaled
  Future<MedicineModel> restockMedicine({
    required String medicineId,
    required int addedScaled,
  }) async {
    if (addedScaled <= 0) {
      throw ArgumentError('Số lượng nạp thêm phải lớn hơn 0.');
    }

    final latest = await getMedicineById(medicineId);
    final newStock = latest.soLuongTon + addedScaled;

    final record = await _pb
        .collection(PbCollections.thuoc)
        .update(medicineId, body: {ThuocFields.soLuongTon: newStock});
    return MedicineModel.fromRecord(record);
  }

  // Cộng hoặc trừ trực tiếp số lượng tồn kho (dùng cho LogRepository lúc uống thuốc / hoàn tác)
  Future<MedicineModel> adjustStockDelta({
    required String medicineId,
    required int deltaScaled,
  }) async {
    final latest = await getMedicineById(medicineId);
    final newStock = latest.soLuongTon + deltaScaled;
    if (newStock < 0) {
      throw StateError('Tồn kho không đủ để thực hiện thao tác trừ kho.');
    }

    final record = await _pb
        .collection(PbCollections.thuoc)
        .update(medicineId, body: {ThuocFields.soLuongTon: newStock});
    return MedicineModel.fromRecord(record);
  }

  // Ngưng sử dụng (isActive = false) hoặc kích hoạt lại (isActive = true)
  Future<MedicineModel> setMedicineActive({
    required String medicineId,
    required bool isActive,
    String? newStartDate,
  }) async {
    final body = <String, dynamic>{ThuocFields.dangHoatDong: isActive};
    // Nếu kích hoạt lại cho đợt uống mới thì cập nhật luôn ngay_bat_dau
    if (isActive && newStartDate != null && newStartDate.trim().isNotEmpty) {
      body[ThuocFields.ngayBatDau] = newStartDate.trim();
    }

    final record = await _pb
        .collection(PbCollections.thuoc)
        .update(medicineId, body: body);
    return MedicineModel.fromRecord(record);
  }

  // Kiểm tra xem thuốc này đã từng phát sinh nhật ký uống nào chưa
  Future<bool> hasMedicationLogs(String medicineId) async {
    final result = await _pb
        .collection(PbCollections.nhatKyUongThuoc)
        .getList(
          page: 1,
          perPage: 1,
          filter: '${NhatKyFields.thuoc} = "$medicineId"',
        );
    return result.items.isNotEmpty;
  }

  // Xóa vĩnh viễn thuốc (chỉ cho xóa khi chưa phát sinh nhật ký theo Mục 1.1 đặc tả)
  Future<void> deleteMedicinePermanently(String medicineId) async {
    final hasLogs = await hasMedicationLogs(medicineId);
    if (hasLogs) {
      throw StateError(
        'Không thể xóa vĩnh viễn vì thuốc đã có nhật ký uống. Bạn hãy chọn "Ngưng sử dụng".',
      );
    }
    // Các khung giờ trong lich_uong_thuoc tự xóa theo nhờ Cascade Delete trên PocketBase
    await _pb.collection(PbCollections.thuoc).delete(medicineId);
  }
}
