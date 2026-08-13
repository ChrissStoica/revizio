import 'package:flutter/material.dart';

import '../../../core/utils/date_formatters.dart';

class ContactNotesDialog extends StatefulWidget {
  const ContactNotesDialog({super.key});

  @override
  State<ContactNotesDialog> createState() => _ContactNotesDialogState();
}

class _ContactNotesDialogState extends State<ContactNotesDialog> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marchează contactat'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _notes,
          decoration: const InputDecoration(
            labelText: 'Observații contact (opțional)',
            hintText: 'Ex: Am vorbit cu dl. Popescu…',
          ),
          maxLines: 4,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_notes.text.trim()),
          child: const Text('Confirmă'),
        ),
      ],
    );
  }
}

class ScheduleInspectionDialog extends StatefulWidget {
  const ScheduleInspectionDialog({super.key});

  @override
  State<ScheduleInspectionDialog> createState() =>
      _ScheduleInspectionDialogState();
}

class _ScheduleInspectionDialogState extends State<ScheduleInspectionDialog> {
  final _notes = TextEditingController();
  late DateTime _date;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _time = TimeOfDay(hour: now.hour, minute: 0);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  DateTime get _combined => DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked != null) setState(() => _time = picked);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Programează'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Data'),
              subtitle: Text(formatDate(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ora'),
              subtitle: Text(_time.format(context)),
              trailing: const Icon(Icons.schedule_outlined),
              onTap: _pickTime,
            ),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Observații'),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            scheduledDate: _combined,
            notes: _notes.text.trim(),
          )),
          child: const Text('Salvează'),
        ),
      ],
    );
  }
}

class CompleteInspectionDialog extends StatefulWidget {
  const CompleteInspectionDialog({super.key});

  @override
  State<CompleteInspectionDialog> createState() =>
      _CompleteInspectionDialogState();
}

class _CompleteInspectionDialogState extends State<CompleteInspectionDialog> {
  final _notes = TextEditingController();
  late DateTime _completedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _completedDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _completedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _completedDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marchează efectuat'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Data efectuării'),
              subtitle: Text(formatDate(_completedDate)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickDate,
            ),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Observații'),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            completedDate: _completedDate,
            notes: _notes.text.trim(),
          )),
          child: const Text('Confirmă'),
        ),
      ],
    );
  }
}
