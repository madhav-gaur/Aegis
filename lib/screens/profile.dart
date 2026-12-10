import 'package:aegis/models/contact_model.dart';
import 'package:aegis/models/alert_model.dart';
import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/repo/contact_repo.dart';
import 'package:aegis/router/routes.dart';
import 'package:aegis/services/account_service.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/themes/app_fonts.dart';
import 'package:aegis/utils/app_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class Profile extends ConsumerStatefulWidget {
  const Profile({super.key});

  @override
  ConsumerState<Profile> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<Profile> with WidgetsBindingObserver {
  final _contactRepo = ContactRepo();
  late Future<Map<String, String>> _permissionsFuture;
  bool _deletingAccount = false;
  bool _deletingImportedContacts = false;
  bool _signingOut = false;
  final _smsChannel = const MethodChannel('aegis/direct_sms');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _permissionsFuture = _loadPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _permissionsFuture = _loadPermissions());
    }
  }

  Future<Map<String, String>> _loadPermissions() async {
    final values = <String, String>{};
    try {
      final permission = await Geolocator.checkPermission();
      values['Location'] = switch (permission) {
        LocationPermission.always || LocationPermission.whileInUse => 'Allowed',
        LocationPermission.deniedForever => 'Blocked',
        _ => 'Not allowed',
      };
    } catch (_) {
      values['Location'] = 'Unavailable';
    }
    try {
      final permission = await FlutterContacts.permissions.check(
        PermissionType.read,
      );
      values['Contacts'] =
          permission == PermissionStatus.granted ||
              permission == PermissionStatus.limited
          ? 'Allowed'
          : 'Not allowed';
    } catch (_) {
      values['Contacts'] = 'Unavailable';
    }
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      values['Notifications'] = switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => 'Allowed',
        AuthorizationStatus.denied => 'Not allowed',
        _ => 'Not requested',
      };
    } catch (_) {
      values['Notifications'] = 'Unavailable';
    }
    try {
      final granted = await _smsChannel.invokeMethod<bool>('hasPermission');
      values['SMS'] = granted == true ? 'Allowed' : 'Not allowed';
    } on MissingPluginException {
      values['SMS'] = 'Unavailable';
    } on PlatformException {
      values['SMS'] = 'Unavailable';
    }
    return values;
  }

  Future<void> _openAppSettings() async {
    final opened = await Geolocator.openAppSettings();
    if (!opened && mounted) {
      AppToast.error('Could not open app settings.', context: context);
    }
  }

  Future<void> _deleteAllImportedContacts(int count) async {
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all imported contacts?'),
        content: Text(
          'This will permanently remove all $count imported contacts from Aegis. Contacts in your phone address book will not be changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _deletingImportedContacts = true);
    try {
      final deleted = await _contactRepo.deleteAllImportedPhoneContacts(
        user.uid,
      );
      if (mounted) {
        AppToast.success(
          '$deleted imported contacts deleted.',
          context: context,
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error('Could not delete imported contacts.', context: context);
      }
    } finally {
      if (mounted) setState(() => _deletingImportedContacts = false);
    }
  }

  Future<void> _deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _deletingAccount) return;
    final usesPassword = user.providerData.any(
      (info) => info.providerId == EmailAuthProvider.PROVIDER_ID,
    );
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your account, alerts, and saved contacts.',
            ),
            if (usesPassword) ...[
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm with your password',
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Text('You will be asked to verify with Google.'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      passwordController.dispose();
      return;
    }

    setState(() => _deletingAccount = true);
    try {
      await AccountService().deleteAccount(
        password: usesPassword ? passwordController.text : null,
      );
      if (mounted) context.go(AppRoutes.signin);
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'wrong-password' || 'invalid-credential' =>
          'The password or Google account could not be verified.',
        'requires-recent-login' =>
          'Please sign in again, then delete your account.',
        _ => 'Could not delete the account. Please try again.',
      };
      if (mounted) {
        AppToast.error(message, context: context);
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(
          'Could not delete the account. Please try again.',
          context: context,
        );
      }
    } finally {
      passwordController.dispose();
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    AlertModel? activeAlert;
    try {
      activeAlert = await ref.read(activeAlertProvider.future);
    } catch (_) {
      if (mounted) {
        AppToast.error(
          'Could not check for an active alert. Try again.',
          context: context,
        );
      }
      return;
    }
    final alertToEnd = activeAlert;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        icon: Icon(
          alertToEnd == null ? Icons.logout : Icons.warning_amber_rounded,
          color: alertToEnd == null ? AppColors.primary : AppColors.secondary,
        ),
        title: Text(
          alertToEnd == null ? 'Sign out?' : 'End alert and sign out?',
        ),
        content: alertToEnd == null
            ? const Text('Are you sure you want to sign out?')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'An SOS alert is active. Before signing you out, Aegis will '
                    'end the alert and send an end-alert SMS to your trusted '
                    'contacts.',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Default SMS: SOS ALERT ENDED: '
                      'I am safe now. You can stand down.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'You will stay signed in if the alert cannot be ended.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: alertToEnd == null
                  ? AppColors.primary
                  : AppColors.secondary,
              foregroundColor: AppColors.surface,
            ),
            child: Text(
              alertToEnd == null ? 'Sign out' : 'End alert & sign out',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _signingOut = true);
    try {
      if (alertToEnd != null) {
        await ref.read(alertServiceProvider).endAlert(alert: alertToEnd);
      }
      await FirebaseAuth.instance.signOut();
      if (mounted) context.go(AppRoutes.signin);
    } catch (_) {
      if (mounted) {
        AppToast.error(
          'Could not end the alert. Please try again before signing out.',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text('You are signed out.'));
    final userDoc = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text(
          'Profile',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Your details',
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: userDoc.snapshots(),
            builder: (context, snapshot) {
              final data = snapshot.data?.data() ?? const <String, dynamic>{};
              final name =
                  data['name'] as String? ?? user.displayName ?? 'User';
              final email = data['email'] as String? ?? user.email ?? '—';
              final phone =
                  data['phoneNumber'] as String? ?? user.phoneNumber ?? '';
              return Column(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.background,
                    child: Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    style: Theme.of(context).textTheme.titleLarge!
                        .copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: email,
                  ),
                  if (phone.isNotEmpty)
                    _InfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: phone,
                    ),
                  _InfoRow(
                    icon: Icons.verified_user_outlined,
                    label: 'Sign-in',
                    value: user.providerData
                        .map(
                          (info) => switch (info.providerId) {
                            'google.com' => 'Google',
                            'password' => 'Email and password',
                            _ => info.providerId,
                          },
                        )
                        .toSet()
                        .join(', '),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          title: 'Imported contacts',
          subtitle: 'Remove contacts imported from your phone.',
          child: StreamBuilder<List<TrustedContact>>(
            stream: _contactRepo.watchImportedPhoneContacts(user.uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Could not load imported contacts.');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final contacts = snapshot.data!;
              if (contacts.isEmpty) {
                return const Text(
                  'No imported contacts.',
                  style: TextStyle(color: AppColors.muted),
                );
              }
              return Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${contacts.length} imported ${contacts.length == 1 ? 'contact' : 'contacts'}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _deletingImportedContacts
                          ? null
                          : () => _deleteAllImportedContacts(contacts.length),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                      ),
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: Text(
                        _deletingImportedContacts
                            ? 'Deleting imported contacts…'
                            : 'Delete all imported contacts',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          title: 'App permissions',
          subtitle: 'Check access used by safety features.',
          child: FutureBuilder<Map<String, String>>(
            future: _permissionsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final permissions = snapshot.data ?? const <String, String>{};
              return Column(
                children: [
                  for (final entry in permissions.entries)
                    _PermissionRow(name: entry.key, status: entry.value),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _openAppSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Manage app permissions'),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _signingOut ? null : _signOut,
          icon: _signingOut
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.logout),
          label: Text(
            _signingOut ? 'Signing out…' : 'Sign out',
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _deletingAccount ? null : _deleteAccount,
          style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
          icon: _deletingAccount
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_forever_outlined),
          label: Text(
            _deletingAccount ? 'Deleting account…' : 'Delete account',
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.surface,
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.muted),
        const SizedBox(width: 10),
        SizedBox(
          width: 62,
          child: Text(label, style: const TextStyle(color: AppColors.muted)),
        ),
        Expanded(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.name, required this.status});

  final String name;
  final String status;

  @override
  Widget build(BuildContext context) {
    final allowed = status == 'Allowed';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(switch (name) {
        'Location' => Icons.location_on_outlined,
        'Contacts' => Icons.contacts_outlined,
        'Notifications' => Icons.notifications_none,
        _ => Icons.sms_outlined,
      }, color: AppColors.muted),
      title: Text(name),
      trailing: Text(
        status,
        style: TextStyle(
          color: allowed ? AppColors.tertiary : AppColors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
