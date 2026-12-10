import 'package:aegis/models/contact_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ContactRepo {
  ContactRepo({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _contacts(String uid) {
    return _firestore.collection('users').doc(uid).collection('contacts');
  }

  CollectionReference<Map<String, dynamic>> _phoneContacts(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('mobile-contacts');
  }

  Future<void> addContact(String uid, TrustedContact contact) {
    return _contacts(uid)
        .add({...contact.toJson(), 'createdAt': FieldValue.serverTimestamp()});
  }

  Future<int> addTrustedContacts(
    String uid,
    List<TrustedContact> contacts,
  ) async {
    final collection = _contacts(uid);
    final existing = await collection.get();
    final existingNumbers = existing.docs
        .map((document) => document.data()['phoneNumber'] as String?)
        .whereType<String>()
        .toSet();
    final uniqueContacts = <TrustedContact>[];
    final seenNumbers = <String>{...existingNumbers};
    for (final contact in contacts) {
      if (seenNumbers.add(contact.phoneNumber)) uniqueContacts.add(contact);
    }

    for (var start = 0; start < uniqueContacts.length; start += 450) {
      final batch = _firestore.batch();
      for (final contact in uniqueContacts.skip(start).take(450)) {
        batch.set(collection.doc(), {
          ...contact.toJson(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
    return uniqueContacts.length;
  }

  Future<int> saveImportedPhoneContacts(
    String uid,
    List<PhoneContactCandidate> contacts,
  ) async {
    final collection = _phoneContacts(uid);
    final existing = await collection.get();
    final byId = {for (final document in existing.docs) document.id: document};
    final byNumber = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final document in existing.docs) {
      final number = document.data()['phoneNumber'] as String?;
      if (number != null) byNumber.putIfAbsent(number, () => document);
    }

    final uniqueContacts = <String, PhoneContactCandidate>{};
    for (final contact in contacts) {
      uniqueContacts[contact.phoneNumber] = contact;
    }
    final entries = uniqueContacts.values.toList(growable: false);

    for (var start = 0; start < entries.length; start += 450) {
      final batch = _firestore.batch();
      for (final contact in entries.skip(start).take(450)) {
        final encodedId = Uri.encodeComponent(contact.id);
        final existingDocument =
            byId[encodedId] ?? byNumber[contact.phoneNumber];
        final reference =
            existingDocument?.reference ?? collection.doc(encodedId);
        batch.set(reference, {
          'name': contact.name,
          'phoneNumber': contact.phoneNumber,
          'source': TrustedContact.mobileSource,
          if (existingDocument == null)
            'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    }
    return entries.length;
  }

  Future<void> updateContact(String uid, TrustedContact contact) {
    final contactId = contact.id;
    if (contactId == null) {
      throw ArgumentError('A saved contact must have an id to be updated.');
    }

    return _contacts(uid).doc(contactId).update({
      'name': contact.name,
      'phoneNumber': contact.phoneNumber,
      'source': contact.source,
    });
  }

  Future<void> deleteContact(String uid, String contactId) {
    return _contacts(uid).doc(contactId).delete();
  }

  Future<int> deleteAllImportedPhoneContacts(String uid) async {
    final collection = _phoneContacts(uid);
    final snapshot = await collection.get();
    for (var start = 0; start < snapshot.docs.length; start += 400) {
      final batch = _firestore.batch();
      for (final document in snapshot.docs.skip(start).take(400)) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
    return snapshot.docs.length;
  }

  Future<List<TrustedContact>> readContacts(String uid) async {
    final snapshot = await _contacts(uid).orderBy('createdAt').get();
    return snapshot.docs
        .map(
          (document) => TrustedContact.fromJson(document.id, document.data()),
        )
        .toList(growable: false);
  }

  Stream<List<TrustedContact>> watchContacts(String uid) {
    return _contacts(uid)
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    TrustedContact.fromJson(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }

  Stream<List<TrustedContact>> watchImportedPhoneContacts(String uid) {
    return _phoneContacts(uid)
        .orderBy('name')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    TrustedContact.fromJson(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }
}
