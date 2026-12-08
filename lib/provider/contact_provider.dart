import 'package:aegis/models/contact_model.dart';
import 'package:aegis/provider/user_provider.dart';
import 'package:aegis/repo/contact_repo.dart';
import 'package:aegis/services/contact_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final contactRepoProvider = Provider<ContactRepo>((ref) => ContactRepo());

final contactServiceProvider = Provider<ContactService>(
  (ref) => ContactService(contactRepo: ref.watch(contactRepoProvider)),
);

final trustedContactsProvider = StreamProvider<List<TrustedContact>>((
  ref,
) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield const [];
    return;
  }

  yield* ref.watch(contactRepoProvider).watchContacts(user.uid);
});

final phoneContactsProvider = StreamProvider<List<TrustedContact>>((
  ref,
) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield const [];
    return;
  }

  yield* ref.watch(contactRepoProvider).watchImportedPhoneContacts(user.uid);
});
