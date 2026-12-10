import 'package:cloud_firestore/cloud_firestore.dart';

class AlertModel {
  final String? id;
  final String uid;
  final DateTime createdAt;
  final DateTime? endedAt;
  final String? description;
  final String? endDescription;
  final double? latitude;
  final double? longitude;
  final int submittedCount;
  final int failedCount;
  final int endSubmittedCount;
  final int endFailedCount;
  final bool active;

  const AlertModel({
    this.id,
    required this.uid,
    required this.createdAt,
    this.endedAt,
    this.description,
    this.endDescription,
    this.latitude,
    this.longitude,
    required this.submittedCount,
    required this.failedCount,
    this.endSubmittedCount = 0,
    this.endFailedCount = 0,
    this.active = false,
  });

  bool get isActive => active && endedAt == null;

  String get status {
    if (isActive) return 'active';
    return failedCount == 0 ? 'sent' : 'partial';
  }

  factory AlertModel.fromJson(String id, Map<String, dynamic> json) {
    return AlertModel(
      id: id,
      uid: json['uid'] as String,
      createdAt: _dateTime(json['createdAt']),
      endedAt: json['endedAt'] == null ? null : _dateTime(json['endedAt']),
      description: json['description'] as String?,
      endDescription: json['endDescription'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      submittedCount: json['submittedCount'] as int? ?? 0,
      failedCount: json['failedCount'] as int? ?? 0,
      endSubmittedCount: json['endSubmittedCount'] as int? ?? 0,
      endFailedCount: json['endFailedCount'] as int? ?? 0,
      active: json['active'] as bool? ?? false,
    );
  }

  static DateTime _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw FormatException('Invalid alert timestamp: $value');
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'createdAt': createdAt,
    'endedAt': endedAt,
    'description': description,
    'endDescription': endDescription,
    'latitude': latitude,
    'longitude': longitude,
    'submittedCount': submittedCount,
    'failedCount': failedCount,
    'endSubmittedCount': endSubmittedCount,
    'endFailedCount': endFailedCount,
    'active': active,
    'status': status,
  };

  AlertModel copyWith({
    String? id,
    DateTime? endedAt,
    String? endDescription,
    int? endSubmittedCount,
    int? endFailedCount,
    bool? active,
  }) {
    return AlertModel(
      id: id ?? this.id,
      uid: uid,
      createdAt: createdAt,
      endedAt: endedAt ?? this.endedAt,
      description: description,
      endDescription: endDescription ?? this.endDescription,
      latitude: latitude,
      longitude: longitude,
      submittedCount: submittedCount,
      failedCount: failedCount,
      endSubmittedCount: endSubmittedCount ?? this.endSubmittedCount,
      endFailedCount: endFailedCount ?? this.endFailedCount,
      active: active ?? this.active,
    );
  }
}
