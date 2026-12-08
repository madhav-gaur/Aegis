import 'dart:developer' as developer;

import 'package:aegis/components/text_field.dart';
import 'package:aegis/models/contact_model.dart';
import 'package:aegis/provider/contact_provider.dart';
import 'package:aegis/screens/phone_contacts.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:aegis/themes/app_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

class Contact extends ConsumerStatefulWidget {
  const Contact({
    super.key,
    required this.showImportContainer,
    required this.onDismissImportContainer,
  });

  final bool showImportContainer;
  final VoidCallback onDismissImportContainer;

  @override
  ConsumerState<Contact> createState() => _ContactState();
}

class _ContactState extends ConsumerState<Contact> {
  bool _isImporting = false;

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(trustedContactsProvider);
    final importedContacts = ref.watch(phoneContactsProvider);
    final showImportContainer =
        widget.showImportContainer &&
        importedContacts.maybeWhen(
          data: (items) => items.isEmpty,
          orElse: () => true,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Text(
            'Trusted Contacts',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
        ),
        if (showImportContainer)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Material(
              borderRadius: BorderRadius.circular(8),
              color: AppColors.surface,
              child: InkWell(
                onTap: _isImporting ? null : _importPhoneContacts,
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Center(
                        child: _isImporting
                            ? const CircularProgressIndicator()
                            : Text(
                                'Import Contacts',
                                style: AppFonts.button.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                      ),
                    ),
                    Positioned(
                      top: -8,
                      right: -8,
                      child: IconButton(
                        onPressed: widget.onDismissImportContainer,
                        icon: const Icon(Icons.close),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView(
            children: [
              contacts.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorState(
                  onRetry: () => ref.invalidate(trustedContactsProvider),
                ),
                data: (items) => items.isEmpty
                    ? const _EmptyState()
                    : ListView.separated(
                        physics: NeverScrollableScrollPhysics(),
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: items.length,
                        separatorBuilder: (context, index) => const Divider(
                          height: 0,
                          color: AppColors.background,
                        ),
                        itemBuilder: (context, index) => _ContactTile(
                          contact: items[index],
                          onEdit: () => _editContact(context, items[index]),
                          onDelete: () => _deleteContact(context, items[index]),
                        ),
                      ),
              ),
              SizedBox(height: 80),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _importPhoneContacts() async {
    setState(() => _isImporting = true);
    try {
      final importedCount = await ref
          .read(contactServiceProvider)
          .importContacts();
      if (!mounted) return;
      if (importedCount == 0) {
        _showMessage(context, 'No phone contacts with numbers were found.');
        return;
      }

      widget.onDismissImportContainer();
      final addedCount = await Navigator.of(context).push<int>(
        MaterialPageRoute<int>(builder: (context) => const PhoneContacts()),
      );
      if (mounted) {
        _showMessage(
          context,
          addedCount == null
              ? 'Imported $importedCount phone contacts for later selection.'
              : 'Imported $importedCount. Added $addedCount trusted contact${addedCount == 1 ? '' : 's'}.',
        );
      }
    } catch (error, stackTrace) {
      developer.log(
        'Could not import phone contacts.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        _showMessage(context, 'Could not import phone contacts: $error');
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _editContact(
    BuildContext context,
    TrustedContact contact,
  ) async {
    final values = await showDialog<_ContactFormValues>(
      context: context,
      builder: (context) => _EditContactDialog(contact: contact),
    );
    if (values == null || contact.id == null || !context.mounted) return;

    try {
      await ref
          .read(contactServiceProvider)
          .updateContact(
            id: contact.id!,
            name: values.name,
            phoneNumber: values.phoneNumber,
          );
    } catch (error, stackTrace) {
      developer.log(
        'Could not update trusted contact.',
        error: error,
        stackTrace: stackTrace,
      );
      if (context.mounted) {
        _showMessage(context, 'Could not update the contact.');
      }
    }
  }

  Future<void> _deleteContact(
    BuildContext context,
    TrustedContact contact,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete contact?'),
        content: Text('Remove ${contact.name} from your trusted contacts?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || contact.id == null || !context.mounted) return;

    try {
      await ref.read(contactServiceProvider).deleteContact(contact.id!);
    } catch (error, stackTrace) {
      developer.log(
        'Could not delete trusted contact.',
        error: error,
        stackTrace: stackTrace,
      );
      if (context.mounted) {
        _showMessage(context, 'Could not delete the contact.');
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.contact,
    required this.onEdit,
    required this.onDelete,
  });

  final TrustedContact contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: Slidable(
        key: ValueKey(contact),
        endActionPane: ActionPane(
          motion: ScrollMotion(),
          children: [
            SlidableAction(
              backgroundColor: AppColors.background,
              // foregroundColor: AppColors.surface,
              onPressed: (_) => onEdit(),
              label: "Update",
            ),
            SlidableAction(
              backgroundColor: AppColors.secondary,
              foregroundColor: AppColors.surface,
              onPressed: (_) => onDelete(),
              label: "Delete",
            ),
          ],
        ),
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.background,
            child: Icon(Icons.person_outline, color: AppColors.primary),
          ),
          title: Text(contact.name),
          subtitle: Text(contact.phoneNumber),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Update')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditContactDialog extends StatefulWidget {
  const _EditContactDialog({required this.contact});

  final TrustedContact contact;

  @override
  State<_EditContactDialog> createState() => _EditContactDialogState();
}

class _EditContactDialogState extends State<_EditContactDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.contact.name);
    _phoneController = TextEditingController(text: widget.contact.phoneNumber);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _ContactFormValues(
        name: _nameController.text,
        phoneNumber: _phoneController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update contact'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _nameController,
              label: 'Name',
              prefixIcon: Icons.person_outline,
              validator: (value) {
                final name = value?.trim() ?? '';
                return name.length >= 2 && name.length <= 100
                    ? null
                    : 'Enter a name between 2 and 100 characters.';
              },
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _phoneController,
              label: 'Phone number',
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              validator: (value) {
                final phone = value?.trim() ?? '';
                return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)
                    ? null
                    : 'Use international format, e.g. +14155552671.';
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Update')),
      ],
    );
  }
}

class _ContactFormValues {
  const _ContactFormValues({required this.name, required this.phoneNumber});

  final String name;
  final String phoneNumber;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'No trusted contacts yet.\nTap + to add someone you trust.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Could not load trusted contacts.',
            style: TextStyle(color: AppColors.muted),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
