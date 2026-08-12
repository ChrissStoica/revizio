import 'package:flutter/material.dart';

import '../../../core/utils/date_formatters.dart';
import '../../../data/mock_data.dart';
import '../../../models/service_revision.dart';

class AddRevisionDialog extends StatefulWidget {
  const AddRevisionDialog({super.key, required this.customerId});

  final String customerId;

  @override
  State<AddRevisionDialog> createState() => _AddRevisionDialogState();
}

class _AddRevisionDialogState extends State<AddRevisionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _customMonths = TextEditingController(text: '12');

  String _category = MockData.serviceCategories.first;
  DateTime _last = DateTime.now().subtract(const Duration(days: 365));
  DateTime _next = DateTime.now().add(const Duration(days: 30));
  int? _presetMonths = 12;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _customMonths.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool last}) async {
    final initial = last ? _last : _next;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (last) {
        _last = picked;
      } else {
        _next = picked;
      }
    });
  }

  int get _recurrenceMonths {
    if (_presetMonths != null) return _presetMonths!;
    return int.tryParse(_customMonths.text.trim()) ?? 12;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final revision = ServiceRevision(
      id: 'r_${DateTime.now().millisecondsSinceEpoch}',
      customerId: widget.customerId,
      title: _title.text.trim(),
      category: _category,
      location: '',
      lastInspectionDate: _last,
      nextInspectionDate: _next,
      recurrenceMonths: _recurrenceMonths,
      notes: _notes.text.trim(),
    );
    Navigator.of(context).pop(revision);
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
                    const Expanded(
                      child: Text(
                        'Adaugă revizie',
                        style: TextStyle(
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          // ignore: deprecated_member_use
                          value: _category,
                          decoration: const InputDecoration(
                            labelText: 'Tip serviciu',
                          ),
                          items: [
                            for (final c in MockData.serviceCategories)
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _category = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _title,
                          decoration: const InputDecoration(
                            labelText: 'Denumire / identificator',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoriu'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Data ultimei verificări'),
                          subtitle: Text(formatDate(_last)),
                          trailing: IconButton(
                            tooltip: 'Alege data',
                            onPressed: () => _pickDate(last: true),
                            icon: const Icon(Icons.calendar_today_outlined),
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Data următoarei verificări'),
                          subtitle: Text(formatDate(_next)),
                          trailing: IconButton(
                            tooltip: 'Alege data',
                            onPressed: () => _pickDate(last: false),
                            icon: const Icon(Icons.event_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int?>(
                          // ignore: deprecated_member_use
                          value: _presetMonths,
                          decoration: const InputDecoration(
                            labelText: 'Periodicitate',
                          ),
                          items: const [
                            DropdownMenuItem(value: 3, child: Text('3 luni')),
                            DropdownMenuItem(value: 6, child: Text('6 luni')),
                            DropdownMenuItem(value: 12, child: Text('12 luni')),
                            DropdownMenuItem(value: 24, child: Text('24 luni')),
                            DropdownMenuItem(
                              value: null,
                              child: Text('Personalizat'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _presetMonths = v),
                        ),
                        if (_presetMonths == null) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _customMonths,
                            decoration: const InputDecoration(
                              labelText: 'Luni (personalizat)',
                            ),
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (_presetMonths != null) return null;
                              final n = int.tryParse(v?.trim() ?? '');
                              if (n == null || n <= 0) {
                                return 'Introdu un număr valid';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notes,
                          decoration: const InputDecoration(
                            labelText: 'Observații',
                          ),
                          maxLines: 3,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Salvează revizie'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
