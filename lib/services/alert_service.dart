import 'dart:developer' as developer;


import 'package:aegis/models/alert_model.dart';
import 'package:aegis/repo/contact_repo.dart';
import 'package:aegis/repo/alert_repo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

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
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError('Sending SMS directly from the SIM is Android-only.');
    }

    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before sending an SOS alert.');
    }

    final contacts = await contactRepo.readContacts(user.uid);
    if (contacts.isEmpty) {
      throw StateError('Add at least one trusted contact before sending SOS.');
    }

    final permissionGranted = await _smsChannel.invokeMethod<bool>(
      'requestPermission',
    );
    if (permissionGranted != true) {
      throw StateError('SMS permission is required to send an SOS alert.');
    }

    final createdAt = DateTime.now().toUtc();
    final details = description?.trim();
    final message = StringBuffer(
      details == null || details.isEmpty
          ? 'SOS ALERT: I need help. Please contact me as soon as possible.'
          : 'SOS ALERT: $details',
    );
    if (latLng != null) {
      message.write(
        '\nLocation: https://maps.google.com/?q=${latLng.latitude},${latLng.longitude}',
      );
    }

    var submittedCount = 0;
    var failedCount = 0;

    for (final contact in contacts) {
      try {
        final submitted = await _smsChannel.invokeMethod<bool>('sendSms', {
          'to': contact.phoneNumber,
          'message': message.toString(),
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

    final alert = AlertModel(
      uid: user.uid,
      createdAt: createdAt,
      endedAt: DateTime.now().toUtc(),
      description: details == null || details.isEmpty ? null : details,
      latitude: latLng?.latitude,
      longitude: latLng?.longitude,
      submittedCount: submittedCount,
      failedCount: failedCount,
    );

    Object? persistenceError;
    try {
      await alertRepo.saveAlert(alert);
    } catch (error, stackTrace) {
      persistenceError = error;
      developer.log(
        'Could not save the SOS alert to Firebase.',
        error: error,
        stackTrace: stackTrace,
      );
    }

    if (failedCount > 0) {
      final deliveryError =
          'Could not submit SMS to $failedCount of ${contacts.length} contacts. '
          'The other contacts were attempted.';
      if (persistenceError != null) {
        throw StateError(
          '$deliveryError The alert record could not be saved to Firebase.',
        );
      }
      throw StateError(deliveryError);
    }

    if (persistenceError != null) {
      throw StateError(
        'SOS SMS submitted to $submittedCount contacts, but the alert record '
        'could not be saved to Firebase.',
      );
    }

    return submittedCount;
  }
}
