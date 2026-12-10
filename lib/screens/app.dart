import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/screens/active_alert.dart';
import 'package:aegis/screens/add_contact.dart';
import 'package:aegis/screens/contact.dart';
import 'package:aegis/screens/history.dart';
import 'package:aegis/screens/home.dart';
import 'package:aegis/screens/phone_contacts.dart';
import 'package:aegis/screens/profile.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/themes/app_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  int _currentIndex = 0;
  bool _showImportContacts = true;

  void _openContacts() {
    setState(() => _currentIndex = 1);
  }

  void _dismissImportContacts() {
    setState(() => _showImportContacts = false);
  }

  Future<void> _addContact() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (context) => const AddContact()));
  }

  Future<void> _openPhoneContacts() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const PhoneContacts()),
    );
  }

  void _openHomeFromAlertBar() {
    setState(() => _currentIndex = 0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Home(onManageContacts: _openContacts),
      Contact(
        showImportContainer: _showImportContacts,
        onDismissImportContainer: _dismissImportContacts,
      ),
      const History(),
      const Profile(),
    ];

    final liveAlert = ref.watch(activeAlertProvider).asData?.value;
    final showActiveBar = liveAlert != null && _currentIndex != 0;

    return Scaffold(
      floatingActionButton: _currentIndex == 1
          ? Padding(
              padding: showActiveBar
                  ? EdgeInsets.only(bottom: 42)
                  : EdgeInsets.zero,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton(
                    heroTag: 'open-imported-phone-contacts',
                    tooltip: 'Select from imported contacts',
                    onPressed: _openPhoneContacts,
                    child: const Icon(Icons.contacts_outlined),
                  ),
                  const SizedBox(width: 12),
                  FloatingActionButton(
                    heroTag: 'add-manual-trusted-contact',
                    onPressed: _addContact,
                    child: const Icon(Icons.add),
                  ),
                ],
              ),
            )
          : null,
      body: Column(
        children: [
          Expanded(child: SafeArea(child: pages[_currentIndex])),
          if (showActiveBar)
            ActiveAlertBar(
              alert: liveAlert,
              onTapEndAlert: _openHomeFromAlertBar,
            ),
        ],
      ),
      bottomNavigationBar: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: NavigationBar(
          height: 64,
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.background,
          selectedIndex: _currentIndex,
          labelTextStyle: WidgetStatePropertyAll(
            AppFonts.caption.copyWith(color: AppColors.primary),
          ),
          onDestinationSelected: (index) {
            setState(() => _currentIndex = index);
            HapticFeedback.mediumImpact();
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: AppColors.muted),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
              label: 'Home',
              tooltip: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.group_outlined, color: AppColors.muted),
              selectedIcon: Icon(Icons.group_rounded, color: AppColors.primary),
              label: 'Contacts',
              tooltip: 'Contacts',
            ),
            NavigationDestination(
              icon: Icon(Icons.history, color: AppColors.muted),
              selectedIcon: Icon(
                Icons.history_rounded,
                color: AppColors.primary,
              ),
              label: 'History',
              tooltip: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline, color: AppColors.muted),
              selectedIcon: Icon(Icons.person, color: AppColors.primary),
              label: 'Profile',
              tooltip: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
