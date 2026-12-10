import 'dart:developer' as developer;

import 'package:aegis/models/alert_model.dart';
import 'package:aegis/repo/alert_repo.dart';
import 'package:aegis/repo/contact_repo.dart';
import 'package:aegis/services/alert_notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

class _SmsDispatchResult {
  const _SmsDispatchResult({
    required this.submittedCount,
    required this.failedCount,
    required this.contactCount,
  });

  final int submittedCount;
  final int failedCount;
  final int contactCount;
}

class AlertService {
  AlertService({
    required this.contactRepo,
    required this.alertRepo,
    FirebaseAuth? auth,
  }) : _auth = auth ?? FirebaseAuth.instance;

  static const _smsChannel = MethodChannel('aegis/direct_sms');

  final ContactRepo contactRepo;
  final AlertRepo alertRepo;
  final FirebaseAuth _auth;

  Future<int> sendAlert({String? description, Position? latLng}) async {
    final user = _requireUser();
    await _ensureAndroidSmsReady();

    final createdAt = DateTime.now().toUtc();
    final details = _trimmed(description);
    final message = StringBuffer(
      details == null
          ? 'SOS ALERT: I need help. Please contact me as soon as possible.'
          : 'SOS ALERT: $details',
    );
    if (latLng != null) {
      message.write(
        '\nLocation: https://maps.google.com/?q=${latLng.latitude},${latLng.longitude}',
      );
    }
    final dispatch = await _sendToContacts(user.uid, message.toString());

    final alert = AlertModel(
      uid: user.uid,
      createdAt: createdAt,
      description: details,
      latitude: latLng?.latitude,
      longitude: latLng?.longitude,
      submittedCount: dispatch.submittedCount,
      failedCount: dispatch.failedCount,
      active: true,
    );

    AlertModel? savedAlert;
    await _persistAlert(
      () async {
        savedAlert = await alertRepo.saveAlert(alert);
      },
      onPersisted: () async {
        final persistedAlert = savedAlert;
        if (persistedAlert == null) return;
        await AlertNotificationService.showLiveAlert(alert: persistedAlert);
      },
      dispatch: dispatch,
      persistenceFailure:
          'SOS SMS submitted to ${dispatch.submittedCount} contacts, but the '
          'alert record could not be saved to Firebase.',
    );

    return dispatch.submittedCount;
  }

  Future<int> endAlert({required AlertModel alert, String? description}) async {
    final user = _requireUser();
    if (alert.id == null || !alert.isActive) {
      throw StateError('There is no active SOS alert to end.');
    }
    if (alert.uid != user.uid) {
      throw StateError('Sign in before ending an SOS alert.');
    }

    await _ensureAndroidSmsReady();

    final details = _trimmed(description);
    final message = details == null
        ? 'SOS ALERT ENDED: I am safe now. You can stand down.'
        : 'SOS ALERT ENDED: $details';

    final dispatch = await _sendToContacts(user.uid, message);

    final ended = alert.copyWith(
      endedAt: DateTime.now().toUtc(),
      endDescription: details,
      endSubmittedCount: dispatch.submittedCount,
      endFailedCount: dispatch.failedCount,
      active: false,
    );

    await _persistAlert(
      () => alertRepo.updateAlert(ended),
      onPersisted: AlertNotificationService.cancelLiveAlert,
      dispatch: dispatch,
      persistenceFailure:
          'End-alert SMS submitted to ${dispatch.submittedCount} contacts, but '
          'the alert record could not be updated in Firebase.',
    );

    return dispatch.submittedCount;
  }

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before sending an SOS alert.');
    }
    return user;
  }

  Future<void> _ensureAndroidSmsReady() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError('Sending SMS directly from the SIM is Android-only.');
    }

    final permissionGranted = await _smsChannel.invokeMethod<bool>(
      'requestPermission',
    );
    if (permissionGranted != true) {
      throw StateError('SMS permission is required to send an SOS alert.');
    }
  }

  String? _trimmed(String? value) {
    final details = value?.trim();
    if (details == null || details.isEmpty) return null;
    return details;
  }

  Future<_SmsDispatchResult> _sendToContacts(String uid, String message) async {
    final contacts = await contactRepo.readContacts(uid);
    if (contacts.isEmpty) {
      throw StateError('Add at least one trusted contact before sending SOS.');
    }

    var submittedCount = 0;
    var failedCount = 0;

    for (final contact in contacts) {
      try {
        final submitted = await _smsChannel.invokeMethod<bool>('sendSms', {
          'to': contact.phoneNumber,
          'message': message,
        });
        if (submitted != true) {
          throw StateError('Android did not accept the SMS request.');
        }
        submittedCount++;
      } catch (error, stackTrace) {
        failedCount++;
        developer.log(
          'Could not submit an SOS SMS to a trusted contact.',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }

    return _SmsDispatchResult(
      submittedCount: submittedCount,
      failedCount: failedCount,
      contactCount: contacts.length,
    );
  }

  Future<void> _persistAlert(
    Future<void> Function() persist, {
    Future<void> Function()? onPersisted,
    required _SmsDispatchResult dispatch,
    required String persistenceFailure,
  }) async {
    Object? persistenceError;
    try {
      await persist();
    } catch (error, stackTrace) {
      persistenceError = error;
      developer.log(
        'Could not save the SOS alert to Firebase.',
        error: error,
        stackTrace: stackTrace,
      );
    }

    if (persistenceError == null && onPersisted != null) {
      try {
        await onPersisted();
      } catch (error, stackTrace) {
        developer.log(
          'Could not update the SOS notification.',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }

    if (dispatch.failedCount > 0) {
      final deliveryError =
          'Could not submit SMS to ${dispatch.failedCount} of '
          '${dispatch.contactCount} contacts. The other contacts were attempted.';
      if (persistenceError != null) {
        throw StateError('$deliveryError The alert record could not be saved.');
      }
      throw StateError(deliveryError);
    }

    if (persistenceError != null) {
      throw StateError(persistenceFailure);
    }
  }
}
