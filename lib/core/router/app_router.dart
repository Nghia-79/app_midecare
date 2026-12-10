// Chức năng: Cấu hình GoRouter đủ 13 tuyến đường thật, Auth Guard tự chuyển /login <-> / và gắn 4 hiệu ứng chuyển trang

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../views/appointments/add_edit_appointment_screen.dart';
import '../../views/appointments/appointments_screen.dart';
import '../../views/auth/login_screen.dart';
import '../../views/auth/register_screen.dart';
import '../../views/history/medication_history_screen.dart';
import '../../views/home/home_screen.dart';
import '../../views/medicines/add_edit_medicine_screen.dart';
import '../../views/medicines/medicine_detail_screen.dart';
import '../../views/medicines/medicine_list_screen.dart';
import '../../views/schedule/daily_schedule_screen.dart';
import '../../views/settings/settings_screen.dart';
import '../../widgets/main_shell.dart';
import 'page_transitions.dart';

// Danh sách hằng số route để điều hướng toàn app không bị gõ sai chính tả
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/';
  static const String schedule = '/schedule';
  static const String medicines = '/medicines';
  static const String medicineNew = '/medicines/new';
  static const String history = '/history';
  static const String appointments = '/appointments';
  static const String appointmentNew = '/appointments/new';
  static const String settings = '/settings';

  static String medicineDetail(String id) => '/medicines/$id';
  static String medicineEdit(String id) => '/medicines/$id/edit';
  static String appointmentEdit(String id) => '/appointments/$id/edit';
}

class AppRouter {
  AppRouter._();

  // Key gốc để các trang con (/settings, /medicines/new, /medicines/:id...) đè lên trên thanh điều hướng dưới
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();

  static GoRouter createRouter(AuthProvider authProvider) {
    return GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: AppRoutes.home,
      // Tự động chạy lại redirect mỗi khi AuthProvider gọi notifyListeners() (login / logout)
      refreshListenable: authProvider,

      // Auth Guard (Mục 5.2 đặc tả): chưa đăng nhập tự đẩy về /login; đăng nhập rồi tự vào /
      redirect: (BuildContext context, GoRouterState state) {
        final isLoggedIn = authProvider.isAuthenticated;
        final location = state.matchedLocation;
        final isAuthRoute =
            location == AppRoutes.login || location == AppRoutes.register;

        if (!isLoggedIn && !isAuthRoute) return AppRoutes.login;
        if (isLoggedIn && isAuthRoute) return AppRoutes.home;
        return null;
      },

      routes: [
        // --- Nhóm 1: Màn hình xác thực (Auth Fade) ---
        GoRoute(
          path: AppRoutes.login,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.authFade,
            child: const LoginScreen(),
          ),
        ),
        GoRoute(
          path: AppRoutes.register,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.authFade,
            child: const RegisterScreen(),
          ),
        ),

        // --- Nhóm 2: 5 Tab chính nằm trong MainShell (Tab Fade) ---
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return MainShell(navigationShell: navigationShell);
          },
          branches: [
            // Tab 0: Trang chủ (/)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  pageBuilder: (context, state) => buildAppTransitionPage(
                    key: state.pageKey,
                    type: AppTransitionType.tabFade,
                    child: const HomeScreen(),
                  ),
                ),
              ],
            ),
            // Tab 1: Lịch uống hôm nay (/schedule)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.schedule,
                  pageBuilder: (context, state) => buildAppTransitionPage(
                    key: state.pageKey,
                    type: AppTransitionType.tabFade,
                    child: const DailyScheduleScreen(),
                  ),
                ),
              ],
            ),
            // Tab 2: Danh mục thuốc (/medicines)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.medicines,
                  pageBuilder: (context, state) => buildAppTransitionPage(
                    key: state.pageKey,
                    type: AppTransitionType.tabFade,
                    child: const MedicineListScreen(),
                  ),
                ),
              ],
            ),
            // Tab 3: Lịch sử tuân thủ (/history)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.history,
                  pageBuilder: (context, state) => buildAppTransitionPage(
                    key: state.pageKey,
                    type: AppTransitionType.tabFade,
                    child: const MedicationHistoryScreen(),
                  ),
                ),
              ],
            ),
            // Tab 4: Lịch hẹn tái khám (/appointments)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.appointments,
                  pageBuilder: (context, state) => buildAppTransitionPage(
                    key: state.pageKey,
                    type: AppTransitionType.tabFade,
                    child: const AppointmentsScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),

        // --- Nhóm 3: Biểu mẫu Thêm / Sửa (Modal Slide-Up) ---
        GoRoute(
          path: AppRoutes.medicineNew,
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.modalSlideUp,
            child: const AddEditMedicineScreen(),
          ),
        ),
        GoRoute(
          path: '/medicines/:id/edit',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.modalSlideUp,
            child: AddEditMedicineScreen(
              medicineId: state.pathParameters['id'],
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.appointmentNew,
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.modalSlideUp,
            child: const AddEditAppointmentScreen(),
          ),
        ),
        GoRoute(
          path: '/appointments/:id/edit',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.modalSlideUp,
            child: AddEditAppointmentScreen(
              appointmentId: state.pathParameters['id'],
            ),
          ),
        ),

        // --- Nhóm 4: Trang chi tiết & Cài đặt (Detail Slide-Left) ---
        GoRoute(
          path: '/medicines/:id',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.detailSlideLeft,
            child: MedicineDetailScreen(
              medicineId: state.pathParameters['id']!,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.settings,
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => buildAppTransitionPage(
            key: state.pageKey,
            type: AppTransitionType.detailSlideLeft,
            child: const SettingsScreen(),
          ),
        ),
      ],
    );
  }
}
