import 'package:aegis/models/alert_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AlertRepo {
  AlertRepo({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<void> saveAlert(AlertModel alert) {
    return _firestore
        .collection('users')
        .doc(alert.uid)
        .collection('alerts')
        .add(alert.toJson());
  }
}
