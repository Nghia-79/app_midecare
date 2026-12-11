// Chức năng: Điểm khởi chạy ứng dụng MediCare, khởi tạo PocketBase + Thông báo Android, nối 5 Provider với AppSyncService và theo dõi vòng đời app

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_theme.dart';
import 'core/network/pocketbase_service.dart';
import 'core/notifications/local_notification_service.dart';
import 'core/router/app_router.dart';
import 'core/sync/app_sync_service.dart';
import 'providers/appointment_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/log_provider.dart';
import 'providers/medicine_provider.dart';
import 'providers/settings_provider.dart';

Future<void> main() async {
  // Bắt buộc gọi trước khi dùng các hàm bất đồng bộ (SharedPreferences, Timezone, Notifications)
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Khởi tạo PocketBase (đọc URL + JWT token lưu trong máy) và Local Notification + Múi giờ
  await PocketBaseService.instance.init();
  await LocalNotificationService.instance.init();

  // 2. Tạo AppSyncService và toàn bộ 5 Provider của ứng dụng
  final syncService = AppSyncService();
  final authProvider = AuthProvider();
  final medicineProvider = MedicineProvider();
  final logProvider = LogProvider();
  final appointmentProvider = AppointmentProvider();
  final settingsProvider = SettingsProvider();

  // 3. Nối các callback giữa các Provider với AppSyncService để dữ liệu & báo thức luôn khớp 100%
  // Thêm/sửa/ngưng thuốc -> đồng bộ lại nhật ký + báo thức, rồi tải lại lịch uống hôm nay
  medicineProvider.onDataChanged = (reason) async {
    await syncService.sync(reason);
    await logProvider.loadTodayLogs();
    await logProvider.loadLogsForDate(logProvider.selectedDate);
  };

  // Xác nhận uống thuốc / hoàn tác -> tải lại danh sách thuốc để badge tồn kho cập nhật ngay
  logProvider.onStockChanged = () async {
    await medicineProvider.loadMedicines();
  };

  // Thêm/sửa/xóa lịch tái khám -> đồng bộ lại chuông nhắc tái khám
  appointmentProvider.onAppointmentsChanged = () async {
    await syncService.reconcileNotificationsOnly();
  };

  // Đổi cài đặt bật/tắt âm thanh hoặc rung -> cập nhật lại kênh thông báo trên Android
  settingsProvider.onNotificationPrefsChanged = () async {
    await syncService.reconcileNotificationsOnly();
  };

  // 4. Khôi phục phiên đăng nhập cũ (nếu có) trước khi dựng GoRouter
  await authProvider.init();
  final router = AppRouter.createRouter(authProvider);

  // Khi người dùng bấm vào thông báo nhắc uống thuốc -> mở thẳng màn hình /schedule
  LocalNotificationService.instance.onNotificationTapRoute = (route) {
    if (authProvider.isAuthenticated) {
      router.go(route);
    }
  };

  runApp(
    MediCareApp(
      syncService: syncService,
      authProvider: authProvider,
      medicineProvider: medicineProvider,
      logProvider: logProvider,
      appointmentProvider: appointmentProvider,
      settingsProvider: settingsProvider,
      router: router,
    ),
  );
}

class MediCareApp extends StatefulWidget {
  final AppSyncService syncService;
  final AuthProvider authProvider;
  final MedicineProvider medicineProvider;
  final LogProvider logProvider;
  final AppointmentProvider appointmentProvider;
  final SettingsProvider settingsProvider;
  final GoRouter router;

  const MediCareApp({
    super.key,
    required this.syncService,
    required this.authProvider,
    required this.medicineProvider,
    required this.logProvider,
    required this.appointmentProvider,
    required this.settingsProvider,
    required this.router,
  });

  @override
  State<MediCareApp> createState() => _MediCareAppState();
}

// WidgetsBindingObserver giúp lắng nghe lúc app từ nền quay lại màn hình chính (resumed)
class _MediCareAppState extends State<MediCareApp> with WidgetsBindingObserver {
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.authProvider.addListener(_onAuthStateChanged);

    // Nếu lúc mở app đã có sẵn phiên đăng nhập -> tải dữ liệu & đồng bộ ngay sau frame đầu tiên
    if (widget.authProvider.isAuthenticated) {
      _wasAuthenticated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _bootstrapUserSession('startup');
      });
    }
  }

  // Lắng nghe mỗi khi người dùng vừa đăng nhập xong hoặc vừa bấm đăng xuất
  void _onAuthStateChanged() {
    final nowAuth = widget.authProvider.isAuthenticated;
    if (nowAuth && !_wasAuthenticated) {
      _wasAuthenticated = true;
      _bootstrapUserSession('login');
    } else if (!nowAuth && _wasAuthenticated) {
      _wasAuthenticated = false;
      _clearUserSession();
    }
  }

  // Khi có phiên đăng nhập hợp lệ: xin quyền thông báo, chạy sync 4 bước, tải dữ liệu 4 Provider & bật Timer 60s
  Future<void> _bootstrapUserSession(String reason) async {
    await LocalNotificationService.instance.requestPermissions();

    try {
      await widget.syncService.sync(reason);
    } catch (_) {
      // Nếu tạm mất mạng vẫn tiếp tục cho mở giao diện bình thường
    }

    await Future.wait([
      widget.medicineProvider.loadMedicines(),
      widget.logProvider.loadTodayLogs(),
      widget.appointmentProvider.loadAppointments(),
      widget.settingsProvider.loadSettings(),
    ]);

    widget.logProvider.startMissedScanTimer();

    // Nếu app vừa được mở từ trạng thái tắt bằng cách bấm thông báo -> nhảy thẳng tới route đó
    final launchRoute =
        LocalNotificationService.instance.consumePendingLaunchRoute();
    if (launchRoute != null && launchRoute.isNotEmpty) {
      widget.router.go(launchRoute);
    }
  }

  // Khi đăng xuất: hủy toàn bộ báo thức và xóa sạch dữ liệu trong RAM để không lẫn giữa 2 tài khoản
  Future<void> _clearUserSession() async {
    widget.medicineProvider.clear();
    widget.logProvider.clear();
    widget.appointmentProvider.clear();
    widget.settingsProvider.clear();
    await LocalNotificationService.instance.cancelAll();
  }

  // Khi app từ nền chuyển sang foreground (resumed): chạy lại sync() để cập nhật ngày mới / cữ bỏ lỡ
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.authProvider.isAuthenticated) {
      widget.syncService.sync('resumed').then((_) async {
        await widget.logProvider.loadTodayLogs();
        await widget.medicineProvider.loadMedicines();
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.authProvider.removeListener(_onAuthStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppSyncService>.value(value: widget.syncService),
        ChangeNotifierProvider<AuthProvider>.value(value: widget.authProvider),
        ChangeNotifierProvider<MedicineProvider>.value(
          value: widget.medicineProvider,
        ),
        ChangeNotifierProvider<LogProvider>.value(value: widget.logProvider),
        ChangeNotifierProvider<AppointmentProvider>.value(
          value: widget.appointmentProvider,
        ),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: widget.settingsProvider,
        ),
      ],
      child: MaterialApp.router(
        title: 'MediCare',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: widget.router,
      ),
    );
  }
}
