// Chức năng: Thanh điều hướng đáy (Bottom Navigation Bar) bọc 5 tab chính kết hợp StatefulShellRoute và hiệu ứng Tab Fade

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_colors.dart';

class MainShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Khi đổi sang tab khác -> chạy hiệu ứng mờ dần nhẹ trên CÙNG 1 navigationShell (tránh Duplicate GlobalKey)
    if (oldWidget.navigationShell.currentIndex !=
        widget.navigationShell.currentIndex) {
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      if (disableAnim) {
        _fadeCtrl.value = 1.0;
      } else {
        _fadeCtrl.forward(from: 0.35);
      }
    }
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _onTapTab(int index) {
    // Chuyển tab giữ nguyên vị trí cuộn; bấm lại tab đang đứng thì về đầu nhánh
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Giữ duy nhất 1 navigationShell trong cây widget + hiệu ứng Tab Fade 180ms
      body: FadeTransition(
        opacity: _fadeAnim,
        child: widget.navigationShell,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: widget.navigationShell.currentIndex,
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
