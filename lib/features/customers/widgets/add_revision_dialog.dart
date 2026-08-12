import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_formatters.dart';
import '../../../data/mock_data.dart';
import '../../../models/service_revision.dart';
import '../../../models/service_type.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/service_types_providers.dart';

class AddRevisionDialog extends ConsumerStatefulWidget {
  const AddRevisionDialog({
    super.key,
    required this.customerId,
    this.initial,
  });

  final String customerId;

  /// When set, the dialog edits this revision instead of creating a new one.
  final ServiceRevision? initial;

  @override
  ConsumerState<AddRevisionDialog> createState() => _AddRevisionDialogState();
}

class _AddRevisionDialogState extends ConsumerState<AddRevisionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late final TextEditingController _customMonths;

  String? _selectedTypeId;
  late String _category;
  late DateTime _last;
  late DateTime _next;
  late int? _presetMonths;
  var _didResolveInitialType = false;

  bool get _isEditing => widget.initial != null;

  static const _presets = {3, 6, 12, 24};

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _notes = TextEditingController(text: initial?.notes ?? '');
    _selectedTypeId = initial?.serviceTypeId;
    _category = initial?.category ?? '';
    _last = initial?.lastInspectionDate ??
        DateTime.now().subtract(const Duration(days: 365));
    _next = initial?.nextInspectionDate ??
        DateTime.now().add(const Duration(days: 30));
    final months = initial?.recurrenceMonths ?? 12;
    if (_presets.contains(months)) {
      _presetMonths = months;
      _customMonths = TextEditingController(text: '12');
    } else {
      _presetMonths = null;
      _customMonths = TextEditingController(text: '$months');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _customMonths.dispose();
    super.dispose();
  }

  void _applyRecurrenceMonths(int months, {bool updateCustomController = true}) {
    if (_presets.contains(months)) {
      _presetMonths = months;
      if (updateCustomController) {
        _customMonths.text = '12';
      }
    } else {
      _presetMonths = null;
      if (updateCustomController) {
        _customMonths.text = '$months';
      }
    }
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

  List<ServiceType> _optionsForCloud(List<ServiceType> all) {
    final active = all.where((t) => t.active).toList();
    final selectedId = _selectedTypeId;
    if (selectedId != null &&
        selectedId.isNotEmpty &&
        !active.any((t) => t.id == selectedId)) {
      final orphan = all.where((t) => t.id == selectedId);
      return [...active, ...orphan];
    }
    return active;
  }

  void _onCloudTypeSelected(ServiceType type, {required bool applyDefaults}) {
    setState(() {
      _selectedTypeId = type.id;
      _category = type.name;
      if (applyDefaults) {
        _applyRecurrenceMonths(type.defaultRecurrenceMonths);
      }
    });
  }

  void _save({required bool cloudMode}) {
    if (!_formKey.currentState!.validate()) return;

    if (cloudMode) {
      if (_selectedTypeId == null || _selectedTypeId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Selectează un tip de serviciu'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    } else if (_category.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selectează un tip de serviciu'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final existing = widget.initial;
    final revision = ServiceRevision(
      id: existing?.id ?? 'r_${DateTime.now().millisecondsSinceEpoch}',
      customerId: widget.customerId,
      serviceTypeId: cloudMode ? _selectedTypeId : existing?.serviceTypeId,
      title: _title.text.trim(),
      category: _category.trim(),
      location: existing?.location ?? '',
      lastInspectionDate: _last,
      nextInspectionDate: _next,
      recurrenceMonths: _recurrenceMonths,
      notes: _notes.text.trim(),
      contacted: existing?.contacted ?? false,
      companyId: existing?.companyId,
      operationalStatus:
          existing?.operationalStatus ?? OperationalStatus.scheduled,
      assignedUserId: existing?.assignedUserId,
    );
    Navigator.of(context).pop(revision);
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final typesState = ref.watch(serviceTypesProvider);
    final width = MediaQuery.sizeOf(context).width;

    // Resolve initial selection once types load (edit / create defaults).
    if (cloud &&
        !typesState.loading &&
        typesState.items.isNotEmpty &&
        !_didResolveInitialType) {
      final options = _optionsForCloud(typesState.items);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _didResolveInitialType) return;
        setState(() {
          _didResolveInitialType = true;
          if (_selectedTypeId == null && !_isEditing && options.isNotEmpty) {
            _onCloudTypeSelected(options.first, applyDefaults: true);
          } else if ((_selectedTypeId == null || _selectedTypeId!.isEmpty) &&
              _isEditing &&
              _category.isNotEmpty) {
            final match =
                typesState.items.where((t) => t.name == _category).toList();
            if (match.isNotEmpty) {
              _selectedTypeId = match.first.id;
              _category = match.first.name;
            }
          } else if (_selectedTypeId != null) {
            final match = typesState.items
                .where((t) => t.id == _selectedTypeId)
                .toList();
            if (match.isNotEmpty) {
              _category = match.first.name;
            }
          }
        });
      });
    }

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
                        _isEditing ? 'Editează revizie' : 'Adaugă revizie',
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (cloud) ...[
                          if (typesState.loading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (_optionsForCloud(typesState.items).isEmpty)
                            const Text(
                              'Nu există tipuri de servicii active. '
                              'Adaugă unul în Setări.',
                              style: TextStyle(color: Colors.redAccent),
                            )
                          else
                            DropdownButtonFormField<String>(
                              // ignore: deprecated_member_use
                              value: _optionsForCloud(typesState.items)
                                      .any((t) => t.id == _selectedTypeId)
                                  ? _selectedTypeId
                                  : null,
                              decoration: const InputDecoration(
                                labelText: 'Tip serviciu',
                              ),
                              items: [
                                for (final t
                                    in _optionsForCloud(typesState.items))
                                  DropdownMenuItem(
                                    value: t.id,
                                    child: Text(
                                      t.active ? t.name : '${t.name} (inactiv)',
                                    ),
                                  ),
                              ],
                              onChanged: (id) {
                                if (id == null) return;
                                final type = typesState.items
                                    .firstWhere((t) => t.id == id);
                                _onCloudTypeSelected(
                                  type,
                                  applyDefaults: true,
                                );
                              },
                              validator: (v) =>
                                  (v == null || v.isEmpty) ? 'Obligatoriu' : null,
                            ),
                          if (_isEditing &&
                              (_selectedTypeId == null ||
                                  _selectedTypeId!.isEmpty) &&
                              _category.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Revizie veche fără tip asociat. Categoria actuală: $_category. '
                              'Selectează un tip pentru a o asocia.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ] else
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _category.isEmpty
                                ? MockData.serviceCategories.first
                                : ({
                                    ...MockData.serviceCategories,
                                    _category,
                                  }.contains(_category)
                                    ? _category
                                    : MockData.serviceCategories.first),
                            decoration: const InputDecoration(
                              labelText: 'Tip serviciu',
                            ),
                            items: [
                              for (final c in {
                                ...MockData.serviceCategories,
                                if (_category.isNotEmpty) _category,
                              })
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
                            DropdownMenuItem(
                              value: 12,
                              child: Text('12 luni'),
                            ),
                            DropdownMenuItem(
                              value: 24,
                              child: Text('24 luni'),
                            ),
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
                  onPressed: () => _save(cloudMode: cloud),
                  child: Text(
                    _isEditing ? 'Salvează modificările' : 'Salvează revizie',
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
