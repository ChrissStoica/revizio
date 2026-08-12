import 'package:flutter/material.dart';

import '../../../models/customer.dart';

class AddCustomerDialog extends StatefulWidget {
  const AddCustomerDialog({super.key, this.initial});

  /// When set, the dialog edits this customer instead of creating a new one.
  final Customer? initial;

  @override
  State<AddCustomerDialog> createState() => _AddCustomerDialogState();
}

class _AddCustomerDialogState extends State<AddCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _company;
  late final TextEditingController _contact;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _city;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _company = TextEditingController(text: initial?.companyName ?? '');
    _contact = TextEditingController(text: initial?.contactName ?? '');
    _phone = TextEditingController(text: initial?.phone ?? '');
    _email = TextEditingController(text: initial?.email ?? '');
    _address = TextEditingController(text: initial?.address ?? '');
    _city = TextEditingController(text: initial?.city ?? '');
  }

  @override
  void dispose() {
    _company.dispose();
    _contact.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final customer = Customer(
      id: widget.initial?.id ?? 'c_${DateTime.now().millisecondsSinceEpoch}',
      companyName: _company.text.trim(),
      contactName: _contact.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      address: _address.text.trim(),
      city: _city.text.trim(),
    );
    Navigator.of(context).pop(customer);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          minWidth: width < 560 ? width - 32 : 480,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing ? 'Editează client' : 'Adaugă client',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Închide',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _company,
                          decoration: const InputDecoration(
                            labelText: 'Nume companie',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _contact,
                          decoration: const InputDecoration(
                            labelText: 'Persoană de contact',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phone,
                          decoration:
                              const InputDecoration(labelText: 'Telefon'),
                          keyboardType: TextInputType.phone,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _email,
                          decoration: const InputDecoration(labelText: 'Email'),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _address,
                          decoration:
                              const InputDecoration(labelText: 'Adresă'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _city,
                          decoration: const InputDecoration(labelText: 'Oraș'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _save,
                  child: Text(
                    _isEditing ? 'Salvează modificările' : 'Salvează client',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
