class TrustedContact {
  const TrustedContact({
    this.id,
    required this.name,
    required this.phoneNumber,
    this.source = 'manual',
  });

  static const manualSource = 'manual';
  static const mobileSource = 'mobile';

  final String? id;
  final String name;
  final String phoneNumber;
  final String source;
  bool get hasValidPhoneNumber =>
      RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phoneNumber);

  Map<String, dynamic> toJson() => {
    'name': name,
    'phoneNumber': phoneNumber,
    'source': source,
  };

  factory TrustedContact.fromJson(String id, Map<String, dynamic> json) {
    return TrustedContact(
      id: id,
      name: json['name'] as String,
      phoneNumber: json['phoneNumber'] as String,
      source: json['source'] as String? ?? TrustedContact.manualSource,
    );
  }
}

class PhoneContactCandidate {
  const PhoneContactCandidate({
    required this.id,
    required this.name,
    required this.phoneNumber,
  });

  final String id;
  final String name;
  final String phoneNumber;

  bool get hasValidPhoneNumber =>
      RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phoneNumber);
}
