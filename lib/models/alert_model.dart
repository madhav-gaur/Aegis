class AlertModel {
  final String uid;
  final DateTime createdAt;
  final DateTime endedAt;
  final String? description;
  final double? latitude;
  final double? longitude;
  final int submittedCount;
  final int failedCount;

  const AlertModel({
    required this.uid,
    required this.createdAt,
    required this.endedAt,
    this.description,
    this.latitude,
    this.longitude,
    required this.submittedCount,
    required this.failedCount,
  });

  String get status => failedCount == 0 ? 'sent' : 'partial';

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'createdAt': createdAt,
    'endedAt': endedAt,
    'description': description,
    'latitude': latitude,
    'longitude': longitude,
    'submittedCount': submittedCount,
    'failedCount': failedCount,
    'status': status,
  };
}
