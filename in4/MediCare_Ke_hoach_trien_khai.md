# KẾ HOẠCH TRIỂN KHAI DỰ ÁN MEDICARE (FLUTTER + POCKETBASE)

- **Học phần:** Niên luận Công nghệ thông tin
- **Sinh viên thực hiện:** Huỳnh Chí Nghĩa – B2306561
- **Tài liệu tham chiếu:** `MediCare_Dac_ta_ky_thuat_FINAL_v1.5.md` (v2.1) & `pb_schema_medicare_v2.1.json`
- **Phương pháp thực hiện:** Đi gọn theo **từng cụm chức năng (5 Cụm Backend → 4 Cụm Giao diện UI)**, mỗi cụm gồm 2–4 file liên kết chặt chẽ, comment tiếng Việt ngắn gọn, tự nhiên và dễ đọc.

---

## 1. Nền tảng đã hoàn thành

- [x] Chốt đặc tả v2.1 (CSDL tiếng Việt không dấu, 4 hiệu ứng chuyển trang, Niên luận CNTT – 1 sinh viên).
- [x] Khởi tạo PocketBase v0.22.21 với `users` mặc định + 5 bảng tiếng Việt không dấu (`thuoc`, `lich_uong_thuoc`, `nhat_ky_uong_thuoc`, `lich_hen_tai_kham`, `cai_dat_nguoi_dung`), API Rules và 3 Unique Index.
- [x] Dựng cây thư mục `lib/`, cấu hình `pubspec.yaml`, xóa các nền tảng không dùng (chỉ giữ `android/`).
- [x] Cấu hình Android (`AndroidManifest.xml` + `build.gradle.kts`: quyền thông báo/báo thức, `usesCleartextTraffic`, `coreLibraryDesugaring`).
- [x] **Tầng Core & Models:**
  - `lib/core/constants/`: `app_constants.dart`, `pb_schema.dart`, `app_colors.dart`, `app_theme.dart`
  - `lib/core/utils/`: `quantity_formatter.dart`, `date_time_utils.dart`, `app_exceptions.dart`
  - `lib/models/`: `user_model.dart`, `medicine_model.dart`, `medication_schedule_model.dart`, `medication_log_model.dart`, `appointment_model.dart`, `user_settings_model.dart`
  - `test/quantity_formatter_test.dart` (Unit test pass 100%)

---

## 2. Chi tiết 9 Cụm Chức Năng

```mermaid
flowchart TD
    B1["Cụm 1 (BE): Xác thực & PocketBase"] --> B2["Cụm 2 (BE): Thuốc & Khung giờ uống"]
    B2 --> B3["Cụm 3 (BE): Nhật ký & Tỷ lệ tuân thủ"]
    B3 --> B4["Cụm 4 (BE): Tái khám & Cài đặt"]
    B4 --> B5["Cụm 5 (BE): Báo thức Android & Sync"]
    B5 --> U1["Cụm UI 1: Router, 4 Hiệu ứng & Auth"]
    U1 --> U2["Cụm UI 2: Quản lý Thuốc"]
    U2 --> U3["Cụm UI 3: Trang chủ, Lịch uống & Lịch sử"]
    U3 --> U4["Cụm UI 4: Tái khám, Cài đặt & Test Checklist"]
```

### Phần A — 5 Cụm Backend / Logic

#### Cụm 1: Xác thực & Kết nối PocketBase *(Đã xong)*
- [x] `lib/core/network/pocketbase_service.dart` — Singleton kết nối PocketBase, lưu JWT qua `AsyncAuthStore` (`SharedPreferences`), đổi nhanh URL server.
- [x] `lib/repositories/auth_repository.dart` — Đăng nhập, đăng ký, đăng nhập tài khoản mẫu 1 chạm, khôi phục phiên, đăng xuất, tự tạo `cai_dat_nguoi_dung`.
- [x] `lib/providers/auth_provider.dart` — Giữ `currentUser`, `isLoading`, `errorMessage`, báo UI & `GoRouter` cập nhật.

#### Cụm 2: Quản lý Thuốc & Khung giờ uống *(Đang hoàn thiện)*
- [x] `lib/repositories/medicine_repository.dart` — CRUD bảng `thuoc`, khóa tồn kho khi sửa (`includeStock: false`), nạp kho (`restock`), cộng/trừ kho, ngưng/kích hoạt lại, chỉ xóa vĩnh viễn khi chưa có nhật ký.
- [ ] `lib/repositories/schedule_repository.dart` — CRUD bảng `lich_uong_thuoc`, kiểm tra giờ `HH:mm`, xóa mềm ghi `thoi_diem_xoa` để bảo toàn lịch sử, bật/tắt hàng loạt theo thuốc.
- [ ] `lib/providers/medicine_provider.dart` — Giữ danh sách thuốc đang dùng / đã ngưng, thuốc sắp hết / hết hàng, đồng bộ thuốc kèm nhiều khung giờ uống.

#### Cụm 3: Nhật ký uống thuốc & Tỷ lệ tuân thủ
- [ ] `lib/repositories/log_repository.dart` — Lấy lịch theo ngày/lịch sử, sinh log chống trùng (`ux_nhat_ky_lich_ngay`), quét quá hạn 120 phút → `bo_lo`, xác nhận `da_uong` (idempotent, kiểm tra snapshot, chặn thiếu kho `InsufficientStockException`, rollback nếu đứt mạng), `bo_qua`, hoàn tác trả kho.
- [ ] `lib/providers/log_provider.dart` — Chia 4 buổi (Sáng/Trưa/Chiều/Tối), tìm cữ kế tiếp hôm nay, công thức Tỷ lệ tuân thủ (`da_uong / (da_uong + bo_lo)`, mẫu số = 0 hiện `" — "`), chặn bấm đúp, Timer 60 giây quét `bo_lo`.

#### Cụm 4: Lịch hẹn tái khám & Cài đặt người dùng
- [ ] `lib/repositories/appointment_repository.dart` — CRUD bảng `lich_hen_tai_kham`, đánh dấu đã hoàn thành buổi khám.
- [ ] `lib/providers/appointment_provider.dart` — Danh sách lịch hẹn sắp tới / đã xong, kích hoạt đồng bộ nhắc nhở tái khám.
- [ ] `lib/repositories/settings_repository.dart` — Đọc và cập nhật `cai_dat_nguoi_dung` (`bat_am_thanh`, `bat_rung`, `ngay_dong_bo_cuoi`, `mui_gio`).
- [ ] `lib/providers/settings_provider.dart` — Giữ trạng thái cài đặt chuông/rung của user hiện tại.

#### Cụm 5: Thông báo cục bộ Android & Đồng bộ tự động
- [ ] `lib/core/notifications/notification_id_allocator.dart` — Phân bổ 4 dải ID 32-bit không trùng nhau (lặp hàng ngày `1..999.999`, cửa sổ 14 ngày `1M..99M`, tái khám `100M..199M`, test 5 giây `2.000.000.000`).
- [ ] `lib/core/notifications/local_notification_service.dart` — Khởi tạo `timezone` + `flutter_timezone`, xin quyền `POST_NOTIFICATIONS` & `SCHEDULE_EXACT_ALARM` (fallback `inexactAllowWhileIdle`), cơ chế `reconcile()`, nút **Test chuông 5 giây**, nhấn thông báo mở `/schedule`.
- [ ] `lib/core/sync/app_sync_service.dart` — Điểm vào `sync(reason)`: sinh bù nhật ký tối đa 60 ngày → quét chuyển `bo_lo` → lưu `ngay_dong_bo_cuoi` → gọi `reconcile()` báo thức.

---

### Phần B — 4 Cụm Giao Diện (UI) & Điều Hướng

#### Cụm UI 1: Router, 4 Hiệu ứng chuyển trang & Màn hình Đăng nhập/Đăng ký
- [ ] `lib/core/router/page_transitions.dart` — 4 hiệu ứng `CustomTransitionPage` (`tabFade`, `detailSlideLeft`, `modalSlideUp`, `authFade`) + hỗ trợ `MediaQuery.disableAnimationsOf(context)`.
- [ ] `lib/core/router/app_router.dart` — Đủ 13 tuyến đường + Auth Guard (`redirect` chặn chưa đăng nhập về `/login`).
- [ ] `lib/widgets/main_shell.dart` — Thanh điều hướng đáy 5 tab (`StatefulShellRoute.indexedStack`).
- [ ] `lib/views/auth/login_screen.dart` & `register_screen.dart` — Form đăng nhập, đăng ký, nút đăng nhập tài khoản mẫu 1 chạm, hộp thoại đổi nhanh URL PocketBase.
- [ ] `lib/main.dart` — Khởi tạo toàn bộ service, gắn `MultiProvider` + vòng đời `AppLifecycleState.resumed` gọi `AppSyncService.sync()`.

#### Cụm UI 2: Giao diện Quản lý Thuốc
- [ ] `lib/views/medicines/medicine_list_screen.dart` — Tab Đang dùng / Đã ngưng, badge cam "Sắp hết" / đỏ "Hết thuốc", `Hero` icon thuốc.
- [ ] `lib/views/medicines/add_edit_medicine_screen.dart` — Form thêm/sửa thuốc kèm nhiều khung giờ uống, chọn màu/icon, **khóa chỉ đọc trường tồn kho khi sửa**.
- [ ] `lib/views/medicines/medicine_detail_screen.dart` — Chi tiết thuốc, danh sách khung giờ, nút Nạp kho, Sửa, Ngưng / Kích hoạt lại, Xóa vĩnh viễn.
- [ ] `lib/widgets/` — Các widget dùng chung (badge trạng thái, thẻ thuốc, hộp thoại xác nhận / nạp kho).

#### Cụm UI 3: Giao diện Trang chủ, Lịch uống hôm nay & Lịch sử
- [ ] `lib/views/home/home_screen.dart` — Thẻ tỷ lệ tuân thủ hôm nay, cữ uống kế tiếp (xác nhận nhanh), cảnh báo sắp hết/hết thuốc, lịch tái khám sắp tới.
- [ ] `lib/views/schedule/daily_schedule_screen.dart` — Lịch uống theo ngày chia 4 buổi (Sáng/Trưa/Chiều/Tối), vuốt nhanh `flutter_slidable`, dialog xác nhận uống muộn, dialog báo thiếu kho kèm nút nhảy sang nạp kho, nút hoàn tác.
- [ ] `lib/views/history/medication_history_screen.dart` — Lịch sử tuân thủ, lọc theo khoảng ngày và trạng thái (`da_uong`, `bo_lo`, `bo_qua`).

#### Cụm UI 4: Giao diện Lịch hẹn tái khám & Cài đặt
- [ ] `lib/views/appointments/appointments_screen.dart` & `add_edit_appointment_screen.dart` — Danh sách và form thêm/sửa lịch hẹn tái khám.
- [ ] `lib/views/settings/settings_screen.dart` — Bật/tắt âm thanh & rung, nút **Test chuông 5 giây**, đổi URL server PocketBase, nút Đăng xuất.

---

## 3. Lịch Trình Commit Nhỏ (Thứ 3, 08/12 → Thứ 6, 11/12)

Quy ước commit: **tiếng Việt không dấu, không viết hoa**, mỗi ngày 2–3 commit nhỏ rõ ràng:

| Ngày | STT | Phạm vi | Nội dung Commit Message |
|---|---|---|---|
| **Thứ 3 (08/12)** | 1 | Cụm 2 (Repositories) | `them repository quan ly thuoc va khung gio uong` |
| **Thứ 3 (08/12)** | 2 | Cụm 2 (Provider) | `them medicine provider quan ly thuoc va khung gio` |
| **Thứ 3 (08/12)** | 3 | Cụm 3 (Nhật ký) | `them backend nhat ky uong thuoc, tru kho va ty le tuan thu` |
| **Thứ 4 (09/12)** | 4 | Cụm 4 (Tái khám & Cài đặt) | `them backend lich hen tai kham va cai dat nguoi dung` |
| **Thứ 4 (09/12)** | 5 | Cụm 5 (Notification) | `them dich vu thong bao cuc bo android va bo cap phat id` |
| **Thứ 4 (09/12)** | 6 | Cụm 5 (AppSyncService) | `them app sync service sinh bu nhat ky va dong bo bao thuc` |
| **Thứ 5 (10/12)** | 7 | Cụm UI 1 (Router & Auth) | `them go router, hieu ung chuyen trang va man hinh dang nhap dang ky` |
| **Thứ 5 (10/12)** | 8 | Cụm UI 2 (Thuốc) | `them giao dien danh sach thuoc, them sua va chi tiet nap kho` |
| **Thứ 6 (11/12)** | 9 | Cụm UI 3 (Home, Lịch, Lịch sử) | `them giao dien trang chu, lich uong hom nay va lich su tuan thu` |
| **Thứ 6 (11/12)** | 10 | Cụm UI 4 (Tái khám & Cài đặt) | `them giao dien lich hen tai kham va cai dat test chuong` |
| **Thứ 6 (11/12)** | 11 | Nghiệm thu & Hoàn thiện | `kiem thu checklist nghiem thu va tinh chinh hoan thien giao dien` |

---

## 4. Nghiệm Thu Cuối Dự Án (Đối chiếu Checklist Mục 7)

- [ ] `dart analyze` báo 0 lỗi; `flutter test` pass toàn bộ unit test (`formatScaledQuantity` & công thức tỷ lệ tuân thủ).
- [ ] **7.1 Xác thực:** Đăng ký, đăng nhập, đăng nhập tài khoản mẫu, tắt app mở lại giữ phiên, đăng xuất, kiểm chứng 2 tài khoản cô lập dữ liệu.
- [ ] **7.2 Thuốc & Kho:** Trừ kho đúng, chặn số âm/liều 0, nhãn cam "Sắp hết" / đỏ "Hết thuốc", nạp kho mất cảnh báo, khóa tồn kho khi sửa.
- [ ] **7.3 Nhật ký & Đồng bộ:** Mở app nhiều lần không trùng cữ, bấm 2 lần chỉ trừ kho 1 lần, thiếu kho không âm + có nút nạp kho, uống muộn, hoàn tác trả kho, chưa có cữ đến hạn hiện `" — "`.
- [ ] **7.4 Thông báo Android:** Test chuông 5 giây nổ đúng chuông/rung, đúng tên thuốc & liều, bấm thông báo mở `/schedule`, ngưng thuốc tự hủy báo thức tương lai.
- [ ] **7.5 Hiệu ứng chuyển trang:** Kiểm chứng đủ 4 hiệu ứng (`Tab Fade`, `Detail Slide-Left`, `Modal Slide-Up`, `Auth Fade`) và chế độ tắt hoạt ảnh trên Android.
