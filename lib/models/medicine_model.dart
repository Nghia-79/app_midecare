// Chức năng: Mô hình dữ liệu thuốc, ánh xạ từ bảng thuoc trên PocketBase và kiểm tra trạng thái tồn kho

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/pb_schema.dart';
import '../core/utils/quantity_formatter.dart';

class MedicineModel {
  final String id;
  final String userId;
  final String tenThuoc;
  final String? hamLuong;
  final String dangBaoChe; // 'vien_dem' hoặc 'dang_long'
  final String donViTinh; // viên, nang, gói, ml...
  final int heSoQuyDoi; // 1 hoặc 100
  final int soLuongTon; // Đã nhân heSoQuyDoi
  final int nguongCanhBaoTon; // Đã nhân heSoQuyDoi
  final String ngayBatDau; // YYYY-MM-DD
  final String? ngayKetThuc; // YYYY-MM-DD (null nếu uống lâu dài)
  final String? huongDan;
  final String? mauSac; // Mã hex, vd: #0D9488
  final String? bieuTuong;
  final bool dangHoatDong;

  const MedicineModel({
    required this.id,
    required this.userId,
    required this.tenThuoc,
    this.hamLuong,
    required this.dangBaoChe,
    required this.donViTinh,
    required this.heSoQuyDoi,
    required this.soLuongTon,
    required this.nguongCanhBaoTon,
    required this.ngayBatDau,
    this.ngayKetThuc,
    this.huongDan,
    this.mauSac,
    this.bieuTuong,
    required this.dangHoatDong,
  });

  // Kiểm tra thuốc đếm được hay thuốc nước
  bool get isCountable => dangBaoChe == DangBaoCheValues.vienDem;

  // Cảnh báo tồn kho theo đúng Mục 4.6 đặc tả
  bool get isOutOfStock => soLuongTon == 0;
  bool get isLowStock => soLuongTon > 0 && soLuongTon <= nguongCanhBaoTon;

  // Chuỗi hiển thị tồn kho đẹp, ví dụ: "10 viên" hoặc "97.5 ml"
  String get stockDisplayText =>
      formatQuantityWithUnit(soLuongTon, heSoQuyDoi, donViTinh);

  // Chuyển bản ghi PocketBase sang MedicineModel
  factory MedicineModel.fromRecord(RecordModel record) {
    String? optionalStr(String field) {
      final val = record.getStringValue(field).trim();
      return val.isEmpty ? null : val;
    }

    final scale = record.getIntValue(ThuocFields.heSoQuyDoi);
    final rawForm = record.getStringValue(ThuocFields.dangBaoChe);

    return MedicineModel(
      id: record.id,
      userId: record.getStringValue(ThuocFields.user),
      tenThuoc: record.getStringValue(ThuocFields.tenThuoc),
      hamLuong: optionalStr(ThuocFields.hamLuong),
      dangBaoChe: rawForm.isEmpty ? DangBaoCheValues.vienDem : rawForm,
      donViTinh: record.getStringValue(ThuocFields.donViTinh),
      heSoQuyDoi: scale == AppConstants.scaleLiquid
          ? AppConstants.scaleLiquid
          : AppConstants.scaleCountable,
      soLuongTon: record.getIntValue(ThuocFields.soLuongTon),
      nguongCanhBaoTon: record.getIntValue(ThuocFields.nguongCanhBaoTon),
      ngayBatDau: record.getStringValue(ThuocFields.ngayBatDau),
      ngayKetThuc: optionalStr(ThuocFields.ngayKetThuc),
      huongDan: optionalStr(ThuocFields.huongDan),
      mauSac: optionalStr(ThuocFields.mauSac),
      bieuTuong: optionalStr(ThuocFields.bieuTuong),
      dangHoatDong: record.getBoolValue(ThuocFields.dangHoatDong),
    );
  }

  // Đóng gói thành JSON (Map) để gửi lên PocketBase khi tạo mới / cập nhật
  Map<String, dynamic> toJson({bool includeStock = true}) {
    final map = <String, dynamic>{
      ThuocFields.user: userId,
      ThuocFields.tenThuoc: tenThuoc,
      ThuocFields.hamLuong: hamLuong ?? '',
      ThuocFields.dangBaoChe: dangBaoChe,
      ThuocFields.donViTinh: donViTinh,
      ThuocFields.heSoQuyDoi: heSoQuyDoi,
      ThuocFields.nguongCanhBaoTon: nguongCanhBaoTon,
      ThuocFields.ngayBatDau: ngayBatDau,
      ThuocFields.ngayKetThuc: ngayKetThuc ?? '',
      ThuocFields.huongDan: huongDan ?? '',
      ThuocFields.mauSac: mauSac ?? '',
      ThuocFields.bieuTuong: bieuTuong ?? '',
      ThuocFields.dangHoatDong: dangHoatDong,
    };
    // Khi sửa thông tin thuốc, tồn kho bị khóa chỉ đọc nên bỏ qua trường này
    if (includeStock) {
      map[ThuocFields.soLuongTon] = soLuongTon;
    }
    return map;
  }

  // Tạo bản sao có thay đổi một vài trường (dùng khi nạp kho hoặc ngưng thuốc)
  MedicineModel copyWith({
    String? tenThuoc,
    String? hamLuong,
    String? dangBaoChe,
    String? donViTinh,
    int? heSoQuyDoi,
    int? soLuongTon,
    int? nguongCanhBaoTon,
    String? ngayBatDau,
    String? ngayKetThuc,
    String? huongDan,
    String? mauSac,
    String? bieuTuong,
    bool? dangHoatDong,
  }) {
    return MedicineModel(
      id: id,
      userId: userId,
      tenThuoc: tenThuoc ?? this.tenThuoc,
      hamLuong: hamLuong ?? this.hamLuong,
      dangBaoChe: dangBaoChe ?? this.dangBaoChe,
      donViTinh: donViTinh ?? this.donViTinh,
      heSoQuyDoi: heSoQuyDoi ?? this.heSoQuyDoi,
      soLuongTon: soLuongTon ?? this.soLuongTon,
      nguongCanhBaoTon: nguongCanhBaoTon ?? this.nguongCanhBaoTon,
      ngayBatDau: ngayBatDau ?? this.ngayBatDau,
      ngayKetThuc: ngayKetThuc ?? this.ngayKetThuc,
      huongDan: huongDan ?? this.huongDan,
      mauSac: mauSac ?? this.mauSac,
      bieuTuong: bieuTuong ?? this.bieuTuong,
      dangHoatDong: dangHoatDong ?? this.dangHoatDong,
    );
  }
}
