// Chức năng: Đóng gói 4 hiệu ứng chuyển trang chuẩn hóa cho GoRouter (Tab Fade, Detail Slide-Left, Modal Slide-Up, Auth Fade)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

// 4 nhóm hiệu ứng chuyển trang theo đúng Mục 5.3 đặc tả
enum AppTransitionType {
  tabFade, // Chuyển giữa các tab chính (mờ dần 180ms)
  detailSlideLeft, // Vào trang chi tiết / cài đặt (trượt từ phải + mờ dần 280ms)
  modalSlideUp, // Mở biểu mẫu thêm / sửa (trượt nhẹ từ dưới lên + mờ dần 280ms)
  authFade, // Chuyển màn hình đăng nhập / đăng ký (mờ dần + phóng nhẹ 250ms)
}

// Tạo CustomTransitionPage đồng nhất toàn app và tự bỏ hiệu ứng khi Android bật Reduce Motion
CustomTransitionPage<T> buildAppTransitionPage<T>({
  required LocalKey key,
  required Widget child,
  required AppTransitionType type,
}) {
  final duration = switch (type) {
    AppTransitionType.tabFade => const Duration(milliseconds: 180),
    AppTransitionType.authFade => const Duration(milliseconds: 250),
    AppTransitionType.detailSlideLeft ||
    AppTransitionType.modalSlideUp =>
      const Duration(milliseconds: 280),
  };

  final reverseDuration = switch (type) {
    AppTransitionType.tabFade => const Duration(milliseconds: 150),
    AppTransitionType.authFade => const Duration(milliseconds: 200),
    AppTransitionType.detailSlideLeft ||
    AppTransitionType.modalSlideUp =>
      const Duration(milliseconds: 220),
  };

  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // Tôn trọng tùy chọn "Xóa hoạt ảnh" (Remove animations) trong Cài đặt Android
      if (MediaQuery.disableAnimationsOf(context)) return child;

      final curve = switch (type) {
        AppTransitionType.tabFade => Curves.easeOut,
        AppTransitionType.authFade => Curves.easeInOut,
        AppTransitionType.detailSlideLeft ||
        AppTransitionType.modalSlideUp =>
          Curves.easeOutCubic,
      };

      final curved = CurvedAnimation(
        parent: animation,
        curve: curve,
        reverseCurve: Curves.easeInCubic,
      );

      return switch (type) {
        AppTransitionType.tabFade => FadeTransition(
            opacity: curved,
            child: child,
          ),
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
