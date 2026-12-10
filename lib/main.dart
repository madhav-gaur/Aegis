import 'dart:async';
import 'dart:developer' as developer;

import 'package:aegis/firebase_options.dart';
import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/router/router.dart';
import 'package:aegis/services/alert_notification_service.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/utils/app_toast.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await AlertNotificationService.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ToastificationWrapper(
      config: ToastificationConfig(
        alignment: AlignmentGeometry.bottomCenter,
        maxToastLimit: 1,
      ),
      child: ProviderScope(
        child: _AlertNotificationActionHandler(
          child: MaterialApp.router(
            routerConfig: appRouter,
            title: 'Aegis',
            debugShowCheckedModeBanner: false,
            themeMode: ThemeMode.light,
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: const ColorScheme.light(
                primary: AppColors.primary,
                onPrimary: AppColors.surface,
                secondary: AppColors.secondary,
                onSecondary: AppColors.surface,
                tertiary: AppColors.tertiary,
                onTertiary: AppColors.primary,
                error: AppColors.secondary,
                onError: AppColors.surface,
                surface: AppColors.surface,
                onSurface: AppColors.primary,
              ),
              scaffoldBackgroundColor: AppColors.background,
              appBarTheme: const AppBarTheme(
                backgroundColor: AppColors.background,
                foregroundColor: AppColors.primary,
                elevation: 0,
                scrolledUnderElevation: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertNotificationActionHandler extends ConsumerStatefulWidget {
  const _AlertNotificationActionHandler({required this.child});

  final Widget child;

  @override
  ConsumerState<_AlertNotificationActionHandler> createState() =>
      _AlertNotificationActionHandlerState();
}

class _AlertNotificationActionHandlerState
    extends ConsumerState<_AlertNotificationActionHandler> {
  StreamSubscription<AlertNotificationAction>? _actionSubscription;
  bool _isHandlingEndAction = false;

  @override
  void initState() {
    super.initState();
    _actionSubscription = AlertNotificationService.actions.listen((action) {
      unawaited(_handleAction(action));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final initialAction = AlertNotificationService.takeInitialAction();
      if (initialAction != null) unawaited(_handleAction(initialAction));
    });
  }

  Future<void> _handleAction(AlertNotificationAction action) async {
    if (action.actionId != AlertNotificationService.endAlertActionId ||
        _isHandlingEndAction) {
      return;
    }

    _isHandlingEndAction = true;
    try {
      final alert = await ref.read(activeAlertProvider.future);
      if (alert == null) {
        developer.log('End-alert notification action has no active alert.');
        return;
      }
      if (action.payload != null && action.payload != alert.id) {
        developer.log('Ignoring an end-alert action for a stale alert.');
        return;
      }

      await ref.read(alertServiceProvider).endAlert(alert: alert);
      AppToast.success('Alert ended. Trusted contacts were notified.');
    } on StateError {
      AppToast.error('Could not end the alert. Please try again.');
    } catch (error, stackTrace) {
      developer.log(
        'Could not end the SOS alert from its notification action.',
        error: error,
        stackTrace: stackTrace,
      );
      AppToast.error('Could not end the SOS alert. Try again.');
    } finally {
      _isHandlingEndAction = false;
    }
  }

  @override
  void dispose() {
    _actionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
