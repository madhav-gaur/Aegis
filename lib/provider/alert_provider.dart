import 'package:aegis/provider/contact_provider.dart';
import 'package:aegis/repo/alert_repo.dart';
import 'package:aegis/services/alert_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final alertRepoProvider = Provider<AlertRepo>((ref) => AlertRepo());

final alertServiceProvider = Provider<AlertService>(
  (ref) => AlertService(
    contactRepo: ref.watch(contactRepoProvider),
    alertRepo: ref.watch(alertRepoProvider),
  ),
);
