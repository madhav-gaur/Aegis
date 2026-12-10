import 'package:aegis/models/alert_model.dart';
import 'package:aegis/provider/contact_provider.dart';
import 'package:aegis/provider/user_provider.dart';
import 'package:aegis/repo/alert_repo.dart';
import 'package:aegis/services/alert_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final alertRepoProvider = Provider<AlertRepo>((ref) => AlertRepo());
final alertsProvider = StreamProvider<List<AlertModel>>((ref) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield const [];
    return;
  }
  yield* ref.watch(alertRepoProvider).watchAlerts(user.uid);
});

final activeAlertProvider = StreamProvider<AlertModel?>((ref) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield null;
    return;
  }
  yield* ref.watch(alertRepoProvider).watchActiveAlert(user.uid);
});

class EndingAlertNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnding(bool value) => state = value;
}

final isEndingAlertProvider =
    NotifierProvider<EndingAlertNotifier, bool>(EndingAlertNotifier.new);

final alertServiceProvider = Provider<AlertService>(
  (ref) => AlertService(
    contactRepo: ref.watch(contactRepoProvider),
    alertRepo: ref.watch(alertRepoProvider),
  ),
);
