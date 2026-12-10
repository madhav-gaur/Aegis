import 'dart:developer' as developer;

import 'package:aegis/models/contact_model.dart';
import 'package:aegis/provider/contact_provider.dart';
import 'package:aegis/screens/add_contact.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/themes/app_fonts.dart';
import 'package:aegis/utils/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PhoneContacts extends ConsumerStatefulWidget {
  const PhoneContacts({super.key});

  @override
  ConsumerState<PhoneContacts> createState() => _PhoneContactsState();
}

class _PhoneContactsState extends ConsumerState<PhoneContacts> {
  final Set<String> _selectedIds = {};
  bool _isSaving = false;
  bool _isImporting = false;

  Future<void> _syncPhoneContacts() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      final count = await ref.read(contactServiceProvider).importContacts();
      if (mounted) {
        AppToast.success('Synced $count phone contacts.', context: context);
      }
    } catch (error, stackTrace) {
      developer.log(
        'Could not sync phone contacts.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        AppToast.error(
          'Could not sync contacts. Please try again.',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _addSelected(List<TrustedContact> contacts) async {
    if (_selectedIds.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final addedCount = await ref
          .read(contactServiceProvider)
          .addTrustedPhoneContacts(
            contacts
                .where((contact) => _selectedIds.contains(contact.id))
                .toList(growable: false),
          );
      if (mounted) Navigator.of(context).pop(addedCount);
    } catch (error, stackTrace) {
      developer.log(
        'Could not add selected phone contacts as trusted contacts.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        AppToast.error(
          'Could not add contacts. Please try again.',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addNumberManually() {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const AddContact()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phoneContacts = ref.watch(phoneContactsProvider);
    final addSelected = phoneContacts.when(
      data: (contacts) => _selectedIds.isEmpty || _isSaving || _isImporting
          ? null
          : () => _addSelected(contacts),
      loading: () => null,
      error: (error, stackTrace) => null,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Phone contacts'),
        actions: [
          IconButton(
            tooltip: 'Sync phone contacts',
            onPressed: _isImporting || _isSaving ? null : _syncPhoneContacts,
            icon: _isImporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: ListView(
        children: [
          phoneContacts.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not load imported phone contacts.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(phoneContactsProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
            data: (contacts) => contacts.isEmpty
                ? SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Material(
                          borderRadius: BorderRadius.circular(8),
                          color: AppColors.surface,
                          child: InkWell(
                            onTap: _isImporting ? null : _syncPhoneContacts,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 18,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_isImporting)
                                    const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  else
                                    const Icon(Icons.contacts),
                                  const SizedBox(width: 12),
                                  Text(
                                    _isImporting
                                        ? 'Importing contacts…'
                                        : 'Import contacts',
                                    style: AppFonts.button.copyWith(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    itemCount: contacts.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 0, color: AppColors.background),
                    itemBuilder: (context, index) {
                      final contact = contacts[index];
                      final canSelect = contact.hasValidPhoneNumber;
                      return CheckboxListTile(
                        key: ValueKey(contact.id),
                        value: _selectedIds.contains(contact.id),
                        onChanged: !canSelect || _isSaving
                            ? null
                            : (selected) {
                                setState(() {
                                  if (selected == true) {
                                    _selectedIds.add(contact.id!);
                                  } else {
                                    _selectedIds.remove(contact.id);
                                  }
                                });
                              },
                        title: Text(contact.name),
                        subtitle: Text(
                          canSelect
                              ? contact.phoneNumber
                              : '${contact.phoneNumber} · Add manually in international format',
                        ),
                        activeColor: AppColors.primary,
                      );
                    },
                  ),
          ),
          SizedBox(height: 80),
        ],
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'add-phone-contacts-manually',
            tooltip: 'Add a number manually',
            onPressed: _isSaving || _isImporting ? null : _addNumberManually,
            child: const Icon(Icons.dialpad),
          ),
          const SizedBox(width: 12),
          FloatingActionButton.extended(
            heroTag: 'mark-phone-contacts-trusted',
            onPressed: addSelected,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_add_alt_1),
            label: Text(
              _isSaving ? 'Saving' : 'Add selected (${_selectedIds.length})',
            ),
          ),
        ],
      ),
    );
  }
}
