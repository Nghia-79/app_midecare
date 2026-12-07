# ĐẶC TẢ KỸ THUẬT DỰ ÁN MEDICARE — FINAL v2.1

*Ứng dụng quản lý lịch trình và nhắc uống thuốc cá nhân (Kiến trúc Client – Server với PocketBase Backend & Xác thực người dùng)*

- **Học phần:** Niên luận Công nghệ thông tin
- **Học kỳ:** 1 (2026–2027)
- **Giảng viên hướng dẫn:** TS. Phạm Thế Phi
- **Sinh viên thực hiện:** Huỳnh Chí Nghĩa – B2306561
- **Công nghệ chính:** Flutter/Dart, PocketBase Backend, Provider, GoRouter
- **Nền tảng:** Android (máy ảo Emulator kết nối `http://10.0.2.2:8090` hoặc thiết bị thật kết nối LAN IP máy chủ PocketBase)
- **Phiên bản tài liệu:** v2.1 (Cập nhật từ v2.0: Chuẩn hóa toàn bộ tên Collection/Field và giá trị trạng thái CSDL PocketBase sang tiếng Việt không dấu `snake_case`; bổ sung đặc tả hiệu ứng chuyển trang chuẩn hóa với `go_router`)

> **Trạng thái tài liệu:** Đặc tả triển khai v2.1. Đây là tài liệu thiết kế hệ thống chi tiết phục vụ lập trình, kiểm thử và báo cáo niên luận. Các nội dung cập nhật qua từng phiên bản được tổng hợp ở Phụ lục A.

---

## Mục lục

- 1. Mục tiêu và phạm vi
- 2. Kiến trúc hệ thống và thư viện
- 3. Thiết kế cơ sở dữ liệu PocketBase (Collections & Rules)
- 4. Quy tắc nghiệp vụ
- 5. Điều hướng, màn hình và hiệu ứng chuyển trang
- 6. Local notification trên Android
- 7. Testing checklist
- Phụ lục A. Lịch sử thay đổi phiên bản (v1.5 → v2.0 → v2.1)

---

## 1. Mục tiêu và phạm vi

MediCare giúp người dùng quản lý danh mục thuốc cá nhân, thiết lập lịch uống, nhắc giờ qua thông báo cục bộ, theo dõi tồn kho, ghi nhận nhật ký tuân thủ và nhắc lịch hẹn tái khám. Toàn bộ dữ liệu được lưu trữ và đồng bộ thông qua máy chủ backend **PocketBase**. Ứng dụng không chẩn đoán bệnh, không tự ý đưa ra phác đồ điều trị và không thay đổi chỉ định y khoa.

### 1.1 Trong phạm vi

- **Xác thực người dùng (Authentication):** Đăng ký, đăng nhập tài khoản email/mật khẩu qua PocketBase (`users`); tự động duy trì phiên làm việc (`AsyncAuthStore`); hỗ trợ nút đăng nhập nhanh tài khoản thử nghiệm phục vụ báo cáo. Dữ liệu của người dùng nào được cô lập hoàn toàn cho người dùng đó.
- **Quản lý danh mục thuốc:** Thêm, xem chi tiết, sửa thông tin, ngưng sử dụng, kích hoạt lại và xóa vĩnh viễn (chỉ khi thuốc chưa phát sinh nhật ký).
- **Lập lịch uống linh hoạt:** Mỗi thuốc có thể có nhiều khung giờ uống trong ngày; mỗi khung giờ gắn liều dùng riêng biệt.
- **Thông báo nhắc uống thuốc cục bộ (Android):** Chạy offline trên thiết bị thông qua `flutter_local_notifications` + `timezone`, độc lập với trạng thái mạng; tự động đồng bộ (reconcile) khi sửa hoặc ngưng thuốc.
- **Nhật ký uống thuốc & Tồn kho:** Ghi nhận 4 trạng thái: `cho_uong`, `da_uong`, `bo_lo`, `bo_qua`; hỗ trợ uống muộn, hoàn tác trạng thái; tự động trừ kho và nạp thêm kho, cảnh báo thuốc sắp hết/hết hàng.
- **Cơ chế đồng bộ nhật ký (Sync & Backfill):** Tự động rà soát và sinh bù nhật ký cho các ngày chưa mở app; tự động chuyển các cữ quá hạn 120 phút sang trạng thái `bo_lo`.
- **Lịch hẹn tái khám:** Quản lý lịch khám bệnh và tự động phát thông báo nhắc trước giờ hẹn.
- **Trải nghiệm chuyển trang mượt mà:** Cấu hình hệ thống hiệu ứng chuyển trang đồng nhất qua `go_router` (`CustomTransitionPage`) theo từng ngữ cảnh màn hình (tab chính, trang chi tiết, biểu mẫu thêm/sửa, màn hình xác thực).
- **Lưu trữ dữ liệu tập trung qua PocketBase:** Toàn bộ thực thể được lưu thành các Collections đặt tên tiếng Việt không dấu trên PocketBase, cung cấp Web Admin Dashboard trực quan để đọc hiểu và kiểm chứng dữ liệu trong lúc lập trình và báo cáo.

### 1.2 Ngoài phạm vi

- Chẩn đoán hoặc tự ý đề xuất đơn thuốc.
- Mua bán, đặt hàng dược phẩm trực tuyến.
- Hỗ trợ nền tảng iOS, Web, Desktop (tập trung 100% Android).
- Liều chia nửa viên (0,5 viên) — phiên bản này chuẩn hóa đơn vị đếm được theo số nguyên.

### 1.3 Mức ưu tiên triển khai

| Hạng mục | Mức ưu tiên | Ghi chú |
|---|---|---|
| Xác thực tài khoản PocketBase (Đăng ký, Đăng nhập, Duy trì phiên) | **Bắt buộc** | Cô lập dữ liệu theo từng `user`. |
| Thuốc đếm được (`dang_bao_che = 'vien_dem'`, `he_so_quy_doi = 1`) và toàn bộ nghiệp vụ mục 4–6 | **Bắt buộc** | Đạt checklist mục 7 ở các nhóm [Bắt buộc]. |
| Schema hỗ trợ thuốc nước (`dang_bao_che = 'dang_long'`, `he_so_quy_doi = 100`) và hàm tiện ích số lượng | **Bắt buộc** | Định nghĩa sẵn trường `he_so_quy_doi` và hàm đổi hiển thị. |
| Hệ thống hiệu ứng chuyển trang chuẩn hóa trên `go_router` | **Bắt buộc** | Áp dụng đồng nhất toàn ứng dụng và tôn trọng tắt chuyển động hệ thống. |
| UI nhập/uống thuốc nước | Mở rộng | Thực hiện khi đã hoàn thiện MVP. |

---

## 2. Kiến trúc hệ thống và thư viện

### 2.1 Kiến trúc tổng thể (Client – Server)

```text
[ Thiết bị Android (Flutter App) ]
  ├── UI Layer (Screens, Widgets & Page Transitions)
  ├── State Management (ChangeNotifier Providers)
  ├── Repository Layer (Chuyển đổi Data Transfer Object, đóng gói gọi API)
  ├── Local Services:
  │     ├── LocalNotificationService (Nhắc giờ offline trên thiết bị)
  │     └── AppSyncService (Điều phối sinh nhật ký và reconcile thông báo)
  └── PocketBase Client SDK (Giao tiếp HTTP REST API & SSE Realtime)
            │
            ▼ (HTTP / JSON qua Wi-Fi hoặc 10.0.2.2:8090)
[ Máy chủ PocketBase Backend ]
  ├── SQLite Database nhúng (users, thuoc, lich_uong_thuoc,
  │                          nhat_ky_uong_thuoc, lich_hen_tai_kham, cai_dat_nguoi_dung)
  ├── Built-in Auth & Token Management (JWT)
  ├── API Rules (Phân quyền truy cập theo @request.auth.id)
  └── PocketBase Web Admin Dashboard (http://localhost:8090/_/)
```

### 2.2 Cấu trúc thư mục mã nguồn Flutter

```text
lib/
├── core/
│   ├── constants/       # AppColors, AppTheme, AppStrings, hằng số nghiệp vụ & tên Collection/Field
│   ├── network/         # PocketBaseService (Singleton client kết nối Backend)
│   ├── notifications/   # LocalNotificationService, NotificationIdAllocator
│   ├── sync/            # AppSyncService (sinh log bù, chuyển bo_lo, reconcile)
│   ├── router/          # GoRouter cấu hình tuyến màn hình, Auth Guard & page_transitions.dart
│   └── utils/           # Formatters (formatScaledQuantity), validators, date helpers
├── models/              # User, Medicine, MedicationSchedule, MedicationLog, Appointment, UserSettings
├── repositories/        # AuthRepo, MedicineRepo, ScheduleRepo, LogRepo, AppointmentRepo, SettingsRepo
├── providers/           # AuthProvider, MedicineProvider, LogProvider, AppointmentProvider, SettingsProvider
├── views/               # auth/ home/ medicines/ schedule/ history/ appointments/ settings/
├── widgets/             # Thành phần UI dùng chung (Card, Badge, Button, Input)
└── main.dart            # Khởi tạo DI, múi giờ, notification channel và app root
```

### 2.3 Danh mục thư viện (`pubspec.yaml`)

| Package | Phiên bản gợi nghị | Mục đích sử dụng |
|---|---|---|
| `pocketbase` | `^0.19.0` | Client chính thức giao tiếp PocketBase REST API & Realtime |
| `shared_preferences` | `^2.2.0` | Lưu phiên đăng nhập PocketBase token (`AsyncAuthStore`) |
| `provider` | `^6.1.0` | Quản lý trạng thái ứng dụng |
| `go_router` | `^14.0.0` | Điều hướng màn hình, Auth Redirect Guard và hiệu ứng chuyển trang (`CustomTransitionPage`) |
| `flutter_local_notifications` | `^17.0.0` | Bật thông báo nhắc giờ cục bộ trên Android |
| `timezone` | `^0.9.0` | Lên lịch thông báo chính xác theo múi giờ |
| `flutter_timezone` | `^3.0.0` | Đọc tên múi giờ thực tế của thiết bị (`tz.setLocalLocation`) |
| `intl` | `^0.20.0` | Định dạng chuỗi ngày tháng và số hiển thị |
| `flutter_slidable` | `^3.1.0` | Thao tác vuốt nhanh trên item danh sách |
| `google_fonts` | `^6.2.0` | Typography giao diện (chế độ offline bundle sẵn font) |

---

## 3. Thiết kế cơ sở dữ liệu PocketBase (Collections & Rules)

Toàn bộ thực thể được quản lý dưới dạng **Collections** trên PocketBase. Tên Collection, tên trường (Field) và các giá trị `Select` đều được đặt bằng **tiếng Việt không dấu (`snake_case`)** để dễ đọc hiểu trực tiếp trong mã nguồn và trên PocketBase Web Admin Dashboard.

> **Lưu ý về collection & trường hệ thống PocketBase:** Collection xác thực mặc định **`users`** và các trường hệ thống (`id`, `username`, `email`, `name`, `avatar`, `password`, `verified`, `created`, `updated`) được giữ nguyên theo mặc định của PocketBase; toàn bộ 5 bảng nghiệp vụ và các trường tự định nghĩa sử dụng tiếng Việt không dấu (`snake_case`).

Mỗi bản ghi dữ liệu người dùng đều có quan hệ khóa ngoại (Relation) `user` trỏ thẳng về collection `users` để phân quyền bảo mật.

### 3.1 Quy ước số lượng và thời gian

- **Số lượng:** Không dùng số thực (`float`/`double`) để lưu liều lượng hay tồn kho. Toàn bộ lưu dưới dạng số nguyên đã nhân với hệ số `he_so_quy_doi`:
  - Thuốc đếm được (`dang_bao_che = 'vien_dem'`): `he_so_quy_doi = 1` (ví dụ 2 viên lưu `2`).
  - Thuốc nước (`dang_bao_che = 'dang_long'`): `he_so_quy_doi = 100` (ví dụ 2,5 ml lưu `250`; 100 ml lưu `10000`).
- **Thời gian:**
  - Ngày: `YYYY-MM-DD`.
  - Khung giờ: `HH:mm` (24 giờ).
  - Mốc thời gian kết hợp: `YYYY-MM-DD HH:mm` (`thoi_gian_hen`, `hieu_luc_tu`, `thoi_diem_xoa`).
  - Mốc thời gian sự kiện: Chuỗi ISO 8601 (`thoi_gian_da_uong`, `created`, `updated`).

---

### 3.2 Sơ đồ quan hệ thực thể (ERD)

```mermaid
erDiagram
    users ||--o{ thuoc : "so_huu"
    users ||--o{ lich_uong_thuoc : "so_huu"
    users ||--o{ nhat_ky_uong_thuoc : "so_huu"
    users ||--o{ lich_hen_tai_kham : "so_huu"
    users ||--o| cai_dat_nguoi_dung : "cau_hinh"
    thuoc ||--o{ lich_uong_thuoc : "co_cac_cu"
    thuoc ||--o{ nhat_ky_uong_thuoc : "lich_su_uong"
    lich_uong_thuoc ||--o{ nhat_ky_uong_thuoc : "sinh_ra"
```

---

### 3.3 Chi tiết các Collections trên PocketBase

#### 1. Collection `users` (Built-in Auth Collection — giữ mặc định của PocketBase)

PocketBase cung cấp sẵn collection xác thực này phục vụ đăng ký, đăng nhập và cấp JWT token:
- `id` (Text, PK hệ thống, 15 ký tự ngẫu nhiên)
- `username` (Text, tên đăng nhập hệ thống)
- `email` (Email, duy nhất)
- `name` (Text, tên hiển thị người dùng)
- `avatar` (File, ảnh đại diện tùy chọn)
- *(Trường hệ thống tự động: `password`, `verified`, `created`, `updated`)*

*API Rules (mặc định PocketBase):*
- List / View / Update / Delete: `id = @request.auth.id`
- Create (Đăng ký): `""` (Cho phép đăng ký công khai)

---

#### 2. Collection `thuoc` (Danh mục thuốc)

| Trường (Field) | Kiểu dữ liệu | Ràng buộc / Giá trị mặc định | Giải thích ý nghĩa |
|---|---|---|---|
| `id` | Text (PK) | 15 ký tự tự sinh | Mã định danh thuốc |
| `user` | Relation (`users`) | Bắt buộc, Cascade Delete | Thuộc quyền sở hữu của người dùng |
| `ten_thuoc` | Text | Bắt buộc, Không rỗng | Tên thương mại / hoạt chất của thuốc |
| `ham_luong` | Text | Tùy chọn | Hàm lượng/nồng độ (ví dụ: "500 mg", "5 mg") |
| `dang_bao_che` | Select | Bắt buộc: `vien_dem`, `dang_long` | Dạng bào chế (đếm được / dạng lỏng) |
| `don_vi_tinh` | Text | Bắt buộc (`viên`, `nang`, `gói`, `ml`) | Đơn vị tính tồn kho |
| `he_so_quy_doi` | Number | Bắt buộc: `1` hoặc `100` | Hệ số nhân lưu số nguyên chính xác |
| `so_luong_ton` | Number | Mặc định `0`, Không âm | Tồn kho hiện có (đã nhân `he_so_quy_doi`) |
| `nguong_canh_bao_ton` | Number | Mặc định `0`, Không âm | Ngưỡng báo động thuốc sắp hết (đã nhân `he_so_quy_doi`) |
| `ngay_bat_dau` | Text | Bắt buộc, `YYYY-MM-DD` | Ngày bắt đầu của đợt dùng hiện tại |
| `ngay_ket_thuc` | Text | Tùy chọn, `YYYY-MM-DD` | Ngày kết thúc đợt điều trị (nếu có) |
| `huong_dan` | Text | Tùy chọn | Hướng dẫn (trước ăn, sau ăn, uống nhiều nước) |
| `mau_sac` | Text | Tùy chọn (Mã Hex) | Màu nhận diện trên giao diện |
| `bieu_tuong` | Text | Tùy chọn (Tên icon) | Biểu tượng nhận diện thuốc |
| `dang_hoat_dong` | Bool | Mặc định `true` | Trạng thái: `true` (đang dùng), `false` (đã ngưng) |

*API Rules (List / View / Create / Update / Delete):* `@request.auth.id != "" && user = @request.auth.id` (Chỉ người sở hữu mới được xem/thêm/sửa/xóa).

---

#### 3. Collection `lich_uong_thuoc` (Khung giờ uống)

| Trường (Field) | Kiểu dữ liệu | Ràng buộc / Giá trị mặc định | Giải thích ý nghĩa |
|---|---|---|---|
| `id` | Text (PK) | 15 ký tự | Mã cữ uống |
| `user` | Relation (`users`) | Bắt buộc, Cascade Delete | Người dùng sở hữu |
| `thuoc` | Relation (`thuoc`) | Bắt buộc, Cascade Delete | Thuốc gắn với cữ uống này |
| `gio_uong` | Text | Bắt buộc, dạng `HH:mm` (00:00–23:59) | Khung giờ uống trong ngày |
| `lieu_luong` | Number | Bắt buộc, Lớn hơn `0` | Liều uống mỗi lần (đã nhân `he_so_quy_doi`) |
| `dang_hoat_dong` | Bool | Mặc định `true` | `true`: đang chạy; `false`: đã ngưng |
| `hieu_luc_tu` | Text | Bắt buộc, `YYYY-MM-DD HH:mm` | Mốc sớm nhất được phép sinh nhật ký / nhắc giờ |
| `thoi_diem_xoa` | Text | Tùy chọn, `YYYY-MM-DD HH:mm` | Khác null nếu cữ bị người dùng xóa riêng |

*API Rules:* `@request.auth.id != "" && user = @request.auth.id`

*Chỉ mục duy nhất (Index):* `CREATE UNIQUE INDEX ux_lich_uong_dang_chay ON lich_uong_thuoc(thuoc, gio_uong) WHERE dang_hoat_dong = true` (Chống tạo trùng giờ cho cùng một thuốc).

---

#### 4. Collection `nhat_ky_uong_thuoc` (Nhật ký uống thuốc)

| Trường (Field) | Kiểu dữ liệu | Ràng buộc / Giá trị mặc định | Giải thích ý nghĩa |
|---|---|---|---|
| `id` | Text (PK) | 15 ký tự | Mã nhật ký |
| `user` | Relation (`users`) | Bắt buộc, Cascade Delete | Người dùng sở hữu |
| `thuoc` | Relation (`thuoc`) | Bắt buộc *(Không Cascade Delete)* | Thuốc được uống |
| `lich_uong` | Relation (`lich_uong_thuoc`) | Bắt buộc *(Không Cascade Delete)* | Cữ uống sinh ra nhật ký này |
| `ngay_hen` | Text | Bắt buộc, `YYYY-MM-DD` | Ngày ấn định cữ uống |
| `thoi_gian_hen` | Text | Bắt buộc, `YYYY-MM-DD HH:mm` | Mốc ngày giờ ấn định cữ uống |
| `thoi_gian_da_uong` | Text | Tùy chọn, ISO 8601 | Thời điểm thực tế bấm "Đã uống" |
| `lieu_luong_luu` | Number | Bắt buộc, Lớn hơn `0` | Snapshot liều lượng tại lúc sinh nhật ký |
| `don_vi_luu` | Text | Bắt buộc | Snapshot đơn vị tính tại lúc sinh nhật ký |
| `he_so_quy_doi_luu` | Number | Bắt buộc (`1` hoặc `100`) | Snapshot hệ số quy đổi tại lúc sinh nhật ký |
| `trang_thai` | Select | Bắt buộc: `cho_uong`, `da_uong`, `bo_lo`, `bo_qua` | Trạng thái cữ thuốc (mặc định `cho_uong`) |
| `ghi_chu` | Text | Tùy chọn | Ghi chú người dùng |

*API Rules:* `@request.auth.id != "" && user = @request.auth.id`

*Chỉ mục duy nhất (Index):* `CREATE UNIQUE INDEX ux_nhat_ky_lich_ngay ON nhat_ky_uong_thuoc(lich_uong, ngay_hen)` để chống sinh trùng lặp nhật ký khi mở app nhiều lần.

---

#### 5. Collection `lich_hen_tai_kham` (Lịch hẹn tái khám)

| Trường (Field) | Kiểu dữ liệu | Ràng buộc / Giá trị mặc định | Giải thích ý nghĩa |
|---|---|---|---|
| `id` | Text (PK) | 15 ký tự | Mã lịch hẹn |
| `user` | Relation (`users`) | Bắt buộc, Cascade Delete | Người dùng sở hữu |
| `tieu_de` | Text | Bắt buộc, Không rỗng | Tiêu đề lịch khám (Khám tim mạch, Răng hàm mặt) |
| `bac_si_benh_vien` | Text | Tùy chọn | Tên bác sĩ hoặc cơ sở y tế |
| `thoi_gian_hen` | Text | Bắt buộc, `YYYY-MM-DD HH:mm` | Ngày giờ hẹn khám |
| `nhac_truoc_gio` | Number | Mặc định `24`, Không âm | Số giờ cần nhắc trước khi đến hẹn |
| `da_hoan_thanh` | Bool | Mặc định `false` | Đã hoàn thành buổi khám hay chưa |
| `ghi_chu` | Text | Tùy chọn | Cần nhịn ăn sáng, mang sổ khám cũ... |

*API Rules:* `@request.auth.id != "" && user = @request.auth.id`

---

#### 6. Collection `cai_dat_nguoi_dung` (Cài đặt người dùng)

| Trường (Field) | Kiểu dữ liệu | Ràng buộc / Giá trị mặc định | Giải thích ý nghĩa |
|---|---|---|---|
| `id` | Text (PK) | 15 ký tự | Mã cài đặt |
| `user` | Relation (`users`) | Bắt buộc, Cascade Delete, Duy nhất (Unique) | Cấu hình riêng cho người dùng này |
| `bat_am_thanh` | Bool | Mặc định `true` | Bật/tắt âm thanh nhắc nhở |
| `bat_rung` | Bool | Mặc định `true` | Bật/tắt rung nhắc nhở |
| `ngay_dong_bo_cuoi` | Text | Tùy chọn, `YYYY-MM-DD` | Ngày đồng bộ gần nhất |
| `mui_gio` | Text | Tùy chọn | Múi giờ thiết bị ghi nhận (ví dụ `Asia/Ho_Chi_Minh`) |

*API Rules:* `@request.auth.id != "" && user = @request.auth.id`

*Chỉ mục duy nhất (Index):* `CREATE UNIQUE INDEX ux_cai_dat_user ON cai_dat_nguoi_dung(user)` (Đảm bảo mỗi người dùng chỉ có duy nhất 1 bản ghi cài đặt).

---

## 4. Quy tắc nghiệp vụ

### 4.1 Hằng số nghiệp vụ chuẩn

| Hằng số | Giá trị | Ý nghĩa |
|---|---|---|
| `kMissedGraceMinutes` | 120 | Sau `thoi_gian_hen` + 120 phút mà chưa xác nhận thì cữ `cho_uong` chuyển thành `bo_lo` |
| `kMaxBackfillDays` | 60 | Số ngày tối đa được quét sinh bù nhật ký khi người dùng không mở app lâu ngày |
| `kRollingWindowDays` | 14 | Cửa sổ số ngày lập thông báo một lần cho thuốc có ngày kết thúc `ngay_ket_thuc` |

---

### 4.2 Vòng đời trạng thái nhật ký uống thuốc

```mermaid
stateDiagram-v2
    [*] --> cho_uong: Tự động sinh hàng ngày
    cho_uong --> da_uong: Người dùng bấm "Đã uống" (Trừ tồn kho)
    cho_uong --> bo_qua: Người dùng bấm "Bỏ qua" (Không đổi kho)
    cho_uong --> bo_lo: Quá hạn 120 phút (Tự động chuyển lúc đồng bộ)

    bo_lo --> da_uong: Bấm "Uống muộn" (Xác nhận hộp thoại, Trừ tồn kho)

    da_uong --> cho_uong: Hoàn tác (Trong vòng 120 phút, Hoàn trả kho)
    da_uong --> bo_lo: Hoàn tác (Nếu đã quá 120 phút, Hoàn trả kho)
    bo_qua --> cho_uong: Hủy bỏ qua (Trong vòng 120 phút)
    bo_qua --> bo_lo: Hủy bỏ qua (Nếu đã quá 120 phút)
```

---

### 4.3 Xác nhận "Đã uống" và Trừ tồn kho

Thực hiện an toàn thông qua tầng `LogRepository` và `MedicineRepository`:

1. **Kiểm tra trạng thái:** Chỉ cho phép chuyển sang `da_uong` nếu `trang_thai` hiện tại là `cho_uong` hoặc `bo_lo`. Nếu đã là `da_uong` thì bỏ qua (Idempotent).
2. **Kiểm tra tương thích:** Kiểm tra snapshot đơn vị (`don_vi_luu`) và hệ số quy đổi (`he_so_quy_doi_luu`) của nhật ký với cấu hình hiện tại của bản ghi `thuoc`.
3. **Kiểm tra tồn kho:**
   - Lấy tồn kho hiện tại `so_luong_ton` từ collection `thuoc` trên PocketBase.
   - Nếu `so_luong_ton < log.lieu_luong_luu`: Từ chối thực hiện, ném ngoại lệ `InsufficientStockException`, hiển thị cảnh báo trên UI kèm nút tắt dẫn tới nạp kho.
4. **Cập nhật dữ liệu trên PocketBase:**
   - Cập nhật `thuoc`: `so_luong_ton = so_luong_ton - log.lieu_luong_luu`.
   - Cập nhật `nhat_ky_uong_thuoc`: `trang_thai = 'da_uong'`, `thoi_gian_da_uong = now.toIso8601String()`.
5. **Đồng bộ State:** `LogProvider` báo cho `MedicineProvider` tải lại danh sách thuốc để cập nhật badge số lượng tồn kho ngay lập tức.

---

### 4.4 Cơ chế đồng bộ tổng thể (AppSyncService)

Hàm `AppSyncService.sync(reason)` là điểm vào duy nhất để đồng bộ ứng dụng với thời gian thực tế:

1. **Thời điểm kích hoạt:**
   - Khi app vừa khởi động và đã đăng nhập thành công.
   - Khi app từ nền chuyển sang foreground (`AppLifecycleState.resumed`).
   - Sau khi thêm, sửa, ngưng thuốc hoặc đổi lịch uống.
   - Khi người dùng chuyển vào tab Home, Lịch hôm nay hoặc Lịch sử.
   - Định kỳ mỗi 60 giây khi app đang mở: chỉ quét nhanh chuyển `cho_uong` thành `bo_lo` nếu quá hạn.
2. **Các bước thực thi:**
   - **Bước 1: Sinh bù nhật ký (Backfill):** Quét từ `max(ngay_bat_dau, ngay_dong_bo_cuoi, hôm_nay - 60 ngày)` đến `hôm_nay`. Với mỗi cữ đang hoạt động (`dang_hoat_dong = true`), nếu chưa tồn tại bản ghi trong `nhat_ky_uong_thuoc` thì gọi PocketBase tạo mới với `trang_thai = 'cho_uong'`.
   - **Bước 2: Cập nhật cữ bỏ lỡ:** Các bản ghi có `trang_thai == 'cho_uong'` và `thoi_gian_hen < (now - 120 phút)` được cập nhật thành `trang_thai = 'bo_lo'`.
   - **Bước 3: Lưu mốc đồng bộ:** Cập nhật `ngay_dong_bo_cuoi = hôm_nay` vào `cai_dat_nguoi_dung`.
   - **Bước 4: Reconcile thông báo cục bộ:** Gọi `LocalNotificationService.reconcile()` để đảm bảo danh sách báo thức trên điện thoại khớp 100% với dữ liệu mới nhất.

---

### 4.5 Công thức tính Tỷ lệ tuân thủ (Adherence Rate)

$$\text{Tỷ lệ tuân thủ} = \frac{\text{Số cữ } \texttt{da\_uong}}{\text{Số cữ } \texttt{da\_uong} + \text{Số cữ } \texttt{bo\_lo}} \times 100\%$$

*Quy tắc chuẩn mực:*
- Chỉ tính dựa trên các cữ **đã đến hạn** (`da_uong` và `bo_lo`).
- Các cữ `cho_uong` (chưa đến giờ) và `bo_qua` (người dùng chủ động bỏ qua theo chỉ định) **hoàn toàn không nằm trong mẫu số**.
- Cữ uống muộn (`bo_lo` → `da_uong`) được tính là `da_uong`.
- **Trường hợp mẫu số bằng 0** (chưa có cữ nào đến hạn trong ngày): Hiển thị ký tự `" — "` hoặc `"Chưa có cữ đến hạn"`, tuyệt đối **không được tự ý hiển thị 100%**.

---

### 4.6 Hoàn tác và Quản lý kho thuốc

- **Hoàn tác cữ đã uống:** Khi bấm "Hoàn tác", hệ thống hoàn lại đúng số lượng `lieu_luong_luu` từ snapshot vào `so_luong_ton` của `thuoc`. Trường `trang_thai` của nhật ký được đưa về:
  - `cho_uong` nếu `now <= thoi_gian_hen + 120 phút`.
  - `bo_lo` nếu `now > thoi_gian_hen + 120 phút`.
  - Xóa trắng trường `thoi_gian_da_uong`.
- **Cảnh báo tồn kho:**
  - **Sắp hết thuốc:** Khi $0 < \text{so\_luong\_ton} \le \text{nguong\_canh\_bao\_ton}$.
  - **Hết thuốc:** Khi $\text{so\_luong\_ton} = 0$.
  - Màn hình sửa thông tin thuốc: Trường số lượng tồn kho là **Chỉ đọc (Read-only)**; người dùng chỉ được tăng kho thông qua tính năng "Nạp thêm kho" (Restock).

---

## 5. Điều hướng, màn hình và hiệu ứng chuyển trang

Hệ thống điều hướng sử dụng **`go_router`** kết hợp **Auth Guard (Chuyển hướng đăng nhập tự động)** và **hiệu ứng chuyển trang chuẩn hóa (`CustomTransitionPage`)**.

### 5.1 Danh sách Route

| Tuyến đường (Route) | Màn hình tương ứng | Nhóm hiệu ứng | Mô tả & Phân quyền |
|---|---|---|---|
| `/login` | `LoginScreen` | Auth Fade | Đăng nhập tài khoản (Email/Mật khẩu), nút Đăng nhập mẫu |
| `/register` | `RegisterScreen` | Auth Fade | Đăng ký tài khoản mới trên PocketBase (`users`) |
| `/` | `HomeScreen` | Tab Fade | Trang chủ: Thống kê tuân thủ, Cữ kế tiếp, Cảnh báo kho |
| `/medicines` | `MedicineListScreen` | Tab Fade | Danh sách thuốc đang dùng và đã ngưng |
| `/medicines/new` | `AddEditMedicineScreen` | Modal Slide-Up | Thêm thuốc mới và tạo các khung giờ uống |
| `/medicines/:id` | `MedicineDetailScreen` | Detail Slide-Left | Chi tiết thuốc: Lịch uống, Nạp kho, Ngưng, Kích hoạt |
| `/medicines/:id/edit` | `AddEditMedicineScreen` | Modal Slide-Up | Sửa thông tin thuốc (chỉ đọc tồn kho) |
| `/schedule` | `DailyScheduleScreen` | Tab Fade | Lịch uống thuốc theo ngày (Sáng, Trưa, Chiều, Tối) |
| `/history` | `MedicationHistoryScreen` | Tab Fade | Lịch sử tuân thủ, lọc theo ngày/trạng thái |
| `/appointments` | `AppointmentsScreen` | Tab Fade | Danh sách lịch hẹn tái khám |
| `/appointments/new` | `AddEditAppointmentScreen` | Modal Slide-Up | Tạo lịch hẹn mới |
| `/appointments/:id/edit` | `AddEditAppointmentScreen` | Modal Slide-Up | Sửa thông tin lịch hẹn |
| `/settings` | `SettingsScreen` | Detail Slide-Left | Cài đặt chuông/rung, Test chuông 5s, Đăng xuất |

### 5.2 Cơ chế Auth Guard (Chặn truy cập trái phép)

```dart
redirect: (BuildContext context, GoRouterState state) {
  final isLoggedIn = pb.authStore.isValid;
  final isAuthRoute = state.matchedLocation == '/login' || state.matchedLocation == '/register';

  if (!isLoggedIn && !isAuthRoute) return '/login';
  if (isLoggedIn && isAuthRoute) return '/';
  return null;
}
```

### 5.3 Hiệu ứng chuyển trang (Page Transitions)

Toàn bộ hiệu ứng chuyển trang được đóng gói tập trung trong `lib/core/router/page_transitions.dart` và gán qua thuộc tính `pageBuilder` của từng `GoRoute` thay vì dùng hiệu ứng mặc định rời rạc.

#### Bảng quy chuẩn hiệu ứng theo ngữ cảnh

| Nhóm màn hình | Hiệu ứng áp dụng | Thời lượng (Forward / Reverse) | Đường cong (Curve) | Mục đích UX |
|---|---|---|---|---|
| **Tab Fade** (Chuyển tab thanh điều hướng dưới) | `FadeTransition` (`0.0 → 1.0`) | `180 ms` / `150 ms` | `Curves.easeOut` | Đổi tab tức thì, mượt mắt, không gây cảm giác giật ngang |
| **Detail Slide-Left** (Vào trang chi tiết, Cài đặt) | `SlideTransition` từ phải sang trái (`Offset(0.18, 0) → Offset.zero`) + `FadeTransition` | `280 ms` / `220 ms` | `Curves.easeOutCubic` | Tạo cảm giác đi sâu vào phân cấp màn hình con |
| **Modal Slide-Up** (Biểu mẫu Thêm / Sửa) | `SlideTransition` từ dưới lên (`Offset(0, 0.12) → Offset.zero`) + `FadeTransition` | `280 ms` / `220 ms` | `Curves.easeOutCubic` | Tạo cảm giác mở khung nhập liệu (sheet/modal) rõ ràng |
| **Auth Fade** (`/login` ↔ `/register` → `/`) | `FadeTransition` + `ScaleTransition` nhẹ (`0.98 → 1.0`) | `250 ms` / `200 ms` | `Curves.easeInOut` | Chuyển ngữ cảnh đăng nhập/vào ứng dụng tự nhiên |

#### Quy tắc bổ trợ & Khả năng truy cập (Accessibility)

1. **Tôn trọng cài đặt thiết bị:** Kiểm tra `MediaQuery.disableAnimationsOf(context)`. Nếu người dùng bật chế độ giảm chuyển động (Reduce Motion) trên Android, trả về trực tiếp `child` không áp dụng animation (`Duration.zero`).
2. **Hero Animation (Mở rộng UX):** Gắn widget `Hero(tag: 'medicine_icon_${medicine.id}')` cho biểu tượng/màu nhận diện thuốc giữa `MedicineListScreen` và `MedicineDetailScreen` để tạo chuyển động liên kết mượt mà.
3. **Giữ trạng thái tab chính:** Sử dụng `StatefulShellRoute.indexedStack` (hoặc giữ trạng thái scroll) cho 5 tab chính để khi chuyển tab không làm mất vị trí cuộn của người dùng.

#### Mã mẫu chuẩn hóa (`lib/core/router/page_transitions.dart`)

```dart
CustomTransitionPage<T> buildAppTransitionPage<T>({
  required LocalKey key,
  required Widget child,
  required AppTransitionType type,
}) {
  final duration = switch (type) {
    AppTransitionType.tabFade => const Duration(milliseconds: 180),
    AppTransitionType.authFade => const Duration(milliseconds: 250),
    AppTransitionType.detailSlideLeft ||
    AppTransitionType.modalSlideUp => const Duration(milliseconds: 280),
  };

  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      return switch (type) {
        AppTransitionType.tabFade => FadeTransition(opacity: curved, child: child),
        AppTransitionType.authFade => FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        AppTransitionType.detailSlideLeft => FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.18, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
        AppTransitionType.modalSlideUp => FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
      };
    },
  );
}
```

---

## 6. Local notification trên Android

Hệ thống thông báo chạy **hoàn toàn cục bộ trên thiết bị**, đảm bảo đến giờ uống thuốc là điện thoại reo chuông/rung kể cả khi không có kết nối mạng tới PocketBase.

### 6.1 Cấu hình quyền và múi giờ

1. **Quyền thông báo (Android 13+):** Xin quyền `POST_NOTIFICATIONS` lúc runtime. Nếu người dùng từ chối, app vẫn ghi nhận thủ công và hiện banner nhắc nhở.
2. **Báo thức chính xác (Exact Alarm - Android 12+):** Khai báo `SCHEDULE_EXACT_ALARM`. Nếu chưa được cấp quyền, fallback sang `AndroidScheduleMode.inexactAllowWhileIdle`.
3. **Múi giờ:** Khởi tạo `tz.initializeTimeZones()`, đọc tên múi giờ qua `flutter_timezone` và gọi `tz.setLocalLocation()`. Mặc định dự phòng `Asia/Ho_Chi_Minh`.

### 6.2 Cấp phát ID thông báo (NotificationIdAllocator)

Dùng công thức ánh xạ băm số nguyên 32-bit từ chuỗi ID hoặc mã số nguyên, phân bổ theo các dải không giao nhau:
- **Lịch uống lặp hàng ngày (không có `ngay_ket_thuc`):** Dải `1 … 999.999`.
- **Lịch uống một lần theo cửa sổ 14 ngày (có `ngay_ket_thuc`):** Dải `1.000.000 … 99.999.999`.
- **Lịch hẹn tái khám:** Dải `100.000.000 … 199.999.999`.
- **Nút Test chuông 5 giây:** Cố định `2.000.000.000`.

### 6.3 Cơ chế Reconcile (Tự động đồng bộ báo thức)

Sau mỗi lần thao tác dữ liệu thành công (Thêm/Sửa/Ngưng thuốc, Đổi cữ, Đồng bộ):
1. Đọc danh sách cữ thuốc đang hoạt động (`lich_uong_thuoc.dang_hoat_dong = true`) của các thuốc đang hoạt động (`thuoc.dang_hoat_dong = true`) từ PocketBase.
2. Lấy danh sách thông báo đang chờ của hệ thống qua `getPendingNotificationRequests()`.
3. Hủy bỏ những thông báo không còn tồn tại hoặc thuộc về thuốc đã ngưng.
4. Lập lịch bổ sung cho các cữ còn thiếu.

### 6.4 Định dạng số lượng trong nội dung thông báo

Sử dụng hàm xử lý số nguyên đã quy đổi tuyệt đối chính xác (không dùng `double`):

```dart
String formatScaledQuantity(int scaled, int scale) {
  if (scaled < 0 || (scale != 1 && scale != 100)) {
    throw ArgumentError('Hệ số scale hoặc giá trị scaled không hợp lệ');
  }
  if (scale == 1) return '$scaled';
  final whole = scaled ~/ scale;
  final frac = scaled % scale;
  if (frac == 0) return '$whole';
  final f = frac.toString().padLeft(2, '0');
  return '$whole.${f.endsWith('0') ? f.substring(0, 1) : f}';
}
```

*Ví dụ hiển thị thông báo:*
- Với thuốc viên (`he_so_quy_doi = 1`): `"Uống 2 viên"`
- Với thuốc nước (`he_so_quy_doi = 100`): `"Uống 2.5 ml"`

---

## 7. Testing checklist (Kịch bản kiểm thử nghiệm thu)

Nhãn **[Bắt buộc]** là điều kiện tiên quyết để nghiệm thu niên luận trước Hội đồng.

### 7.1 Xác thực & Kết nối PocketBase
- [ ] [Bắt buộc] Đăng ký tài khoản mới thành công; kiểm tra trên PocketBase Admin Web xuất hiện bản ghi mới trong collection `users`.
- [ ] [Bắt buộc] Đăng nhập đúng email/mật khẩu: vào thẳng `HomeScreen`. Đăng nhập sai: hiển thị thông báo lỗi rõ ràng.
- [ ] [Bắt buộc] Nút "Đăng nhập tài khoản mẫu": tự động đăng nhập tài khoản demo chỉ bằng 1 chạm phục vụ báo cáo.
- [ ] [Bắt buộc] Tắt app mở lại: Tự động giữ phiên đăng nhập qua token, không bắt đăng nhập lại.
- [ ] [Bắt buộc] Đăng xuất: Xóa token và điều hướng về màn hình `/login`.
- [ ] [Bắt buộc] Đăng nhập 2 tài khoản khác nhau trên 2 phiên: Mỗi tài khoản chỉ xem được thuốc của chính mình (kiểm chứng API Rules theo `user = @request.auth.id`).

### 7.2 Nghiệp vụ Thuốc & Tồn kho
- [ ] [Bắt buộc] Thêm thuốc viên: 10 viên, liều 2 viên. Sau khi bấm "Đã uống": `so_luong_ton` trên PocketBase giảm còn 8 viên.
- [ ] [Bắt buộc] Không cho phép nhập tồn kho âm, liều bằng 0; từ chối đơn vị không hợp lệ.
- [ ] [Bắt buộc] `so_luong_ton` ≤ `nguong_canh_bao_ton`: hiển thị nhãn màu cam "Sắp hết thuốc". `so_luong_ton` = 0: hiển thị nhãn đỏ "Hết thuốc".
- [ ] [Bắt buộc] Nạp thêm kho: Tồn kho tăng chính xác, nhãn cảnh báo biến mất.
- [ ] [Bắt buộc] Màn hình sửa thuốc: Trường tồn kho bị khóa chỉ đọc (không cho sửa tay trực tiếp).
- [ ] [Bắt buộc] Unit test hàm `formatScaledQuantity`: `(2, 1) -> "2"`; `(250, 100) -> "2.5"`; `(9750, 100) -> "97.5"`.

### 7.3 Nhật ký, Đồng bộ & Vòng đời cữ uống
- [ ] [Bắt buộc] Mở app nhiều lần trong ngày: Không sinh trùng lặp cữ thuốc (nhờ Unique Index trên `lich_uong` + `ngay_hen` của bảng `nhat_ky_uong_thuoc`).
- [ ] [Bắt buộc] Bấm "Đã uống" liên tục 2 lần: Chỉ trừ kho duy nhất 1 lần.
- [ ] [Bắt buộc] Kho thuốc không đủ cho liều uống: Báo lỗi "Không đủ thuốc trong kho", không đổi `trang_thai`, `so_luong_ton` không bị âm, có nút dẫn tới nạp kho.
- [ ] [Bắt buộc] Uống muộn (Cữ đã quá 120 phút chuyển thành `bo_lo`): Bấm "Đã uống" vẫn trừ kho đúng và cập nhật thành `da_uong`.
- [ ] [Bắt buộc] Hoàn tác cữ `da_uong`: Tồn kho được cộng hoàn trả chính xác số lượng `lieu_luong_luu`; xóa trắng `thoi_gian_da_uong`.
- [ ] [Bắt buộc] Khi chưa có cữ nào đến hạn: Tỷ lệ tuân thủ hiển thị `" — "`, không được hiển thị 100%.

### 7.4 Thông báo cục bộ Android
- [ ] [Bắt buộc] Bấm nút "Test chuông 5 giây" trong Cài đặt: 5 giây sau điện thoại phát thông báo có âm thanh và rung.
- [ ] [Bắt buộc] Đến giờ hẹn uống thuốc: Thông báo hiển thị đúng tên thuốc và liều lượng (`"Uống 2 viên"`).
- [ ] [Bắt buộc] Bấm vào thông báo: Ứng dụng mở đúng màn hình lịch uống `/schedule`.
- [ ] [Bắt buộc] Ngưng sử dụng một thuốc (`dang_hoat_dong = false`): Toàn bộ thông báo nhắc nhở tương lai của thuốc đó tự động bị hủy (Reconcile).

### 7.5 Hiệu ứng chuyển trang & Trải nghiệm (UI/UX)
- [ ] [Bắt buộc] Chuyển qua lại giữa các tab chính (Home, Lịch uống, Thuốc, Lịch sử, Lịch hẹn): áp dụng hiệu ứng `FadeTransition` mượt mà, không giật khung hình.
- [ ] [Bắt buộc] Mở chi tiết thuốc (`/medicines/:id`) hoặc Cài đặt (`/settings`): áp dụng trượt ngang từ phải sang trái kết hợp mờ dần (`Detail Slide-Left`) và quay lại mượt.
- [ ] [Bắt buộc] Mở màn hình Thêm/Sửa thuốc hoặc Lịch hẹn: áp dụng trượt từ dưới lên (`Modal Slide-Up`).
- [ ] [Bắt buộc] Chuyển giữa `/login`, `/register` và vào `/`: áp dụng `Auth Fade` rõ ràng, không chớp màn hình.
- [ ] Bật tùy chọn "Xóa hoạt ảnh" (Remove animations) trong Cài đặt Android: ứng dụng tự bỏ qua hiệu ứng chuyển trang mà không phát sinh lỗi.

---

## Phụ lục A. Lịch sử thay đổi phiên bản (v1.5 → v2.0 → v2.1)

### A.1 Thay đổi v1.5 → v2.0 (Chuyển đổi PocketBase)

| Hạng mục | Phiên bản v1.5 (Cũ) | Phiên bản v2.0 | Lý do điều chỉnh |
|---|---|---|---|
| **Cơ sở dữ liệu** | SQLite cục bộ (`sqflite` file nhúng) | **PocketBase Backend** (Máy chủ REST API & SQLite nhúng phía server) | Thực hiện theo chỉ đạo của Giảng viên hướng dẫn |
| **Xác thực (Auth)** | Không có xác thực (dùng đơn lẻ trên máy) | **PocketBase User Authentication** (Đăng ký, Đăng nhập, Token) | Đảm bảo tính bảo mật và phân quyền dữ liệu riêng biệt cho từng người dùng |
| **Giao diện quản trị** | Không có (chỉ xem qua code) | **PocketBase Web Admin Dashboard** (`http://localhost:8090/_/`) | Trực quan hóa dữ liệu realtime khi báo cáo trước Hội đồng |
| **Quản lý phiên** | Lưu key-value trong SQLite `app_state` | Lưu JWT Token qua `AsyncAuthStore` (`shared_preferences`) | Duy trì trạng thái đăng nhập tự động |
| **Điều hướng** | Vào thẳng Home | Có **Auth Guard**: Chưa đăng nhập tự động chuyển về `/login` | Chuẩn hóa quy trình ứng dụng Client – Server |
| **Thông báo cục bộ** | Giữ nguyên (`flutter_local_notifications`) | **Giữ nguyên 100%** | Đảm bảo app vẫn nổ thông báo nhắc giờ đúng hạn kể cả khi mất mạng |

### A.2 Thay đổi v2.0 → v2.1 (CSDL tiếng Việt không dấu & Hiệu ứng chuyển trang)

| Hạng mục | Phiên bản v2.0 | Phiên bản v2.1 (Hiện tại) | Lý do điều chỉnh |
|---|---|---|---|
| **Tên Collections** | `users`, `medicines`, `medication_schedules`, `medication_logs`, `appointments`, `user_settings` | Giữ `users` mặc định; đổi 5 bảng nghiệp vụ sang `thuoc`, `lich_uong_thuoc`, `nhat_ky_uong_thuoc`, `lich_hen_tai_kham`, `cai_dat_nguoi_dung` | Trực quan, dễ đọc hiểu khi lập trình và kiểm chứng trên PocketBase Admin nhưng vẫn giữ chuẩn Auth mặc định của PocketBase |
| **Tên Fields & Giá trị Select** | Tiếng Anh (`stock_quantity_scaled`, `pending`/`taken`/`missed`/`skipped`, `countable`/`liquid`...) | Tiếng Việt không dấu `snake_case` (`so_luong_ton`, `cho_uong`/`da_uong`/`bo_lo`/`bo_qua`, `vien_dem`/`dang_long`...) | Đồng bộ hóa toàn bộ lược đồ CSDL, ERD, API Rules, Index và kịch bản kiểm thử |
| **Hiệu ứng chuyển trang** | Chưa quy định cụ thể | Bổ sung mục **5.3** chuẩn hóa 4 kiểu `CustomTransitionPage` (`Tab Fade`, `Detail Slide-Left`, `Modal Slide-Up`, `Auth Fade`), `Hero` và hỗ trợ `disableAnimations` | Nâng cao chất lượng trải nghiệm UI/UX đồng nhất toàn ứng dụng |
