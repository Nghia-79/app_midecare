// Chức năng: Thanh điều hướng đáy (Bottom Navigation Bar) bọc 5 tab chính kết hợp StatefulShellRoute và hiệu ứng Tab Fade

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_colors.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  void _onTapTab(int index) {
    // Chuyển tab giữ nguyên vị trí cuộn; bấm lại tab đang đứng thì về đầu nhánh
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      // Chuyển 5 tab chính mượt bằng FadeTransition 180ms (tự tắt nếu Android tắt hoạt ảnh)
      body: AnimatedSwitcher(
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: KeyedSubtree(
          key: ValueKey<int>(navigationShell.currentIndex),
          child: navigationShell,
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onTapTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.primaryDark),
              label: 'Trang chủ',
            ),
            NavigationDestination(
              icon: Icon(Icons.schedule_outlined),
              selectedIcon: Icon(Icons.schedule_rounded, color: AppColors.primaryDark),
              label: 'Lịch uống',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              selectedIcon: Icon(Icons.medication_rounded, color: AppColors.primaryDark),
              label: 'Thuốc',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history_rounded, color: AppColors.primaryDark),
              label: 'Lịch sử',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded, color: AppColors.primaryDark),
              label: 'Tái khám',
            ),
          ],
        ),
      ),
    );
  }
}
