import 'package:aegis/models/alert_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AlertRepo {
  AlertRepo({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _alerts(String uid) =>
      _firestore.collection('users').doc(uid).collection('alerts');

  Future<AlertModel> saveAlert(AlertModel alert) async {
    final doc = await _alerts(alert.uid).add(alert.toJson());
    return alert.copyWith(id: doc.id);
  }

  Future<void> updateAlert(AlertModel alert) {
    final id = alert.id;
    if (id == null) {
      throw StateError('Cannot update an alert without an id.');
    }
    return _alerts(alert.uid).doc(id).update(alert.toJson());
  }

  Stream<AlertModel?> watchActiveAlert(String uid) {
    return _alerts(uid)
        .where('active', isEqualTo: true)
        .limit(1)
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;
          final doc = snapshot.docs.first;
          return AlertModel.fromJson(doc.id, doc.data());
        });
  }

  Stream<List<AlertModel>> watchAlerts(String uid) {
    return _alerts(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AlertModel.fromJson(doc.id, doc.data()))
              .toList(growable: false),
        );
  }
}
