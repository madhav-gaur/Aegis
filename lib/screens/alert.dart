import 'dart:async';
import 'dart:developer' as developer;

import 'package:aegis/components/text_field.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/utils/get_location.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

class Alert extends StatefulWidget {
  const Alert({
    super.key,
    required this.onCancel,
    required this.onSendNow,
    required this.onLocationChanged,
    required this.description,
    this.isSending = false,
    this.latLng,
  });

  final VoidCallback onCancel;
  final VoidCallback onSendNow;
  final ValueChanged<Position?> onLocationChanged;
  final bool isSending;
  final TextEditingController description;
  final Position? latLng;

  @override
  State<Alert> createState() => _AlertState();
}

class _AlertState extends State<Alert> {
  static const _dispatchDelay = Duration(seconds: 10);
  static const _tickInterval = Duration(milliseconds: 100);

  Timer? _timer;
  Duration _remaining = _dispatchDelay;
  bool _hasAutoSent = false;

  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;
  bool _isLocation = false;
  bool _isLoadingLocation = false;
  String? _locationError;
  Position? latLng;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);

    var lastTimerTick = 0;
    _timer = Timer.periodic(_tickInterval, (timer) {
      if (!mounted) return;
      final elapsedTicks = timer.tick - lastTimerTick;
      lastTimerTick = timer.tick;
      if (_isFocused || _isLoadingLocation || _remaining <= Duration.zero) {
        return;
      }

      final elapsed = Duration(
        milliseconds: _tickInterval.inMilliseconds * elapsedTicks,
      );
      final remaining = _remaining - elapsed;
      if (remaining <= Duration.zero) {
        _timer?.cancel();
        setState(() => _remaining = Duration.zero);
        _sendAutomatically();
        return;
      }
      setState(() => _remaining = remaining);
    });
  }

  void _sendAutomatically() {
    if (_hasAutoSent || widget.isSending) return;
    _hasAutoSent = true;
    widget.onSendNow();
  }

  void _sendManually() {
    if (widget.isSending || _isLoadingLocation) return;
    _timer?.cancel();
    _hasAutoSent = true;
    widget.onSendNow();
  }

  void _onFocusChange() {
    final isFocused = _focusNode.hasFocus;
    if (_isFocused == isFocused) return;
    setState(() {
      _isFocused = isFocused;
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();

    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (_remaining.inMilliseconds / 1000).ceil();

    return Container(
      key: const ValueKey('active-alert'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: AppColors.primary,
                    ),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.surface,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'SOS ALERT',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 50,
                    height: 50,
                    child: CircularProgressIndicator(
                      value: seconds / 10,
                      strokeWidth: 3,
                      backgroundColor: AppColors.tertiary,
                      valueColor: AlwaysStoppedAnimation(
                        AppColors.tertiaryaccent,
                      ),
                    ),
                  ),
                  Text(
                    '$seconds',
                    key: const ValueKey('alert-countdown'),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 28,
                      height: 0.95,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SECONDS UNTIL SEND',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              !_isFocused
                  ? Text('$seconds s')
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.pause_circle_outline_rounded,
                            color: AppColors.primary,
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'On Hold',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
            ],
          ),
          const SizedBox(height: 24),
          AppTextField(
            controller: widget.description,
            label: 'Optional Description',
            prefixIcon: Icons.description,
            focusNode: _focusNode,
            onTapOutside: _focusNode.unfocus,
          ),
          SizedBox(height: 12),
          Material(
            child: CheckboxListTile(
              value: _isLocation,
              onChanged: _isLoadingLocation || widget.isSending
                  ? null
                  : (val) async {
                      if (val != true) {
                        setState(() {
                          _isLocation = false;
                          _locationError = null;
                          latLng = null;
                        });
                        widget.onLocationChanged(null);
                        return;
                      }

                      setState(() {
                        _isLoadingLocation = true;
                        _locationError = null;
                      });
                      try {
                        final position = await getCoordinates();
                        if (!mounted) return;
                        setState(() {
                          latLng = position;
                          _isLocation = true;
                        });
                        widget.onLocationChanged(position);
                      } catch (error, stackTrace) {
                        developer.log(
                          'Could not get the current location.',
                          error: error,
                          stackTrace: stackTrace,
                        );
                        if (!mounted) return;
                        setState(() {
                          _isLocation = false;
                          _locationError = error.toString();
                        });
                      } finally {
                        if (mounted) {
                          setState(() => _isLoadingLocation = false);
                        }
                      }
                    },
              title: const Text(
                'Send Maps Location',
                style: TextStyle(color: AppColors.primary),
              ),
              subtitle: _isLoadingLocation
                  ? const Text('Getting your current location...')
                  : _locationError == null
                  ? null
                  : Text(_locationError!),
              activeColor: AppColors.tertiary,
              checkColor: AppColors.surface,
              tileColor: AppColors.background,
              selectedTileColor: AppColors.tertiary.withAlpha(25),
              selected: _isLocation,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: _isLocation
                    ? BorderSide(color: AppColors.tertiary)
                    : BorderSide(color: AppColors.surface),
              ),
            ),
          ),
          Text(
            seconds == 0
                ? 'Sending SOS...'
                : 'Review your alert before sending.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.isSending ? null : widget.onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.muted,
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: AppColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: widget.isSending || _isLoadingLocation
                      ? null
                      : _sendManually,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.surface,
                    minimumSize: const Size.fromHeight(52),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    widget.isSending ? 'Sending...' : 'Send SMS',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
