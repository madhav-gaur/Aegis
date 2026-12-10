import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:aegis/components/text_field.dart';
import 'package:aegis/models/alert_model.dart';
import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/utils/end_alert.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ActiveAlertContainer extends ConsumerStatefulWidget {
  const ActiveAlertContainer({super.key, required this.alert});

  final AlertModel alert;

  @override
  ConsumerState<ActiveAlertContainer> createState() =>
      _ActiveAlertContainerState();
}

class _ActiveAlertContainerState extends ConsumerState<ActiveAlertContainer> {
  late final TextEditingController _description;
  Timer? _ticker;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _description = TextEditingController();
    _elapsed = DateTime.now().toUtc().difference(widget.alert.createdAt);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsed = DateTime.now().toUtc().difference(widget.alert.createdAt);
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _description.dispose();
    super.dispose();
  }

  Future<void> _endAlert() {
    return endActiveAlert(
      context: context,
      ref: ref,
      alert: widget.alert,
      description: _description.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEnding = ref.watch(isEndingAlertProvider);
    final elapsed = _formatElapsed(_elapsed);

    return Container(
      key: const ValueKey('live-alert'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.emergency_share_outlined,
                  color: AppColors.secondary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SOS alert',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Live safety alert in progress',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, color: AppColors.secondary, size: 8),
                    SizedBox(width: 6),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: AppColors.secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7F5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                const Text(
                  'TIME ACTIVE',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  elapsed,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 42,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'When you are safe, end the alert to let your contacts know.',
            style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _description,
            label: 'End message (optional)',
            hintText: 'Add a note for your trusted contacts',
            prefixIcon: Icons.edit_note_outlined,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isEnding ? null : _endAlert,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: AppColors.surface,
                minimumSize: const Size.fromHeight(54),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                isEnding ? 'Ending alert…' : 'End alert',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ActiveAlertBar extends ConsumerStatefulWidget {
  const ActiveAlertBar({
    super.key,
    required this.alert,
    required this.onTapEndAlert,
  });

  final AlertModel alert;
  final VoidCallback onTapEndAlert;

  @override
  ConsumerState<ActiveAlertBar> createState() => _ActiveAlertBarState();
}

class _ActiveAlertBarState extends ConsumerState<ActiveAlertBar> {
  @override
  Widget build(BuildContext context) {
    final isEnding = ref.watch(isEndingAlertProvider);

    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(120),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(8, 0, 5, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: AppColors.primary,
            border: Border.all(
              color: AppColors.surface.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.emergency_share_outlined,
                    color: AppColors.secondary,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Alert active',
                      style: TextStyle(
                        color: AppColors.surface,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: isEnding ? null : widget.onTapEndAlert,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 0,
                      ),
                      visualDensity: VisualDensity(vertical: -2),
                      backgroundColor: AppColors.secondary.withRed(180),
                      foregroundColor: AppColors.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadiusGeometry.circular(120),
                      ),
                    ),
                    child: Text(
                      isEnding ? 'Ending...' : 'End Alert',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatElapsed(Duration elapsed) {
  final hours = elapsed.inHours;
  final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}
