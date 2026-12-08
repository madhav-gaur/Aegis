import 'dart:developer' as developer;

import 'package:aegis/components/buttons.dart';
import 'package:aegis/components/text_field.dart';
import 'package:aegis/provider/contact_provider.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AddContact extends ConsumerStatefulWidget {
  const AddContact({super.key});

  @override
  ConsumerState<AddContact> createState() => _AddContactState();
}

class _AddContactState extends ConsumerState<AddContact> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveContact() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref
          .read(contactServiceProvider)
          .addContact(
            name: _nameController.text,
            phoneNumber: _phoneController.text,
          );
      if (mounted) Navigator.of(context).pop();
    } on FirebaseException catch (exception, stackTrace) {
      developer.log(
        'Could not save trusted contact.',
        error: exception,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _error = exception.code == 'permission-denied'
            ? 'You do not have permission to save this contact.'
            : 'Could not save the contact. Please try again.';
      });
    } on StateError catch (exception) {
      if (!mounted) return;
      setState(() => _error = exception.message);
    } on ArgumentError catch (exception) {
      if (!mounted) return;
      setState(() => _error = exception.message?.toString());
    } catch (error, stackTrace) {
      developer.log(
        'Unexpected error while saving trusted contact.',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _error = 'Could not save the contact. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add a contact')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Add someone you trust to your safety contacts.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                AppTextField(
                  controller: _nameController,
                  label: 'Name',
                  prefixIcon: Icons.person_outline,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.length < 2 || name.length > 100) {
                      return 'Enter a name between 2 and 100 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  label: 'Phone number',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  hintText: '+14155552671',
                  validator: (value) {
                    final phoneNumber = value?.trim() ?? '';
                    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phoneNumber)) {
                      return 'Use international format, e.g. +14155552671.';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.secondary),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Save contact',
                  onPressed: _saveContact,
                  isLoading: _isSaving,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
