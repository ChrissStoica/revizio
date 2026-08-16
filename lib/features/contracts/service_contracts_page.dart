import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/contracts/service_contract_rules.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/preferred_provider.dart';
import '../../models/tracked_service.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_providers.dart';
import '../../providers/billing_providers.dart';
import '../../providers/locations_providers.dart';
import '../../providers/preferred_providers_providers.dart';
import '../../providers/service_contracts_providers.dart';
import '../../providers/service_types_providers.dart';
import '../../providers/workspace_providers.dart';

class ServiceContractsPage extends ConsumerWidget {
  const ServiceContractsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final mode = ref.watch(workspaceModeProvider);
    final state = ref.watch(serviceContractsProvider);
    final canContracts = ref.watch(companyEntitlementsProvider).canUseContracts;
    final dateFmt = DateFormat('dd.MM.yyyy');
    final isBeneficiary = mode == WorkspaceMode.beneficiary &&
        (company?.isBeneficiary ?? false);
    final isProvider =
        mode == WorkspaceMode.provider && (company?.isProvider ?? false);

    if (!cloud) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.description_outlined,
            title: 'Contracte',
            subtitle: 'Disponibil doar în modul cloud.',
          ),
        ),
      );
    }

    if (company == null || (!isBeneficiary && !isProvider)) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.description_outlined,
            title: 'Contracte',
            subtitle: 'Comută pe workspace-ul potrivit pentru a vedea contractele.',
          ),
        ),
      );
    }

    final items = state.filtered().where((c) {
      if (isBeneficiary) return c.beneficiaryCompanyId == company.id;
      return c.providerCompanyId == company.id;
    }).toList(growable: false);

    return ColoredBox(
      color: AppColors.surface,
      child: RefreshIndicator(
        onRefresh: () => ref.read(serviceContractsProvider.notifier).refresh(),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            PageHeader(
              title: 'Contracte',
              subtitle: isBeneficiary
                  ? 'Relații comerciale cu prestatori Revizio (fără semnătură electronică).'
                  : 'Contracte în care ești prestator (doar citire).',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in ContractListFilter.values)
                  FilterChip(
                    label: Text(_filterLabel(f)),
                    selected: state.filter == f,
                    onSelected: (_) =>
                        ref.read(serviceContractsProvider.notifier).setFilter(f),
                  ),
              ],
            ),
            if (isBeneficiary) ...[
              const SizedBox(height: 12),
              if (!canContracts)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Planul curent nu include contracte. '
                    'Poți vizualiza istoricul; crearea necesită upgrade '
                    '(Setări → Plan & facturare).',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: (!canContracts || state.saving)
                      ? null
                      : () => _create(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Contract nou'),
                ),
              ),
            ],
            if (state.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                style: const TextStyle(color: AppColors.kpiUrgent),
              ),
            ],
            const SizedBox(height: 16),
            if (state.loading && items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const EmptyState(
                icon: Icons.description_outlined,
                title: 'Niciun contract',
                subtitle: 'Contractele apar aici după ce le creezi sau ești parte.',
              )
            else
              ...items.map(
                (c) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.lifecycle().labelRo,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isBeneficiary
                              ? 'Prestator: ${c.providerDisplayName.isEmpty ? c.providerCompanyId : c.providerDisplayName}'
                              : 'Beneficiar: ${c.beneficiaryDisplayName.isEmpty ? c.beneficiaryCompanyId : c.beneficiaryDisplayName}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                        Text(
                          'Perioadă: ${dateFmt.format(c.startDate)}'
                          '${c.endDate != null ? ' – ${dateFmt.format(c.endDate!)}' : ' – nedeterminat'}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          c.renewalMode.labelRo,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        if (isBeneficiary) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (canBeneficiaryActivateContract(c.status))
                                OutlinedButton(
                                  onPressed: state.saving
                                      ? null
                                      : () async {
                                          try {
                                            await ref
                                                .read(
                                                  serviceContractsProvider
                                                      .notifier,
                                                )
                                                .activate(c);
                                          } catch (_) {}
                                        },
                                  child: const Text('Activează'),
                                ),
                              if (canBeneficiaryTerminateContract(c.status))
                                TextButton(
                                  onPressed: state.saving
                                      ? null
                                      : () async {
                                          try {
                                            await ref
                                                .read(
                                                  serviceContractsProvider
                                                      .notifier,
                                                )
                                                .terminate(c);
                                          } catch (_) {}
                                        },
                                  child: const Text('Reziliază'),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _filterLabel(ContractListFilter f) {
    switch (f) {
      case ContractListFilter.all:
        return 'Toate';
      case ContractListFilter.active:
        return 'Active';
      case ContractListFilter.expiring:
        return 'Expiră curând';
      case ContractListFilter.expired:
        return 'Expirate';
      case ContractListFilter.draft:
        return 'Ciorne';
      case ContractListFilter.terminated:
        return 'Reziliate';
    }
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => const _CreateContractDialog(),
    );
    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contract salvat. Prestatorul preferat nu a fost modificat automat.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _CreateContractDialog extends ConsumerStatefulWidget {
  const _CreateContractDialog();

  @override
  ConsumerState<_CreateContractDialog> createState() =>
      _CreateContractDialogState();
}

class _CreateContractDialogState extends ConsumerState<_CreateContractDialog> {
  final _title = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  final _providerQuery = TextEditingController();
  DateTime _start = DateTime.now();
  DateTime? _end;
  ContractRenewalMode _renewal = ContractRenewalMode.none;
  int _renewalMonths = 12;
  bool _activate = true;
  String? _locationId;
  String? _serviceTypeId;
  String? _trackedServiceId;
  ProviderLinkCandidate? _provider;
  List<ProviderLinkCandidate> _candidates = const [];
  var _searching = false;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _reference.dispose();
    _notes.dispose();
    _providerQuery.dispose();
    super.dispose();
  }

  Future<void> _searchProvider() async {
    final q = _providerQuery.text.trim();
    if (q.length < 2) {
      setState(() => _error = 'Caută prestator după cel puțin 2 caractere.');
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final rows =
          await ref.read(preferredProvidersProvider.notifier).search(q);
      if (!mounted) return;
      setState(() {
        _candidates = rows;
        _searching = false;
        if (rows.isEmpty) _error = 'Niciun prestator găsit.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = '$e';
      });
    }
  }

  Future<void> _submit() async {
    if (_provider == null) {
      setState(() => _error = 'Selectează un prestator.');
      return;
    }
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Titlul este obligatoriu.');
      return;
    }
    if (!isValidContractDateRange(_start, _end)) {
      setState(() => _error = 'Data de sfârșit trebuie să fie după început.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(serviceContractsProvider.notifier).create(
            providerCompanyId: _provider!.companyId,
            title: _title.text.trim(),
            startDate: _start,
            endDate: _end,
            locationId: _locationId,
            beneficiaryServiceTypeId: _serviceTypeId,
            trackedServiceId: _trackedServiceId,
            referenceCode: _reference.text.trim(),
            renewalMode: _renewal.dbValue,
            renewalMonths:
                _renewal == ContractRenewalMode.automatic ? _renewalMonths : null,
            notes: _notes.text.trim(),
            activate: _activate,
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locations = ref.watch(locationsProvider).items;
    final types = ref.watch(serviceTypesProvider).activeItems;
    final services = ref
        .watch(appStateProvider)
        .trackedServices
        .where((TrackedService s) => s.isOwnObligation)
        .toList();

    return AlertDialog(
      title: const Text('Contract nou'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Înregistrare relație comercială. Nu generează documente legale '
                'și nu modifică automat Prestatorul meu.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Titlu'),
              ),
              TextField(
                controller: _reference,
                decoration: const InputDecoration(
                  labelText: 'Nr. / referință (opțional)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _providerQuery,
                decoration: const InputDecoration(
                  labelText: 'Caută prestator (nume / CUI)',
                ),
                onSubmitted: (_) => _searchProvider(),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _searching ? null : _searchProvider,
                  child: const Text('Caută'),
                ),
              ),
              if (_candidates.isNotEmpty)
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    itemCount: _candidates.length,
                    itemBuilder: (context, index) {
                      final c = _candidates[index];
                      final selected = _provider?.companyId == c.companyId;
                      return ListTile(
                        dense: true,
                        selected: selected,
                        title: Text(c.displayName),
                        subtitle: Text(c.city),
                        onTap: () => setState(() => _provider = c),
                      );
                    },
                  ),
                ),
              if (_provider != null)
                Text(
                  'Selectat: ${_provider!.displayName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              DropdownButtonFormField<String?>(
                // ignore: deprecated_member_use
                value: _locationId,
                decoration: const InputDecoration(labelText: 'Locație'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  ...locations.map(
                    (l) => DropdownMenuItem(value: l.id, child: Text(l.name)),
                  ),
                ],
                onChanged: (v) => setState(() => _locationId = v),
              ),
              DropdownButtonFormField<String?>(
                // ignore: deprecated_member_use
                value: _serviceTypeId,
                decoration: const InputDecoration(labelText: 'Tip serviciu'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  ...types.map(
                    (t) => DropdownMenuItem(value: t.id, child: Text(t.name)),
                  ),
                ],
                onChanged: (v) => setState(() => _serviceTypeId = v),
              ),
              DropdownButtonFormField<String?>(
                // ignore: deprecated_member_use
                value: _trackedServiceId,
                decoration: const InputDecoration(
                  labelText: 'Serviciu urmărit (opțional)',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  ...services.map(
                    (s) => DropdownMenuItem(value: s.id, child: Text(s.title)),
                  ),
                ],
                onChanged: (v) => setState(() => _trackedServiceId = v),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Început'),
                subtitle: Text(DateFormat('dd.MM.yyyy').format(_start)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 20)),
                  );
                  if (picked != null) setState(() => _start = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sfârșit (opțional)'),
                subtitle: Text(
                  _end == null
                      ? 'Nedeterminat'
                      : DateFormat('dd.MM.yyyy').format(_end!),
                ),
                trailing: _end == null
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _end = null),
                      ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _end ?? _start.add(const Duration(days: 365)),
                    firstDate: _start,
                    lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
                  );
                  if (picked != null) setState(() => _end = picked);
                },
              ),
              DropdownButtonFormField<ContractRenewalMode>(
                // ignore: deprecated_member_use
                value: _renewal,
                decoration: const InputDecoration(labelText: 'Reînnoire'),
                items: [
                  for (final m in ContractRenewalMode.values)
                    DropdownMenuItem(value: m, child: Text(m.labelRo)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _renewal = v);
                },
              ),
              if (_renewal == ContractRenewalMode.automatic)
                DropdownButtonFormField<int>(
                  // ignore: deprecated_member_use
                  value: _renewalMonths,
                  decoration: const InputDecoration(
                    labelText: 'Perioadă reînnoire (luni)',
                  ),
                  onChanged: (v) =>
                      setState(() => _renewalMonths = v ?? 12),
                  items: const [
                    DropdownMenuItem(value: 6, child: Text('6')),
                    DropdownMenuItem(value: 12, child: Text('12')),
                    DropdownMenuItem(value: 24, child: Text('24')),
                  ],
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activează imediat'),
                value: _activate,
                onChanged: (v) => setState(() => _activate = v),
              ),
              TextField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: AppColors.kpiUrgent)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('Salvează'),
        ),
      ],
    );
  }
}
