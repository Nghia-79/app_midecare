// Chức năng: Lưu tên 6 bảng, tên cột và giá trị Select trên PocketBase để gọi API không bị gõ nhầm chính tả

// Tên các collection (bảng) trên PocketBase
class PbCollections {
  PbCollections._();

  static const String users = 'users';
  static const String thuoc = 'thuoc';
  static const String lichUongThuoc = 'lich_uong_thuoc';
  static const String nhatKyUongThuoc = 'nhat_ky_uong_thuoc';
  static const String lichHenTaiKham = 'lich_hen_tai_kham';
  static const String caiDatNguoiDung = 'cai_dat_nguoi_dung';
}

// Tên cột bảng users (mặc định của PocketBase)
class UserFields {
  UserFields._();

  static const String id = 'id';
  static const String username = 'username';
  static const String email = 'email';
  static const String name = 'name';
  static const String avatar = 'avatar';
}

// Tên cột bảng thuoc
class ThuocFields {
  ThuocFields._();

  static const String user = 'user';
  static const String tenThuoc = 'ten_thuoc';
  static const String hamLuong = 'ham_luong';
  static const String dangBaoChe = 'dang_bao_che';
  static const String donViTinh = 'don_vi_tinh';
  static const String heSoQuyDoi = 'he_so_quy_doi';
  static const String soLuongTon = 'so_luong_ton';
  static const String nguongCanhBaoTon = 'nguong_canh_bao_ton';
  static const String ngayBatDau = 'ngay_bat_dau';
  static const String ngayKetThuc = 'ngay_ket_thuc';
  static const String huongDan = 'huong_dan';
  static const String mauSac = 'mau_sac';
  static const String bieuTuong = 'bieu_tuong';
  static const String dangHoatDong = 'dang_hoat_dong';
}

// Giá trị select của cột dang_bao_che
class DangBaoCheValues {
  DangBaoCheValues._();

  static const String vienDem = 'vien_dem';
  static const String dangLong = 'dang_long';
}

// Tên cột bảng lich_uong_thuoc
class LichUongFields {
  LichUongFields._();

  static const String user = 'user';
  static const String thuoc = 'thuoc';
  static const String gioUong = 'gio_uong';
  static const String lieuLuong = 'lieu_luong';
  static const String dangHoatDong = 'dang_hoat_dong';
  static const String hieuLucTu = 'hieu_luc_tu';
  static const String thoiDiemXoa = 'thoi_diem_xoa';
}

// Tên cột bảng nhat_ky_uong_thuoc
class NhatKyFields {
  NhatKyFields._();

  static const String user = 'user';
  static const String thuoc = 'thuoc';
  static const String lichUong = 'lich_uong';
  static const String ngayHen = 'ngay_hen';
  static const String thoiGianHen = 'thoi_gian_hen';
  static const String thoiGianDaUong = 'thoi_gian_da_uong';
  static const String lieuLuongLuu = 'lieu_luong_luu';
  static const String donViLuu = 'don_vi_luu';
  static const String heSoQuyDoiLuu = 'he_so_quy_doi_luu';
  static const String trangThai = 'trang_thai';
  static const String ghiChu = 'ghi_chu';
}

// Giá trị select của cột trang_thai
class TrangThaiLogValues {
  TrangThaiLogValues._();

  static const String choUong = 'cho_uong';
  static const String daUong = 'da_uong';
  static const String boLo = 'bo_lo';
  static const String boQua = 'bo_qua';
}

// Tên cột bảng lich_hen_tai_kham
class LichHenFields {
  LichHenFields._();

  static const String user = 'user';
  static const String tieuDe = 'tieu_de';
  static const String bacSiBenhVien = 'bac_si_benh_vien';
  static const String thoiGianHen = 'thoi_gian_hen';
  static const String nhacTruocGio = 'nhac_truoc_gio';
  static const String daHoanThanh = 'da_hoan_thanh';
  static const String ghiChu = 'ghi_chu';
}

// Tên cột bảng cai_dat_nguoi_dung
class CaiDatFields {
  CaiDatFields._();

  static const String user = 'user';
  static const String batAmThanh = 'bat_am_thanh';
  static const String batRung = 'bat_rung';
  static const String ngayDongBoCuoi = 'ngay_dong_bo_cuoi';
  static const String muiGio = 'mui_gio';
}
