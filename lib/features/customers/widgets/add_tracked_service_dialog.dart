import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/date_math.dart';
import '../../../data/mock_data.dart';
import '../../../models/tracked_service.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/locations_providers.dart';
import '../../../providers/service_types_providers.dart';

/// Result of creating a tracked service from the dialog.
class NewTrackedServiceDraft {
  const NewTrackedServiceDraft({
    required this.service,
    required this.lastInspectionDate,
  });

  final TrackedService service;
  final DateTime lastInspectionDate;
}

class AddTrackedServiceDialog extends ConsumerStatefulWidget {
  const AddTrackedServiceDialog({
    super.key,
    this.customerId,
    this.locationId,
    this.initialLocation = '',
    this.initialLocationName = '',
  }) : assert(
          customerId != null || locationId != null,
          'Provide customerId (provider) or locationId (beneficiary).',
        );

  /// Provider CRM path.
  final String? customerId;

  /// Beneficiary own-service path.
  final String? locationId;
  final String initialLocation;
  final String initialLocationName;

  @override
  ConsumerState<AddTrackedServiceDialog> createState() =>
      _AddTrackedServiceDialogState();
}

class _AddTrackedServiceDialogState
    extends ConsumerState<AddTrackedServiceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late final TextEditingController _customMonths;
  late final TextEditingController _notificationDays;

  String? _selectedTypeId;
  String? _selectedLocationId;
  String _typeName = '';
  late DateTime _last;
  late int? _presetMonths;

  static const _presets = {3, 6, 12, 24};

  bool get _isBeneficiaryPath =>
      widget.customerId == null || widget.customerId!.isEmpty;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    _location = TextEditingController(text: widget.initialLocation);
    _notes = TextEditingController();
    _customMonths = TextEditingController(text: '12');
    _notificationDays = TextEditingController(text: '30');
    _last = DateTime.now().subtract(const Duration(days: 365));
    _presetMonths = 12;
    _selectedLocationId = widget.locationId;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    _customMonths.dispose();
    _notificationDays.dispose();
    super.dispose();
  }

  int get _recurrenceMonths {
    if (_presetMonths != null) return _presetMonths!;
    return int.tryParse(_customMonths.text.trim()) ?? 12;
  }

  DateTime get _previewDue =>
      addCalendarMonths(dateOnly(_last), _recurrenceMonths);

  Future<void> _pickLast() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _last,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _last = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_typeName.trim().isEmpty && _selectedTypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selectează tipul de serviciu')),
      );
      return;
    }

    final locations = ref.read(locationsProvider).items;
    String? selectedId = _selectedLocationId ?? widget.locationId;
    if (selectedId == null) {
      for (final loc in locations) {
        if (loc.isDefault) {
          selectedId = loc.id;
          break;
        }
      }
      selectedId ??= locations.isNotEmpty ? locations.first.id : null;
    }

    if (_isBeneficiaryPath &&
        (selectedId == null || selectedId.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selectează locația firmei')),
      );
      return;
    }

    var locationName = widget.initialLocationName;
    if (selectedId != null) {
      for (final loc in locations) {
        if (loc.id == selectedId) {
          locationName = loc.name;
          break;
        }
      }
    }

    final id = 'ts-${DateTime.now().millisecondsSinceEpoch}';
    final notify = int.tryParse(_notificationDays.text.trim()) ?? 30;
    final title = _title.text.trim().isEmpty
        ? _typeName.trim()
        : _title.text.trim();

    final service = TrackedService(
      id: id,
      customerId: _isBeneficiaryPath ? null : widget.customerId,
      serviceTypeId: _selectedTypeId,
      serviceTypeName: _typeName.trim(),
      title: title,
      location: _location.text.trim(),
      locationId: selectedId,
      locationName: locationName,
      recurrenceMonths: _recurrenceMonths,
      notificationDays: notify < 0 ? 0 : notify,
      notes: _notes.text.trim(),
      active: true,
    );

    Navigator.of(context).pop(
      NewTrackedServiceDraft(
        service: service,
        lastInspectionDate: _last,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final typesState = ref.watch(serviceTypesProvider);
    final activeTypes = typesState.items.where((t) => t.active).toList();
    final locations = ref.watch(locationsProvider).items;
    final defaultLoc = ref.watch(defaultLocationProvider);
    final effectiveLocationId = _selectedLocationId ??
        widget.locationId ??
        defaultLoc?.id ??
        (locations.isNotEmpty ? locations.first.id : null);

    return AlertDialog(
      title: Text(
        _isBeneficiaryPath
            ? 'Adaugă serviciu propriu'
            : 'Adaugă serviciu urmărit',
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (cloud && activeTypes.isNotEmpty)
                  DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: activeTypes.any((t) => t.id == _selectedTypeId)
                        ? _selectedTypeId
                        : null,
                    decoration:
                        const InputDecoration(labelText: 'Tip serviciu'),
                    items: [
                      for (final t in activeTypes)
                        DropdownMenuItem(value: t.id, child: Text(t.name)),
                    ],
                    onChanged: (id) {
                      final t = activeTypes.firstWhere((e) => e.id == id);
                      setState(() {
                        _selectedTypeId = t.id;
                        _typeName = t.name;
                        _presetMonths =
                            _presets.contains(t.defaultRecurrenceMonths)
                                ? t.defaultRecurrenceMonths
                                : null;
                        if (_presetMonths == null) {
                          _customMonths.text = '${t.defaultRecurrenceMonths}';
                        }
                        _notificationDays.text =
                            '${t.defaultNotificationDays}';
                        if (_title.text.trim().isEmpty) {
                          _title.text = t.name;
                        }
                      });
                    },
                    validator: (v) =>
                        v == null ? 'Selectează tipul de serviciu' : null,
                  )
                else
                  DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _typeName.isEmpty ? null : _typeName,
                    decoration:
                        const InputDecoration(labelText: 'Tip serviciu'),
                    items: [
                      for (final name in MockData.serviceCategories)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (name) {
                      setState(() {
                        _typeName = name ?? '';
                        _selectedTypeId = null;
                        if (_title.text.trim().isEmpty && name != null) {
                          _title.text = name;
                        }
                      });
                    },
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Selectează tipul' : null,
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Denumire'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Obligatoriu' : null,
                ),
                const SizedBox(height: 12),
                if (locations.isNotEmpty)
                  DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: locations.any((l) => l.id == effectiveLocationId)
                        ? effectiveLocationId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Locație firmă',
                    ),
                    items: [
                      for (final loc in locations)
                        DropdownMenuItem(
                          value: loc.id,
                          child: Text(
                            loc.isDefault
                                ? '${loc.name} (implicită)'
                                : loc.name,
                          ),
                        ),
                    ],
                    onChanged: _isBeneficiaryPath && widget.locationId != null
                        ? null
                        : (id) => setState(() => _selectedLocationId = id),
                    validator: (v) =>
                        v == null ? 'Selectează locația firmei' : null,
                  ),
                if (locations.isNotEmpty) const SizedBox(height: 12),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: 'Detaliu locație',
                    hintText: 'Ex. Depozit, etaj 2, sediu',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ultima verificare'),
                  subtitle: Text(formatDate(_last)),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: _pickLast,
                ),
                const SizedBox(height: 8),
                Text(
                  'Prima scadență calculată: ${formatDate(_previewDue)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                const Text('Periodicitate (luni)'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in _presets)
                      ChoiceChip(
                        label: Text('$m'),
                        selected: _presetMonths == m,
                        onSelected: (_) => setState(() => _presetMonths = m),
                      ),
                    ChoiceChip(
                      label: const Text('Altul'),
                      selected: _presetMonths == null,
                      onSelected: (_) => setState(() => _presetMonths = null),
                    ),
                  ],
                ),
                if (_presetMonths == null) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _customMonths,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Luni personalizat',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final n = int.tryParse(v?.trim() ?? '');
                      if (n == null || n <= 0) return 'Invalid';
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notificationDays,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Zile notificare',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 0) return 'Invalid';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  decoration: const InputDecoration(labelText: 'Observații'),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Salvează'),
        ),
      ],
    );
  }
}
