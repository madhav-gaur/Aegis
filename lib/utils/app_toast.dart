import 'package:aegis/themes/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

abstract final class AppToast {
  static const _duration = Duration(seconds: 3);
  static const _warningColor = Color(0xFFFDB022);
  static const _infoColor = Color(0xFF84CAFF);

  static ToastificationItem success(String message, {BuildContext? context}) =>
      _show(
        message,
        type: ToastificationType.success,
        foregroundColor: AppColors.tertiary,
        context: context,
      );

  static ToastificationItem error(String message, {BuildContext? context}) =>
      _show(
        message,
        type: ToastificationType.error,
        foregroundColor: AppColors.secondary,
        context: context,
      );

  static ToastificationItem warning(String message, {BuildContext? context}) =>
      _show(
        message,
        type: ToastificationType.warning,
        foregroundColor: _warningColor,
        context: context,
      );

  static ToastificationItem info(String message, {BuildContext? context}) =>
      _show(
        message,
        type: ToastificationType.info,
        foregroundColor: _infoColor,
        context: context,
      );

  static ToastificationItem _show(
    String message, {
    required ToastificationType type,
    required Color foregroundColor,
    BuildContext? context,
  }) {
    return toastification.show(
      context: context,
      title: Text(message),
      type: type,
      backgroundColor: AppColors.primary,
      borderSide: BorderSide.none,
      foregroundColor: foregroundColor,
      autoCloseDuration: _duration,
      showProgressBar: true,
    );
  }
}
