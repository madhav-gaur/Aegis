import 'package:aegis/models/contact_model.dart';
import 'package:aegis/repo/contact_repo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

class ContactService {
  ContactService({required this._contactRepo, FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final ContactRepo _contactRepo;
  final FirebaseAuth _auth;

  Future<void> addContact({
    required String name,
    required String phoneNumber,
  }) async {
    await _saveContact(
      contact: TrustedContact(
        name: name.trim(),
        phoneNumber: phoneNumber.trim(),
      ),
    );
  }

  Future<void> updateContact({
    required String id,
    required String name,
    required String phoneNumber,
  }) async {
    await _saveContact(
      contact: TrustedContact(
        id: id,
        name: name.trim(),
        phoneNumber: phoneNumber.trim(),
      ),
    );
  }

  Future<void> deleteContact(String id) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before managing trusted contacts.');
    }

    await _contactRepo.deleteContact(user.uid, id);
  }

  Future<void> _saveContact({required TrustedContact contact}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before managing trusted contacts.');
    }

    final normalizedName = contact.name.trim();
    final normalizedPhoneNumber = contact.phoneNumber.trim();
    if (normalizedName.length < 2 || normalizedName.length > 100) {
      throw ArgumentError.value(
        contact.name,
        'name',
        'Name must be 2-100 characters.',
      );
    }
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(normalizedPhoneNumber)) {
      throw ArgumentError.value(
        contact.phoneNumber,
        'phoneNumber',
        'Phone number must use international format.',
      );
    }

    final normalizedContact = TrustedContact(
      id: contact.id,
      name: normalizedName,
      phoneNumber: normalizedPhoneNumber,
      source: contact.source,
    );
    if (contact.id == null) {
      await _contactRepo.addContact(user.uid, normalizedContact);
    } else {
      await _contactRepo.updateContact(user.uid, normalizedContact);
    }
  }

  Future<int> importContacts() async {
    final status = await FlutterContacts.permissions.request(
      PermissionType.read,
    );
    if (status != PermissionStatus.granted &&
        status != PermissionStatus.limited) {
      throw Exception('Contacts Permission Denied');
    }

    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before importing phone contacts.');
    }

    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone},
    );

    final importedContacts = [
      for (final contact in contacts)
        for (var index = 0; index < contact.phones.length; index++)
          PhoneContactCandidate(
            id: '${contact.id ?? contact.displayName ?? 'contact'}-$index',
            name: _contactName(contact.displayName),
            phoneNumber: _normalizePhoneNumber(
              contact.phones[index].normalizedNumber ??
                  contact.phones[index].number,
            ),
          ),
    ];
    return _contactRepo.saveImportedPhoneContacts(user.uid, importedContacts);
  }

  Future<int> addTrustedPhoneContacts(List<TrustedContact> candidates) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before managing trusted contacts.');
    }

    final contacts = candidates
        .map((candidate) {
          final name = candidate.name.trim();
          final phoneNumber = candidate.phoneNumber.trim();
          if (name.length < 2 || name.length > 100) {
            throw ArgumentError.value(name, 'name', 'Contact name is invalid.');
          }
          if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phoneNumber)) {
            throw ArgumentError.value(
              phoneNumber,
              'phoneNumber',
              'Phone number must use international format.',
            );
          }
          return TrustedContact(name: name, phoneNumber: phoneNumber);
        })
        .toList(growable: false);

    return _contactRepo.addTrustedContacts(user.uid, contacts);
  }

  String _contactName(String? displayName) {
    final name = displayName?.trim();
    if (name == null || name.isEmpty) return 'Unknown';
    return name.length > 100 ? name.substring(0, 100) : name;
  }

  String _normalizePhoneNumber(String number) {
    final normalized = number.replaceAll(RegExp(r'[\s().-]'), '').trim();
    final phoneNumber = normalized.startsWith('00')
        ? '+${normalized.substring(2)}'
        : normalized;
    return phoneNumber.length > 64 ? phoneNumber.substring(0, 64) : phoneNumber;
  }
}
