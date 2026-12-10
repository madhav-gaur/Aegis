import 'dart:async';
import 'dart:developer' as developer;

import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/screens/active_alert.dart';
import 'package:aegis/screens/alert.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/utils/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key, this.onManageContacts});

  final VoidCallback? onManageContacts;

  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  static const _holdDuration = Duration(seconds: 3);

  Timer? _holdTimer;
  DateTime? _holdStartedAt;
  double _holdProgress = 0;
  bool _holdReady = false;
  bool _alertActive = false;
  bool _isSendingAlert = false;
  late TextEditingController _description;
  Position? latLng;

  @override
  void initState() {
    _description = TextEditingController();
    super.initState();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _description.dispose();
    super.dispose();
  }

  void _startHold() {
    if (_holdStartedAt != null) return;

    HapticFeedback.mediumImpact();

    _holdStartedAt = DateTime.now();
    _holdTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      final startedAt = _holdStartedAt;
      if (startedAt == null || !mounted) return;
      final elapsed = DateTime.now().difference(startedAt);
      final progress = (elapsed.inMilliseconds / _holdDuration.inMilliseconds)
          .clamp(0.0, 1.0)
          .toDouble();
      final becameReady = progress >= 1 && !_holdReady;

      setState(() {
        _holdProgress = progress;
        _holdReady = progress >= 1;
      });

      if (becameReady) HapticFeedback.lightImpact();
    });
  }

  void _finishHold() {
    final wasHolding = _holdStartedAt != null;
    final wasReady = _holdReady;

    _resetHold();

    if (wasReady) {
      HapticFeedback.heavyImpact();
      setState(() {
        latLng = null;
        _alertActive = true;
      });
    } else if (wasHolding) {
      AppToast.warning('Keep holding SOS for 3 seconds.', context: context);
    }
  }

  void _cancelHold() => _resetHold();

  void _cancelAlert() {
    setState(() {
      _alertActive = false;
      latLng = null;
    });
    AppToast.info('SOS alert cancelled.', context: context);
  }

  void _onLocationChanged(Position? position) {
    setState(() => latLng = position);
  }

  Future<void> _sendAlert() async {
    if (_isSendingAlert) return;
    setState(() => _isSendingAlert = true);

    try {
      final submittedCount = await ref
          .read(alertServiceProvider)
          .sendAlert(description: _description.text, latLng: latLng);

      if (!mounted) return;
      setState(() {
        _alertActive = false;
        latLng = null;
        _description.clear();
      });
      AppToast.success(
        'SOS SMS submitted to $submittedCount contacts via your SIM.',
        context: context,
      );
    } on StateError {
      if (!mounted) return;
      AppToast.error(
        'Could not send the SOS alert. Please check your setup and try again.',
        context: context,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Could not send SMS.',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      AppToast.error('Could not prepare the SOS message.', context: context);
    } finally {
      if (mounted) setState(() => _isSendingAlert = false);
    }
  }

  void _resetHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdStartedAt = null;
    if (!mounted) return;
    setState(() {
      _holdProgress = 0;
      _holdReady = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final liveAlert = ref.watch(activeAlertProvider).asData?.value;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'AEGIS',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                greeting,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
            child: liveAlert != null
                ? ActiveAlertContainer(alert: liveAlert)
                : _alertActive
                ? Alert(
                    onCancel: _cancelAlert,
                    onSendNow: _sendAlert,
                    onLocationChanged: _onLocationChanged,
                    isSending: _isSendingAlert,
                    description: _description,
                    latLng: latLng,
                  )
                : Container(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Chip(
                              backgroundColor: _holdReady
                                  ? AppColors.tertiaryaccent
                                  : AppColors.darkMuted,
                              side: BorderSide.none,

                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadiusGeometry.circular(
                                  100,
                                ),
                              ),
                              padding: EdgeInsets.zero,
                              label: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 3,
                                    backgroundColor: _holdReady
                                        ? AppColors.tertiary
                                        : AppColors.secondary,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    !_holdReady
                                        ? 'PRESS & HOLD'
                                        : 'Release to continue',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.surface,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            Text(
                              '${(_holdProgress * 100).toInt()}%',
                              style: TextStyle(
                                color: AppColors.surface.withAlpha(150),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 24),
                        Listener(
                          onPointerDown: (_) => _startHold(),
                          onPointerUp: (_) => _finishHold(),
                          onPointerCancel: (_) => _cancelHold(),
                          child: Semantics(
                            button: true,
                            label: 'SOS',
                            hint: 'Press and hold for 3 seconds.',
                            child: AnimatedScale(
                              scale: _holdProgress > 0 ? 0.95 : 1,
                              duration: Duration(milliseconds: 120),
                              child: SizedBox(
                                width: 196,
                                height: 196,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    SizedBox.expand(
                                      child: CircularProgressIndicator(
                                        value: _holdProgress,
                                        strokeWidth: 8,
                                        backgroundColor: AppColors.darkMuted,
                                        valueColor: AlwaysStoppedAnimation(
                                          _holdReady
                                              ? AppColors.tertiary
                                              : AppColors.secondary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 146,
                                      height: 146,
                                      decoration: BoxDecoration(
                                        color: _holdReady
                                            ? AppColors.tertiaryaccent
                                            : AppColors.muted.withAlpha(70),
                                        shape: BoxShape.circle,
                                        border: Border.fromBorderSide(
                                          BorderSide(
                                            color: AppColors.muted,
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            _holdReady
                                                ? Icons.check_rounded
                                                : Icons.warning_amber_rounded,
                                            color: _holdReady
                                                ? AppColors.tertiary
                                                : AppColors.secondary,
                                            size: 43,
                                          ),
                                          Text(
                                            "SOS",
                                            style: TextStyle(
                                              color: AppColors.surface,
                                              fontSize: 36,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 50),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _holdProgress,
                            minHeight: 5,
                            backgroundColor: AppColors.muted,
                            valueColor: AlwaysStoppedAnimation(
                              _holdReady
                                  ? AppColors.tertiary
                                  : AppColors.secondary,
                            ),
                          ),
                        ),
                        SizedBox(height: 9),
                        Text(
                          _holdProgress == 0
                              ? 'Hold for 3 seconds to activate'
                              : _holdReady
                              ? 'Release to continue'
                              : 'Keep holding…',
                          style: TextStyle(
                            color: AppColors.surface,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.people_outline,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trusted contacts',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Add people who can support you.',
                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: widget.onManageContacts,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Row(
                    children: [
                      Text(
                        'Manage',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
