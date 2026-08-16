import 'package:flutter/material.dart';

import '../../../models/service_type.dart';

class ServiceTypeFormDialog extends StatefulWidget {
  const ServiceTypeFormDialog({super.key, this.initial});

  final ServiceType? initial;

  @override
  State<ServiceTypeFormDialog> createState() => _ServiceTypeFormDialogState();
}

class _ServiceTypeFormDialogState extends State<ServiceTypeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _months;
  late final TextEditingController _notifyDays;
  late bool _active;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _months = TextEditingController(
      text: '${initial?.defaultRecurrenceMonths ?? 12}',
    );
    _notifyDays = TextEditingController(
      text: '${initial?.defaultNotificationDays ?? 30}',
    );
    _active = initial?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _months.dispose();
    _notifyDays.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final months = int.parse(_months.text.trim());
    final days = int.parse(_notifyDays.text.trim());
    Navigator.of(context).pop(
      (
        name: _name.text.trim(),
        defaultRecurrenceMonths: months,
        defaultNotificationDays: days,
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          minWidth: width < 520 ? width - 32 : 420,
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
                        _isEditing
                            ? 'Editează tip serviciu'
                            : 'Adaugă tip serviciu',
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nume serviciu'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Obligatoriu' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _months,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Periodicitate implicită (luni)',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) {
                      return 'Trebuie să fie mai mare decât 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notifyDays,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Notificare înainte (zile)',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 0) {
                      return 'Nu poate fi negativ';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activ'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _save,
                  child: Text(
                    _isEditing ? 'Salvează modificările' : 'Salvează tipul',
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

typedef ServiceTypeFormResult = ({
  String name,
  int defaultRecurrenceMonths,
  int defaultNotificationDays,
  bool active,
});
