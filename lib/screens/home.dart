import 'dart:async';
import 'dart:developer' as developer;

import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/screens/alert.dart';
import 'package:aegis/themes/app_colors.dart';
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
      HapticFeedback.vibrate();
      setState(() {
        latLng = null;
        _alertActive = true;
      });
    } else if (wasHolding) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keep holding SOS for 3 seconds.')),
      );
    }
  }

  void _cancelHold() => _resetHold();

  void _cancelAlert() {
    setState(() {
      _alertActive = false;
      latLng = null;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('SOS alert cancelled.')));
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
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'SOS SMS submitted to $submittedCount contacts via your SIM.',
          ),
        ),
      );
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error, stackTrace) {
      developer.log(
        'Could not send SMS.',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not prepare the SOS message.')),
      );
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
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';

    Widget circularIcon({
      required double size,
      required double iconSize,
      required Color background,
      required Color foreground,
      required IconData icon,
    }) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, color: foreground, size: iconSize),
      );
    }

    Widget cardSurface({required Widget child}) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
    }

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
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(18),
            ),
            child: _alertActive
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
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 19),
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
                              duration: const Duration(milliseconds: 120),
                              child: SizedBox(
                                width: 166,
                                height: 166,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    SizedBox.expand(
                                      child: CircularProgressIndicator(
                                        value: _holdProgress,
                                        strokeWidth: 5,
                                        backgroundColor: AppColors.darkMuted,
                                        valueColor: AlwaysStoppedAnimation(
                                          _holdReady
                                              ? AppColors.tertiary
                                              : AppColors.secondary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 96,
                                      height: 96,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.fromBorderSide(
                                          BorderSide(
                                            color: AppColors.muted,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      child: Icon(
                                        _holdReady
                                            ? Icons.check_rounded
                                            : Icons.warning_amber_rounded,
                                        color: AppColors.surface,
                                        size: 43,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'SOS',
                          style: TextStyle(
                            color: AppColors.surface,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _holdReady ? 'RELEASE TO CONTINUE' : 'PRESS & HOLD',
                          style: const TextStyle(
                            color: AppColors.surface,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 24),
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
                        const SizedBox(height: 9),
                        Text(
                          _holdProgress == 0
                              ? 'Hold for 3 seconds to activate'
                              : _holdReady
                              ? 'Release to continue'
                              : 'Keep holding…',
                          style: const TextStyle(
                            color: AppColors.surface,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          cardSurface(
            child: Row(
              children: [
                circularIcon(
                  size: 38,
                  iconSize: 20,
                  background: AppColors.background,
                  foreground: AppColors.primary,
                  icon: Icons.people_outline,
                ),
                const SizedBox(width: 11),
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
